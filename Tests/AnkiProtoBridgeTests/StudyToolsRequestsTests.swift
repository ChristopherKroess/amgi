//
//  StudyToolsRequestsTests.swift
//  AnkiProtoBridgeTests
//

import Testing
import Foundation
import AnkiKit
@testable import AnkiProtoBridge
@testable import AnkiBackend
import AnkiProto
private import SwiftProtobuf

@Suite struct StudyToolsRequestsTests {
    // MARK: - Method IDs
    //
    // Backend scheduler methods sit 3 past their collection-level index in
    // scheduler.proto (BackendSchedulerService prepends three). These pin the
    // indices so a proto reorder upstream fails here, not at runtime.

    @Test func methodIDs_match_proto_order() {
        #expect(SchedulerMethod.unburyDeck == 10 + 3)
        #expect(SchedulerMethod.sortCards == 18 + 3)
        #expect(SchedulerMethod.customStudy == 24 + 3)
        #expect(SchedulerMethod.customStudyDefaults == 25 + 3)
        #expect(SchedulerMethod.repositionDefaults == 26 + 3)
        #expect(DecksMethod.reparentDecks == 17)
        #expect(DecksMethod.getOrCreateFilteredDeck == 19)
        #expect(DecksMethod.addOrUpdateFilteredDeck == 20)
        #expect(CardsMethod.setDeck == 3)
        #expect(StatsMethod.cardStats == 0)
    }

    // MARK: - Custom study

    @Test func customStudy_encodes_each_mode() throws {
        func decode(_ mode: CustomStudyMode) throws -> Anki_Scheduler_CustomStudyRequest {
            let request: Request<Void> = .customStudy(deckId: DeckID(5), mode: mode)
            #expect(request.serviceId == ServiceID.scheduler)
            #expect(request.methodId == SchedulerMethod.customStudy)
            return try Anki_Scheduler_CustomStudyRequest(serializedBytes: request.body)
        }

        #expect(try decode(.increaseNewLimit(12)).value == .newLimitDelta(12))
        #expect(try decode(.increaseReviewLimit(30)).value == .reviewLimitDelta(30))
        #expect(try decode(.reviewForgotten(days: 2)).value == .forgotDays(2))
        #expect(try decode(.reviewAhead(days: 3)).value == .reviewAheadDays(3))
        #expect(try decode(.previewNew(days: 4)).value == .previewDays(4))

        let cram = try decode(.cram(kind: .review, limit: 50, includeTags: ["a"], excludeTags: ["b"]))
        #expect(cram.deckID == 5)
        #expect(cram.cram.kind == .review)
        #expect(cram.cram.cardLimit == 50)
        #expect(cram.cram.tagsToInclude == ["a"])
        #expect(cram.cram.tagsToExclude == ["b"])
    }

    @Test func customStudyMode_only_limits_skip_the_session_deck() {
        #expect(!CustomStudyMode.increaseNewLimit(1).createsFilteredDeck)
        #expect(!CustomStudyMode.increaseReviewLimit(1).createsFilteredDeck)
        #expect(CustomStudyMode.reviewForgotten(days: 1).createsFilteredDeck)
        #expect(CustomStudyMode.cram(kind: .all, limit: 1, includeTags: [], excludeTags: []).createsFilteredDeck)
    }

    @Test func customStudyDefaults_decodes_counts_and_tags() throws {
        var proto = Anki_Scheduler_CustomStudyDefaultsResponse()
        proto.availableNew = 40
        proto.availableReviewInChildren = 3
        var tag = Anki_Scheduler_CustomStudyDefaultsResponse.Tag()
        tag.name = "verbs"
        tag.include = true
        proto.tags = [tag]
        let request: Request<CustomStudyDefaults> = .customStudyDefaults(deckId: DeckID(1))
        let decoded = try request.decode(proto.serializedData())
        #expect(decoded.availableNew == 40)
        #expect(decoded.availableReviewInChildren == 3)
        #expect(decoded.tags == [.init(name: "verbs", include: true, exclude: false)])
    }

    // MARK: - Batch ops

    @Test func setDeck_encodes_cards_and_target() throws {
        let request: Request<Int> = .setDeck(cardIds: [CardID(1), CardID(2)], deckId: DeckID(9))
        #expect(request.serviceId == ServiceID.cards)
        let proto = try Anki_Cards_SetDeckRequest(serializedBytes: request.body)
        #expect(proto.cardIds == [1, 2])
        #expect(proto.deckID == 9)
    }

    @Test func reposition_clamps_start_and_step() throws {
        let request: Request<Int> = .repositionNewCards(
            cardIds: [CardID(4)],
            options: RepositionOptions(start: -5, step: 0, randomize: true, shiftExisting: true)
        )
        let proto = try Anki_Scheduler_SortCardsRequest(serializedBytes: request.body)
        #expect(proto.startingFrom == 0)
        #expect(proto.stepSize == 1)
        #expect(proto.randomize)
        #expect(proto.shiftExisting)
    }

    @Test func reparent_to_top_level_sends_zero() throws {
        let request: Request<Int> = .reparentDecks(deckIds: [DeckID(3)], newParent: nil)
        let proto = try Anki_Decks_ReparentDecksRequest(serializedBytes: request.body)
        #expect(proto.deckIds == [3])
        #expect(proto.newParent == 0)
    }

    // MARK: - Filtered decks

    @Test func filteredDeck_round_trips_and_keeps_untouched_config() throws {
        var term = Anki_Decks_Deck.Filtered.SearchTerm()
        term.search = "deck:French is:due"
        term.limit = 80
        term.order = .due
        var config = Anki_Decks_Deck.Filtered()
        config.reschedule = true
        config.searchTerms = [term]
        config.previewAgainSecs = 77
        var loaded = Anki_Decks_FilteredDeckForUpdate()
        loaded.id = 0
        loaded.name = "Filtered Deck 1"
        loaded.config = config

        let load: Request<FilteredDeckDraft> = .filteredDeckDraft(deckId: nil)
        var draft = try load.decode(loaded.serializedData())
        #expect(draft.primary == .init(search: "deck:French is:due", limit: 80, order: .due))
        #expect(draft.secondary == nil)

        // An existing deck's second term is a live Filter 2.
        var existing = loaded
        existing.id = 9
        var second = Anki_Decks_Deck.Filtered.SearchTerm()
        second.search = "is:new"
        existing.config.searchTerms.append(second)
        let reloaded: Request<FilteredDeckDraft> = .filteredDeckDraft(deckId: DeckID(9))
        #expect(try reloaded.decode(existing.serializedData()).secondary?.search == "is:new")

        draft.reschedule = false
        draft.secondary = .init(search: "tag:x", limit: 5, order: .random)
        let save: Request<DeckID> = .saveFilteredDeck(draft)
        #expect(save.methodId == DecksMethod.addOrUpdateFilteredDeck)
        let sent = try Anki_Decks_FilteredDeckForUpdate(serializedBytes: save.body)
        #expect(sent.name == "Filtered Deck 1")
        #expect(!sent.config.reschedule)
        #expect(sent.config.searchTerms.count == 2)
        #expect(sent.config.searchTerms[1].search == "tag:x")
        #expect(sent.config.previewAgainSecs == 77, "fields the draft doesn't edit must survive")
        #expect(!sent.allowEmpty)
    }

    @Test func filteredDeck_drops_blank_second_filter() throws {
        let draft = FilteredDeckDraft(
            id: DeckID(2),
            name: "F",
            reschedule: true,
            primary: .init(search: "is:new", limit: 10, order: .added),
            secondary: .init(search: "  ", limit: 10, order: .random)
        )
        let save: Request<DeckID> = .saveFilteredDeck(draft)
        let sent = try Anki_Decks_FilteredDeckForUpdate(serializedBytes: save.body)
        #expect(sent.config.searchTerms.count == 1)
        #expect(sent.id == 2)
    }

    // MARK: - Card info

    @Test func cardStats_decodes_summary_and_history() throws {
        var proto = Anki_Stats_CardStatsResponse()
        proto.cardID = 11
        proto.noteID = 22
        proto.deck = "Default"
        proto.added = 1_700_000_000
        proto.reviews = 3
        proto.interval = 12
        var memory = Anki_Cards_FsrsMemoryState()
        memory.stability = 10
        memory.difficulty = 5.5
        proto.memoryState = memory
        proto.fsrsRetrievability = 0.9
        var entry = Anki_Stats_CardStatsResponse.StatsRevlogEntry()
        entry.time = 1_700_000_100
        entry.reviewKind = .relearning
        entry.buttonChosen = 1
        proto.revlog = [entry]

        let request: Request<CardStatsInfo> = .cardStats(cardId: CardID(11))
        #expect(request.serviceId == ServiceID.stats)
        let info = try request.decode(proto.serializedData())
        #expect(info.cardId == CardID(11))
        #expect(info.noteId == NoteID(22))
        #expect(info.firstReview == nil)
        #expect(info.stability == 10)
        #expect(info.difficulty == 5.5)
        #expect(info.retrievability.map { abs($0 - 0.9) < 0.0001 } == true)
        #expect(info.revlog.first?.kind == .relearning)
        #expect(info.revlog.first?.rating == 1)
    }
}
