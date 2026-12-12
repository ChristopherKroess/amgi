//
//  StudyToolsLiveTests.swift
//  AnkiProtoBridgeTests
//
//  Round-trips the AnkiMobile study-tool requests (card info, custom study,
//  unbury, filtered decks, reposition, change deck, move deck) against a
//  scratch collection, so a wrong method index or message shape fails here.
//

import Foundation
import Testing
import AnkiKit
@testable import AnkiProtoBridge
@testable import AnkiBackend

@Suite struct StudyToolsLiveTests {
    @discardableResult
    private func addNote(_ backend: AnkiBackend, front: String, tags: String = "") throws -> NoteID {
        let names = try backend.invoke(.notetypeNames)
        let type = try #require(names.first { $0.name == "Basic" })
        var template = try backend.invoke(.newNote(notetypeId: type.id))
        template.fields[0] = front
        template.fields[1] = "back"
        if !tags.isEmpty { template.tags = [tags] }
        try backend.invoke(.addNote(template: template, deckId: DeckID(1)))
        let ids = try backend.invoke(.searchNoteIds(query: "deck:Default"))
        return try #require(ids.max { $0.rawValue < $1.rawValue })
    }

    private func cardIDs(_ backend: AnkiBackend, _ note: NoteID) throws -> [CardID] {
        try backend.invoke(.cardIDsOfNote(id: note))
    }

    /// Every deck by full name, filtered ones included (`deckNames` skips them).
    private func deckTree(_ backend: AnkiBackend) throws -> [DeckTreeNode] {
        func flatten(_ nodes: [DeckTreeNode]) -> [DeckTreeNode] {
            nodes.flatMap { [$0] + flatten($0.children) }
        }
        return flatten(try backend.invoke(.deckTree(at: Date())))
    }

    private func makeDeck(_ backend: AnkiBackend, _ name: String) throws -> DeckID {
        let template = try backend.invoke(.newDeck)
        return try backend.invoke(.addDeck(template: template, name: name)).id
    }

    @Test func cardStats_reportsANewCard() throws {
        try withScratchCollection("tools-card-stats") { backend, _ in
            let note = try addNote(backend, front: "info")
            let card = try #require(try cardIDs(backend, note).first)

            let info = try backend.invoke(.cardStats(cardId: card))
            #expect(info.cardId == card)
            #expect(info.noteId == note)
            #expect(info.deck == "Default")
            #expect(info.notetype == "Basic")
            #expect(info.reviews == 0)
            #expect(info.revlog.isEmpty)
            #expect(info.duePosition != nil, "a new card has a queue position, not a due date")
        }
    }

    @Test func setDeck_movesCards() throws {
        try withScratchCollection("tools-set-deck") { backend, _ in
            let note = try addNote(backend, front: "move me")
            let cards = try cardIDs(backend, note)
            let target = try makeDeck(backend, "Target")

            let moved = try backend.invoke(.setDeck(cardIds: cards, deckId: target))
            #expect(moved == cards.count)
            #expect(try backend.invoke(.getCard(id: cards[0])).did == target)
        }
    }

    @Test func repositionNewCards_setsQueuePosition() throws {
        try withScratchCollection("tools-reposition") { backend, _ in
            let note = try addNote(backend, front: "first")
            let card = try #require(try cardIDs(backend, note).first)

            _ = try backend.invoke(.repositionDefaults())
            _ = try backend.invoke(.repositionNewCards(
                cardIds: [card],
                options: RepositionOptions(start: 42, step: 1)
            ))
            #expect(try backend.invoke(.getCard(id: card)).due == 42)
        }
    }

    @Test func reparentDecks_nestsAndUnnests() throws {
        try withScratchCollection("tools-reparent") { backend, _ in
            let parent = try makeDeck(backend, "Parent")
            let child = try makeDeck(backend, "Child")

            _ = try backend.invoke(.reparentDecks(deckIds: [child], newParent: parent))
            var names = try backend.invoke(.deckNames)
            #expect(names.contains { $0.id == child && $0.name == "Parent::Child" })

            _ = try backend.invoke(.reparentDecks(deckIds: [child], newParent: nil))
            names = try backend.invoke(.deckNames)
            #expect(names.contains { $0.id == child && $0.name == "Child" })
        }
    }

    @Test func unburyDeck_restoresBuriedCards() throws {
        try withScratchCollection("tools-unbury") { backend, _ in
            let note = try addNote(backend, front: "buried")
            let card = try #require(try cardIDs(backend, note).first)
            try backend.invoke(.buryCards(cardIds: [card]))
            #expect(try backend.invoke(.deckCounts(for: DeckID(1)))?.newCount == 0)

            try backend.invoke(.unburyDeck(deckId: DeckID(1)))
            #expect(try backend.invoke(.deckCounts(for: DeckID(1)))?.newCount == 1)
        }
    }

    @Test func customStudy_previewBuildsASessionDeck() throws {
        try withScratchCollection("tools-custom-study") { backend, _ in
            try addNote(backend, front: "fresh", tags: "verbs")

            let defaults = try backend.invoke(.customStudyDefaults(deckId: DeckID(1)))
            #expect(defaults.tags.contains { $0.name == "verbs" })

            try backend.invoke(.customStudy(deckId: DeckID(1), mode: .previewNew(days: 1)))
            let session = try #require(try deckTree(backend).first { $0.fullName == "Custom Study Session" })
            #expect(session.isFiltered)
            // A preview session doesn't reschedule, so the engine may count
            // the card outside the "new" column; what matters is it moved in.
            #expect(session.counts.total == 1)
        }
    }

    @Test func customStudy_raisesTheNewLimit() throws {
        try withScratchCollection("tools-custom-limit") { backend, _ in
            try addNote(backend, front: "fresh")
            try backend.invoke(.customStudy(deckId: DeckID(1), mode: .increaseNewLimit(5)))
            let defaults = try backend.invoke(.customStudyDefaults(deckId: DeckID(1)))
            #expect(defaults.extendNew == 5, "the engine remembers the last extension as the prefill")
        }
    }

    @Test func filteredDeck_createsAndRebuildsFromASearch() throws {
        try withScratchCollection("tools-filtered") { backend, _ in
            try addNote(backend, front: "one", tags: "pick")
            try addNote(backend, front: "two")

            var draft = try backend.invoke(.filteredDeckDraft(deckId: nil))
            #expect(draft.id == DeckID(0))
            draft.name = "Picked"
            draft.primary = .init(search: "tag:pick", limit: 50, order: .added)
            let id = try backend.invoke(.saveFilteredDeck(draft))
            #expect(id != DeckID(0))

            let reloaded = try backend.invoke(.filteredDeckDraft(deckId: id))
            #expect(reloaded.name == "Picked")
            #expect(reloaded.primary.search == "tag:pick")
            #expect(reloaded.primary.order == .added)
            #expect(reloaded.secondary == nil, "a new deck starts with Filter 2 off")
            let built = try #require(try deckTree(backend).first { $0.id == id })
            #expect(built.isFiltered)
            #expect(built.counts.newCount == 1, "only the tagged note matches")
        }
    }

    @Test func filteredDeck_withNoMatchesIsAnError() throws {
        try withScratchCollection("tools-filtered-empty") { backend, _ in
            try addNote(backend, front: "one")
            var draft = try backend.invoke(.filteredDeckDraft(deckId: nil))
            draft.primary.search = "tag:nothing-has-this"
            #expect(throws: (any Error).self) { try backend.invoke(.saveFilteredDeck(draft)) }
        }
    }
}
