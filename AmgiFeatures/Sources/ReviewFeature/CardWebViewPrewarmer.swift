//
//  CardWebViewPrewarmer.swift
//  ReviewFeature
//

#if canImport(UIKit)
import WebKit

/// Takes WebKit's cold start off the first review.
///
/// The first `WKWebView` an app creates launches WebKit's web-content,
/// networking and GPU helper processes and initialises JavaScriptCore — work
/// the reviewer otherwise does while the user waits for their first card.
/// Shortly after launch this boots a throwaway web view so that cost is paid
/// in the background; WebKit keeps the helpers alive for the real one.
///
/// The warm view is released as soon as the reviewer creates its own, or after
/// `holdDuration`, so it never costs more than one idle web-content process
/// for a few seconds.
@MainActor
package enum CardWebViewPrewarmer {
    private static var warmView: WKWebView?
    private static var didPrewarm = false
    static let holdDuration: Duration = .seconds(10)

    package static func prewarm() {
        guard !didPrewarm else { return }
        didPrewarm = true
        // Read and cache the card frame template too, off the first tap.
        _ = CardWebView.bridgeFrameTemplate
        let webView = WKWebView(frame: .zero)
        webView.loadHTMLString("<!doctype html><html><body></body></html>", baseURL: nil)
        warmView = webView
        Task {
            try? await Task.sleep(for: holdDuration)
            warmView = nil
        }
    }

    /// The reviewer has its own web view now; the warm one has done its job.
    static func reviewerCreatedWebView() {
        warmView = nil
    }
}
#endif
