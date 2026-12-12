//
//  StudyTools.swift
//  AnkiKit
//
//  Domain types for the AnkiMobile study tools: card info, custom study,
//  filtered decks and repositioning.
//

public import Foundation

// MARK: - Card info

/// Everything Anki's "Card Info" screen shows for one card: the summary
/// block plus the full review history. Mirrors `CardStatsResponse`.
public struct CardStatsInfo: Sendable, Equatable {
    public struct RevlogEntry: Sendable, Equatable, Identifiable {
        public enum Kind: Sendable, Equatable {
            case learning, review, relearning, filtered, manual, rescheduled

            public var label: String {
                switch self {
                case .learning: "Learn"
                case .review: "Review"
                case .relearning: "Relearn"
                case .filtered: "Filtered"
                case .manual: "Manual"
                case .rescheduled: "Rescheduled"
                }
            }
        }

        public var id: Int64 { time }
        /// Unix seconds.
        public let time: Int64
        public let kind: Kind
        /// 1 = Again … 4 = Easy; 0 for manual entries.
        public let rating: Int
        /// Seconds.
        public let interval: Int
        /// Per mille; 0 under FSRS.
        public let easePermille: Int
        public let takenSeconds: Double
        public let stability: Double?
        public let difficulty: Double?

        public init(
            time: Int64,
            kind: Kind,
            rating: Int,
            interval: Int,
            easePermille: Int,
            takenSeconds: Double,
            stability: Double? = nil,
            difficulty: Double? = nil
        ) {
            self.time = time
            self.kind = kind
            self.rating = rating
            self.interval = interval
            self.easePermille = easePermille
            self.takenSeconds = takenSeconds
            self.stability = stability
            self.difficulty = difficulty
        }
    }

    public let cardId: CardID
    public let noteId: NoteID
    public let deck: String
    public let originalDeck: String?
    public let preset: String
    public let notetype: String
    public let cardType: String
    /// Unix seconds.
    public let added: Int64
    public let firstReview: Int64?
    public let latestReview: Int64?
    /// Unix seconds, for cards with a due date.
    public let dueDate: Int64?
    /// New-queue position, for new cards.
    public let duePosition: Int?
    /// Days.
    public let interval: Int
    public let easePermille: Int
    public let reviews: Int
    public let lapses: Int
    public let averageSeconds: Double
    public let totalSeconds: Double
    public let stability: Double?
    /// FSRS difficulty on the 1…10 scale.
    public let difficulty: Double?
    public let retrievability: Double?
    public let desiredRetention: Double?
    /// Newest first.
    public let revlog: [RevlogEntry]

    public init(
        cardId: CardID,
        noteId: NoteID,
        deck: String,
        originalDeck: String?,
        preset: String,
        notetype: String,
        cardType: String,
        added: Int64,
        firstReview: Int64?,
        latestReview: Int64?,
        dueDate: Int64?,
        duePosition: Int?,
        interval: Int,
        easePermille: Int,
        reviews: Int,
        lapses: Int,
        averageSeconds: Double,
        totalSeconds: Double,
        stability: Double?,
        difficulty: Double?,
        retrievability: Double?,
        desiredRetention: Double?,
        revlog: [RevlogEntry]
    ) {
        self.cardId = cardId
        self.noteId = noteId
        self.deck = deck
        self.originalDeck = originalDeck
        self.preset = preset
        self.notetype = notetype
        self.cardType = cardType
        self.added = added
        self.firstReview = firstReview
        self.latestReview = latestReview
        self.dueDate = dueDate
        self.duePosition = duePosition
        self.interval = interval
        self.easePermille = easePermille
        self.reviews = reviews
        self.lapses = lapses
        self.averageSeconds = averageSeconds
        self.totalSeconds = totalSeconds
        self.stability = stability
        self.difficulty = difficulty
        self.retrievability = retrievability
        self.desiredRetention = desiredRetention
        self.revlog = revlog
    }
}

// MARK: - Custom study

/// The six options of Anki's Custom Study dialog.
public enum CustomStudyMode: Sendable, Equatable {
    public enum CramKind: Sendable, Equatable, CaseIterable {
        /// Due cards, in due order (rescheduled).
        case due
        /// New cards only, in added order.
        case new
        /// Review cards, in random order.
        case review
        /// All cards in random order; reviews are not rescheduled.
        case all

        public var label: String {
            switch self {
            case .due: "Due cards only"
            case .new: "New cards only"
            case .review: "Review cards in random order"
            case .all: "All review cards in random order (no rescheduling)"
            }
        }
    }

    case increaseNewLimit(Int32)
    case increaseReviewLimit(Int32)
    case reviewForgotten(days: UInt32)
    case reviewAhead(days: UInt32)
    case previewNew(days: UInt32)
    case cram(kind: CramKind, limit: UInt32, includeTags: [String], excludeTags: [String])

    /// The modes that build a "Custom Study Session" filtered deck rather
    /// than raising today's limits in place.
    public var createsFilteredDeck: Bool {
        switch self {
        case .increaseNewLimit, .increaseReviewLimit: false
        default: true
        }
    }
}

/// Prefill for the Custom Study dialog.
public struct CustomStudyDefaults: Sendable, Equatable {
    public struct Tag: Sendable, Equatable, Hashable {
        public let name: String
        public var include: Bool
        public var exclude: Bool
        public init(name: String, include: Bool, exclude: Bool) {
            self.name = name
            self.include = include
            self.exclude = exclude
        }
    }

    public var tags: [Tag]
    public var extendNew: Int
    public var extendReview: Int
    public var availableNew: Int
    public var availableReview: Int
    public var availableNewInChildren: Int
    public var availableReviewInChildren: Int

    public init(
        tags: [Tag] = [],
        extendNew: Int = 0,
        extendReview: Int = 0,
        availableNew: Int = 0,
        availableReview: Int = 0,
        availableNewInChildren: Int = 0,
        availableReviewInChildren: Int = 0
    ) {
        self.tags = tags
        self.extendNew = extendNew
        self.extendReview = extendReview
        self.availableNew = availableNew
        self.availableReview = availableReview
        self.availableNewInChildren = availableNewInChildren
        self.availableReviewInChildren = availableReviewInChildren
    }
}

// MARK: - Filtered decks

/// An editable filtered deck, as Anki's "Create Filtered Deck" dialog shows it.
/// `id == 0` means the deck does not exist yet.
public struct FilteredDeckDraft: Sendable, Equatable {
    public enum Order: Int, Sendable, Equatable, CaseIterable, Identifiable {
        case oldestReviewedFirst = 0
        case random = 1
        case intervalsAscending = 2
        case intervalsDescending = 3
        case lapses = 4
        case added = 5
        case due = 6
        case reverseAdded = 7
        case retrievabilityAscending = 8
        case retrievabilityDescending = 9
        case relativeOverdueness = 10

        public var id: Int { rawValue }

        public var label: String {
            switch self {
            case .oldestReviewedFirst: "Oldest seen first"
            case .random: "Random"
            case .intervalsAscending: "Increasing intervals"
            case .intervalsDescending: "Decreasing intervals"
            case .lapses: "Most lapses"
            case .added: "Order added"
            case .due: "Order due"
            case .reverseAdded: "Latest added first"
            case .retrievabilityAscending: "Retrievability ascending"
            case .retrievabilityDescending: "Retrievability descending"
            case .relativeOverdueness: "Relative overdueness"
            }
        }
    }

    public struct Term: Sendable, Equatable {
        public var search: String
        public var limit: Int
        public var order: Order
        public init(search: String, limit: Int, order: Order) {
            self.search = search
            self.limit = limit
            self.order = order
        }
    }

    public var id: DeckID
    public var name: String
    public var reschedule: Bool
    public var primary: Term
    /// Anki's optional "Filter 2".
    public var secondary: Term?
    /// Opaque bytes of the backend's full config, so fields this draft does
    /// not edit (learning delays, preview timings) survive a round trip.
    package var configBytes: Data

    public init(
        id: DeckID,
        name: String,
        reschedule: Bool,
        primary: Term,
        secondary: Term? = nil,
        configBytes: Data = Data()
    ) {
        self.id = id
        self.name = name
        self.reschedule = reschedule
        self.primary = primary
        self.secondary = secondary
        self.configBytes = configBytes
    }
}

// MARK: - Reposition

/// Options for repositioning new cards in the new queue.
public struct RepositionOptions: Sendable, Equatable {
    public var start: Int
    public var step: Int
    public var randomize: Bool
    public var shiftExisting: Bool

    public init(start: Int = 0, step: Int = 1, randomize: Bool = false, shiftExisting: Bool = false) {
        self.start = start
        self.step = step
        self.randomize = randomize
        self.shiftExisting = shiftExisting
    }
}
