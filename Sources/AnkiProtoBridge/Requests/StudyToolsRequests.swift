//
//  StudyToolsRequests.swift
//  AnkiProtoBridge
//
//  Requests behind the AnkiMobile study tools: card info, custom study,
//  unbury, filtered-deck creation, repositioning, change deck and moving
//  decks.
//

import Foundation
public import AnkiBackend
public import AnkiKit
import AnkiProto
import SwiftProtobuf

// MARK: - Card info

extension Request where Response == CardStatsInfo {
    /// The summary and review history Anki's Card Info screen shows.
    public static func cardStats(cardId: CardID) -> Self {
        Self(
            serviceId: ServiceID.stats,
            methodId: StatsMethod.cardStats,
            encode: {
                var proto = Anki_Cards_CardId()
                proto.cid = cardId.rawValue
                return try proto.serializedData()
            },
            decode: { bytes in
                CardStatsInfo(try Anki_Stats_CardStatsResponse(serializedBytes: bytes))
            }
        )
    }
}

extension CardStatsInfo {
    init(_ p: Anki_Stats_CardStatsResponse) {
        self.init(
            cardId: CardID(p.cardID),
            noteId: NoteID(p.noteID),
            deck: p.deck,
            originalDeck: p.hasOriginalDeck && !p.originalDeck.isEmpty ? p.originalDeck : nil,
            preset: p.preset,
            notetype: p.notetype,
            cardType: p.cardType,
            added: p.added,
            firstReview: p.hasFirstReview ? p.firstReview : nil,
            latestReview: p.hasLatestReview ? p.latestReview : nil,
            dueDate: p.hasDueDate ? p.dueDate : nil,
            duePosition: p.hasDuePosition ? Int(p.duePosition) : nil,
            interval: Int(p.interval),
            easePermille: Int(p.ease),
            reviews: Int(p.reviews),
            lapses: Int(p.lapses),
            averageSeconds: Double(p.averageSecs),
            totalSeconds: Double(p.totalSecs),
            stability: p.hasMemoryState ? Double(p.memoryState.stability) : nil,
            difficulty: p.hasMemoryState ? Double(p.memoryState.difficulty) : nil,
            retrievability: p.hasFsrsRetrievability ? Double(p.fsrsRetrievability) : nil,
            desiredRetention: p.hasDesiredRetention ? Double(p.desiredRetention) : nil,
            revlog: p.revlog.map { e in
                CardStatsInfo.RevlogEntry(
                    time: e.time,
                    kind: .init(e.reviewKind),
                    rating: Int(e.buttonChosen),
                    interval: Int(e.interval),
                    easePermille: Int(e.ease),
                    takenSeconds: Double(e.takenSecs),
                    stability: e.hasMemoryState ? Double(e.memoryState.stability) : nil,
                    difficulty: e.hasMemoryState ? Double(e.memoryState.difficulty) : nil
                )
            }
        )
    }
}

extension CardStatsInfo.RevlogEntry.Kind {
    init(_ proto: Anki_Stats_RevlogEntry.ReviewKind) {
        switch proto {
        case .learning: self = .learning
        case .review: self = .review
        case .relearning: self = .relearning
        case .filtered: self = .filtered
        case .manual: self = .manual
        case .rescheduled: self = .rescheduled
        case .UNRECOGNIZED: self = .manual
        }
    }
}

// MARK: - Custom study

extension Request where Response == CustomStudyDefaults {
    public static func customStudyDefaults(deckId: DeckID) -> Self {
        Self(
            serviceId: ServiceID.scheduler,
            methodId: SchedulerMethod.customStudyDefaults,
            encode: {
                var proto = Anki_Scheduler_CustomStudyDefaultsRequest()
                proto.deckID = deckId.rawValue
                return try proto.serializedData()
            },
            decode: { bytes in
                let p = try Anki_Scheduler_CustomStudyDefaultsResponse(serializedBytes: bytes)
                return CustomStudyDefaults(
                    tags: p.tags.map { .init(name: $0.name, include: $0.include, exclude: $0.exclude) },
                    extendNew: Int(p.extendNew),
                    extendReview: Int(p.extendReview),
                    availableNew: Int(p.availableNew),
                    availableReview: Int(p.availableReview),
                    availableNewInChildren: Int(p.availableNewInChildren),
                    availableReviewInChildren: Int(p.availableReviewInChildren)
                )
            }
        )
    }
}

extension Request where Response == Void {
    /// Runs one Custom Study option. The limit options raise today's limits
    /// in place; the others (re)build the "Custom Study Session" filtered deck
    /// and make it the current deck.
    public static func customStudy(deckId: DeckID, mode: CustomStudyMode) -> Self {
        Self(
            serviceId: ServiceID.scheduler,
            methodId: SchedulerMethod.customStudy,
            encode: {
                var proto = Anki_Scheduler_CustomStudyRequest()
                proto.deckID = deckId.rawValue
                switch mode {
                case .increaseNewLimit(let delta):
                    proto.newLimitDelta = delta
                case .increaseReviewLimit(let delta):
                    proto.reviewLimitDelta = delta
                case .reviewForgotten(let days):
                    proto.forgotDays = days
                case .reviewAhead(let days):
                    proto.reviewAheadDays = days
                case .previewNew(let days):
                    proto.previewDays = days
                case .cram(let kind, let limit, let include, let exclude):
                    var cram = Anki_Scheduler_CustomStudyRequest.Cram()
                    cram.kind = switch kind {
                    case .due: .due
                    case .new: .new
                    case .review: .review
                    case .all: .all
                    }
                    cram.cardLimit = limit
                    cram.tagsToInclude = include
                    cram.tagsToExclude = exclude
                    proto.cram = cram
                }
                return try proto.serializedData()
            },
            decode: { _ in () }
        )
    }

    /// Restores buried cards in a deck (and its children) to their queues.
    public static func unburyDeck(deckId: DeckID) -> Self {
        Self(
            serviceId: ServiceID.scheduler,
            methodId: SchedulerMethod.unburyDeck,
            encode: {
                var proto = Anki_Scheduler_UnburyDeckRequest()
                proto.deckID = deckId.rawValue
                proto.mode = .all
                return try proto.serializedData()
            },
            decode: { _ in () }
        )
    }
}

// MARK: - Counted batch operations

extension Request where Response == Int {
    /// Moves cards to another deck. Returns the number of cards changed.
    public static func setDeck(cardIds: [CardID], deckId: DeckID) -> Self {
        Self(
            serviceId: ServiceID.cards,
            methodId: CardsMethod.setDeck,
            encode: {
                var proto = Anki_Cards_SetDeckRequest()
                proto.cardIds = cardIds.map(\.rawValue)
                proto.deckID = deckId.rawValue
                return try proto.serializedData()
            },
            decode: { bytes in
                Int(try Anki_Collection_OpChangesWithCount(serializedBytes: bytes).count)
            }
        )
    }

    /// Repositions new cards in the new queue. Non-new cards are ignored by
    /// the engine. Returns the number of cards changed.
    public static func repositionNewCards(cardIds: [CardID], options: RepositionOptions) -> Self {
        Self(
            serviceId: ServiceID.scheduler,
            methodId: SchedulerMethod.sortCards,
            encode: {
                var proto = Anki_Scheduler_SortCardsRequest()
                proto.cardIds = cardIds.map(\.rawValue)
                proto.startingFrom = UInt32(clamping: max(0, options.start))
                proto.stepSize = UInt32(clamping: max(1, options.step))
                proto.randomize = options.randomize
                proto.shiftExisting = options.shiftExisting
                return try proto.serializedData()
            },
            decode: { bytes in
                Int(try Anki_Collection_OpChangesWithCount(serializedBytes: bytes).count)
            }
        )
    }

    /// Moves decks under a new parent; `nil` moves them to the top level.
    /// Returns the number of decks moved.
    public static func reparentDecks(deckIds: [DeckID], newParent: DeckID?) -> Self {
        Self(
            serviceId: ServiceID.decks,
            methodId: DecksMethod.reparentDecks,
            encode: {
                var proto = Anki_Decks_ReparentDecksRequest()
                proto.deckIds = deckIds.map(\.rawValue)
                proto.newParent = newParent?.rawValue ?? 0
                return try proto.serializedData()
            },
            decode: { bytes in
                Int(try Anki_Collection_OpChangesWithCount(serializedBytes: bytes).count)
            }
        )
    }
}

extension Request where Response == RepositionOptions {
    /// The randomize/shift choices the user made last time.
    public static func repositionDefaults() -> Self {
        Self(
            serviceId: ServiceID.scheduler,
            methodId: SchedulerMethod.repositionDefaults,
            encode: { try Anki_Generic_Empty().serializedData() },
            decode: { bytes in
                let p = try Anki_Scheduler_RepositionDefaultsResponse(serializedBytes: bytes)
                return RepositionOptions(randomize: p.random, shiftExisting: p.shift)
            }
        )
    }
}

// MARK: - Filtered decks

extension Request where Response == FilteredDeckDraft {
    /// Loads a filtered deck for editing. `nil` asks the engine for a new
    /// deck's defaults (name "Filtered Deck N", search on the current deck).
    public static func filteredDeckDraft(deckId: DeckID?) -> Self {
        Self(
            serviceId: ServiceID.decks,
            methodId: DecksMethod.getOrCreateFilteredDeck,
            encode: {
                var proto = Anki_Decks_DeckId()
                proto.did = deckId?.rawValue ?? 0
                return try proto.serializedData()
            },
            decode: { bytes in
                FilteredDeckDraft(try Anki_Decks_FilteredDeckForUpdate(serializedBytes: bytes))
            }
        )
    }
}

extension Request where Response == DeckID {
    /// Creates or updates a filtered deck and builds it. Throws when the
    /// search matches no cards, as Anki desktop does.
    public static func saveFilteredDeck(_ draft: FilteredDeckDraft) -> Self {
        Self(
            serviceId: ServiceID.decks,
            methodId: DecksMethod.addOrUpdateFilteredDeck,
            encode: {
                var config = (try? Anki_Decks_Deck.Filtered(serializedBytes: draft.configBytes))
                    ?? Anki_Decks_Deck.Filtered()
                config.reschedule = draft.reschedule
                var terms = [draft.primary.proto]
                if let secondary = draft.secondary,
                   !secondary.search.trimmingCharacters(in: .whitespaces).isEmpty {
                    terms.append(secondary.proto)
                }
                config.searchTerms = terms

                var proto = Anki_Decks_FilteredDeckForUpdate()
                proto.id = draft.id.rawValue
                proto.name = draft.name
                proto.config = config
                proto.allowEmpty = false
                return try proto.serializedData()
            },
            decode: { bytes in
                DeckID(try Anki_Collection_OpChangesWithId(serializedBytes: bytes).id)
            }
        )
    }
}

extension FilteredDeckDraft {
    init(_ p: Anki_Decks_FilteredDeckForUpdate) {
        let terms = p.config.searchTerms.map(Term.init)
        self.init(
            id: DeckID(p.id),
            name: p.name,
            reschedule: p.config.reschedule,
            primary: terms.first ?? Term(search: "", limit: 100, order: .random),
            // The engine's blank deck carries a pre-filled second term that
            // Anki desktop leaves switched off; only an existing deck's second
            // term is a live "Filter 2".
            secondary: p.id != 0 && terms.count > 1 ? terms[1] : nil,
            configBytes: (try? p.config.serializedData()) ?? Data()
        )
    }
}

extension FilteredDeckDraft.Term {
    init(_ p: Anki_Decks_Deck.Filtered.SearchTerm) {
        self.init(
            search: p.search,
            limit: Int(p.limit),
            order: FilteredDeckDraft.Order(rawValue: p.order.rawValue) ?? .random
        )
    }

    var proto: Anki_Decks_Deck.Filtered.SearchTerm {
        var term = Anki_Decks_Deck.Filtered.SearchTerm()
        term.search = search
        term.limit = UInt32(clamping: max(1, limit))
        term.order = .init(rawValue: order.rawValue) ?? .random
        return term
    }
}
