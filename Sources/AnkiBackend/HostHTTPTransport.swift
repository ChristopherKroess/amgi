//
//  HostHTTPTransport.swift
//  AnkiBackend
//
//  Routes the engine's sync traffic through URLSession.
//
//  watchOS refuses the BSD sockets the engine's own HTTP client (reqwest)
//  connects with, except in audio streaming apps (Apple TN3135), so on a real
//  watch every login and sync failed while the simulator, which has no such
//  rule, worked. `anki_set_http_transport` hands each sync request to the
//  C callback below, which performs it with URLSession: the API watchOS does
//  allow, and the one that can ride the paired iPhone's connection.
//

import AnkiRustLib
import Foundation

extension AnkiBackend {
    /// Sends all sync traffic through URLSession instead of the engine's
    /// socket client. Process-wide and permanent; on by default on watchOS.
    public static func useURLSessionTransport() {
        HostHTTPTransport.install()
    }
}

enum HostHTTPTransport {
    /// Installs the transport once per process. Called from `AnkiBackend.init`
    /// on watchOS; harmless if called again.
    static func install() {
        _ = installed
    }

    private static let installed: Bool = anki_set_http_transport(hostHTTPCallback) == 0

    /// Refuses redirects so a 308 reaches the engine, which re-targets the
    /// sync endpoint itself, exactly as it does with reqwest.
    private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    static let session: URLSession = {
        let config = URLSessionConfiguration.default
        // The engine's stall monitor is 30 s of no I/O; a full download can
        // take longer than that in total, so bound the request, not the body.
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 60 * 30
        config.waitsForConnectivity = false
        return URLSession(configuration: config, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }()

    struct RequestMeta: Decodable {
        let url: String
        let headers: [[String]]
    }

    struct ResponseMeta: Encodable {
        var status: Int = 0
        var headers: [[String]] = []
        var error: String?
        var offline = false
        // swiftlint:disable:next identifier_name
        var timed_out = false
    }

    private final class ResultBox: @unchecked Sendable {
        var data: Data?
        var response: URLResponse?
        var error: Error?
    }

    /// Performs one POST synchronously. Runs on a tokio blocking thread, never
    /// the main thread, so waiting on the semaphore is fine.
    static func perform(meta: RequestMeta, body: Data) -> (ResponseMeta, Data) {
        guard let url = URL(string: meta.url) else {
            return (ResponseMeta(error: "Invalid sync URL: \(meta.url)"), Data())
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        for pair in meta.headers where pair.count == 2 {
            request.setValue(pair[1], forHTTPHeaderField: pair[0])
        }

        let box = ResultBox()
        let done = DispatchSemaphore(value: 0)
        let task = session.dataTask(with: request) { data, response, error in
            box.data = data
            box.response = response
            box.error = error
            done.signal()
        }
        task.resume()
        done.wait()

        if let error = box.error {
            var out = ResponseMeta(error: error.localizedDescription)
            if let urlError = error as? URLError {
                switch urlError.code {
                case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost,
                     .cannotConnectToHost, .dnsLookupFailed, .dataNotAllowed,
                     .internationalRoamingOff:
                    out.offline = true
                case .timedOut:
                    out.timed_out = true
                default:
                    break
                }
            }
            return (out, Data())
        }
        guard let http = box.response as? HTTPURLResponse else {
            return (ResponseMeta(error: "No HTTP response"), Data())
        }
        var out = ResponseMeta(status: http.statusCode)
        for (key, value) in http.allHeaderFields {
            out.headers.append(["\(key)", "\(value)"])
        }
        return (out, box.data ?? Data())
    }
}

/// Copies `data` into a malloc'd buffer the engine takes ownership of.
private func mallocCopy(_ data: Data) -> (UnsafeMutablePointer<UInt8>?, Int) {
    guard !data.isEmpty, let raw = malloc(data.count) else { return (nil, 0) }
    let ptr = raw.assumingMemoryBound(to: UInt8.self)
    data.copyBytes(to: ptr, count: data.count)
    return (ptr, data.count)
}

private let hostHTTPCallback: anki_http_callback = {
    requestJSON, requestJSONLen, body, bodyLen, outMeta, outMetaLen, outBody, outBodyLen in
    let metaData = requestJSON.map { Data(bytes: $0, count: requestJSONLen) } ?? Data()
    let bodyData = body.map { Data(bytes: $0, count: bodyLen) } ?? Data()

    let response: HostHTTPTransport.ResponseMeta
    let responseBody: Data
    if let meta = try? JSONDecoder().decode(HostHTTPTransport.RequestMeta.self, from: metaData) {
        (response, responseBody) = HostHTTPTransport.perform(meta: meta, body: bodyData)
    } else {
        response = HostHTTPTransport.ResponseMeta(error: "Malformed transport request")
        responseBody = Data()
    }

    let encoded = (try? JSONEncoder().encode(response)) ?? Data(#"{"error":"encode"}"#.utf8)
    let (metaPtr, metaCount) = mallocCopy(encoded)
    outMeta?.pointee = metaPtr
    outMetaLen?.pointee = metaCount
    let (bodyPtr, bodyCount) = mallocCopy(responseBody)
    outBody?.pointee = bodyPtr
    outBodyLen?.pointee = bodyCount
}
