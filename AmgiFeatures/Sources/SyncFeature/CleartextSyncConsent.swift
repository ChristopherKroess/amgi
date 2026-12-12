//
//  CleartextSyncConsent.swift
//  SyncFeature
//

package import SwiftUI
import AnkiSync

/// The opt-in for unencrypted sync to a public host (#37).
///
/// `http://` to LAN, loopback and VPN addresses is accepted silently. Anywhere
/// else the user is told plainly what travels in the clear and must confirm,
/// once per server they save. App Transport Security doesn't apply here: sync
/// runs through the engine's own HTTP client, so this prompt is the guard.
package enum CleartextSyncConsent {
    /// Validates `raw` under the default policy. When that fails only because
    /// the host is public cleartext, returns `.needsConsent` with the host to
    /// name in the warning.
    package static func check(_ raw: String) -> Outcome {
        do {
            return .accepted(try SyncEndpoint.normalized(raw))
        } catch .insecureScheme {
            if let url = try? SyncEndpoint.normalized(raw, cleartext: .anyHost) {
                return .needsConsent(url: url, host: URL(string: url)?.host ?? url)
            }
            return .rejected(SyncEndpoint.ValidationError.insecureScheme.localizedDescription)
        } catch {
            return .rejected(error.localizedDescription)
        }
    }

    package enum Outcome: Equatable {
        case accepted(String)
        case needsConsent(url: String, host: String)
        case rejected(String)
    }

    /// Whether a saved endpoint sends everything unencrypted to a host outside
    /// the private ranges — what the settings screen flags.
    package static func isUnencryptedPublic(_ endpoint: String) -> Bool {
        endpoint.lowercased().hasPrefix("http://")
            && (try? SyncEndpoint.normalized(endpoint)) == nil
    }
}

/// A pending unencrypted server awaiting the user's confirmation.
package struct CleartextSyncRequest: Identifiable, Equatable {
    package let url: String
    package let host: String
    package var id: String { url }

    package init(url: String, host: String) {
        self.url = url
        self.host = host
    }
}

extension View {
    /// Asks before saving an unencrypted public server; `onAllow` receives
    /// the normalized URL.
    package func cleartextSyncConsent(
        _ request: Binding<CleartextSyncRequest?>,
        onAllow: @escaping (String) -> Void
    ) -> some View {
        alert(
            "Sync Without Encryption?",
            isPresented: Binding(
                get: { request.wrappedValue != nil },
                set: { if !$0 { request.wrappedValue = nil } }
            ),
            presenting: request.wrappedValue
        ) { pending in
            Button("Use Unencrypted HTTP", role: .destructive) { onAllow(pending.url) }
            Button("Cancel", role: .cancel) {}
        } message: { pending in
            Text("""
                \(pending.host) is not a local or VPN address. Over http://, your \
                password and every card you sync cross the internet unencrypted, \
                where anyone along the way can read or alter them. Use https:// \
                if your server supports it.
                """)
        }
    }
}
