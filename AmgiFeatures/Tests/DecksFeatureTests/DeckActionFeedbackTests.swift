//
//  DeckActionFeedbackTests.swift
//  DecksFeatureTests
//

import AnkiClients
import AnkiKit
import Dependencies
import Testing
@testable import DecksFeature

/// The Library's deck-action haptic reads `DeckListModel.feedback`; each
/// action must register, and a failure must not read as a success.
@MainActor
struct DeckActionFeedbackTests {
    @Test func everyDeleteRegistersEvenTwiceInARow() async {
        await withDependencies {
            $0.deckClient.delete = { _ in CollectionChanges(deck: true) }
        } operation: {
            let model = DeckListModel()
            await model.delete(DeckID(1))
            let first = model.feedback
            await model.delete(DeckID(2))
            #expect(first?.kind == .deleted)
            #expect(model.feedback?.kind == .deleted)
            #expect(model.feedback != first, "a second delete is a new event")
        }
    }

    @Test func sheetsRecordTheirOwnOutcome() {
        let model = DeckListModel()
        model.recordFeedback(.created)
        #expect(model.feedback?.kind == .created)
        model.recordFeedback(.renamed)
        #expect(model.feedback == DeckActionFeedback(kind: .renamed, sequence: 2))
    }
}
