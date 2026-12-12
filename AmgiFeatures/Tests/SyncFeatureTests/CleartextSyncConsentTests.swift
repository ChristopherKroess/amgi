//
//  CleartextSyncConsentTests.swift
//  SyncFeatureTests
//

import Testing
@testable import SyncFeature

/// #37: plain-HTTP sync — silent for private hosts, confirmed for public ones.
struct CleartextSyncConsentTests {
    @Test func privateAndEncryptedServersNeedNoConsent() {
        #expect(CleartextSyncConsent.check("http://192.168.1.5:27701") == .accepted("http://192.168.1.5:27701"))
        #expect(CleartextSyncConsent.check("sync.example.com") == .accepted("https://sync.example.com"))
    }

    @Test func aPublicCleartextServerAsksFirst() {
        #expect(CleartextSyncConsent.check("http://sync.example.com:27701")
            == .needsConsent(url: "http://sync.example.com:27701", host: "sync.example.com"))
    }

    @Test func noConsentCanRescueADisguisedOrBrokenAddress() {
        guard case .rejected = CleartextSyncConsent.check("http://user:pw@sync.example.com") else {
            Issue.record("credentials in a cleartext URL must be refused outright")
            return
        }
        guard case .rejected = CleartextSyncConsent.check("   ") else {
            Issue.record("an empty address is an error, not a consent question")
            return
        }
    }

    @Test func settingsFlagOnlyUnencryptedPublicServers() {
        #expect(CleartextSyncConsent.isUnencryptedPublic("http://sync.example.com"))
        #expect(!CleartextSyncConsent.isUnencryptedPublic("http://nas.local"))
        #expect(!CleartextSyncConsent.isUnencryptedPublic("https://sync.example.com"))
    }
}
