//
//  StudyToolsTests.swift
//  AppSharedTests
//

import Testing
import Foundation
import AnkiKit
@testable import AppShared

@Suite struct CardInfoFormatterTests {
    private func info(
        difficulty: Double? = nil,
        ease: Int = 0,
        dueDate: Int64? = nil,
        duePosition: Int? = nil,
        reviews: Int = 0,
        originalDeck: String? = nil
    ) -> CardStatsInfo {
        CardStatsInfo(
            cardId: CardID(1), noteId: NoteID(2), deck: "Filtered", originalDeck: originalDeck,
            preset: "Default", notetype: "Basic", cardType: "Card 1",
            added: 0, firstReview: nil, latestReview: nil,
            dueDate: dueDate, duePosition: duePosition,
            interval: 0, easePermille: ease, reviews: reviews, lapses: 0,
            averageSeconds: 4, totalSeconds: 8,
            stability: nil, difficulty: difficulty, retrievability: nil, desiredRetention: nil,
            revlog: []
        )
    }

    private func value(_ label: String, in rows: [CardInfoFormatter.Row]) -> String? {
        rows.first { $0.label == label }?.value
    }

    @Test func fsrs_difficulty_is_shown_as_percent_instead_of_ease() {
        let rows = CardInfoFormatter.summaryRows(info(difficulty: 5.5, ease: 2500))
        #expect(value("Difficulty", in: rows) == "50%")
        #expect(value("Ease", in: rows) == nil)
    }

    @Test func sm2_ease_is_shown_when_no_memory_state() {
        let rows = CardInfoFormatter.summaryRows(info(ease: 2500))
        #expect(value("Ease", in: rows) == "250%")
    }

    @Test func new_cards_show_position_not_due() {
        let rows = CardInfoFormatter.summaryRows(info(duePosition: 17))
        #expect(value("Position", in: rows) == "#17")
        #expect(value("Due", in: rows) == nil)
    }

    @Test func timings_only_after_reviews() {
        #expect(value("Average Time", in: CardInfoFormatter.summaryRows(info())) == nil)
        #expect(value("Average Time", in: CardInfoFormatter.summaryRows(info(reviews: 2))) == "4.0s")
    }

    @Test func filtered_cards_name_their_home_deck() {
        let rows = CardInfoFormatter.summaryRows(info(originalDeck: "French"))
        #expect(value("Deck", in: rows) == "French (filtered: Filtered)")
    }

    @Test func durations_scale_like_anki() {
        #expect(CardInfoFormatter.duration(seconds: 30) == "30s")
        #expect(CardInfoFormatter.duration(seconds: 600) == "10m")
        #expect(CardInfoFormatter.duration(seconds: 7200) == "2h")
        #expect(CardInfoFormatter.duration(days: 4) == "4d")
        #expect(CardInfoFormatter.duration(days: 60) == "2.0mo")
        #expect(CardInfoFormatter.duration(days: 730) == "2.0y")
    }

    @Test func rating_labels() {
        #expect(CardInfoFormatter.ratingLabel(1) == "Again")
        #expect(CardInfoFormatter.ratingLabel(4) == "Easy")
        #expect(CardInfoFormatter.ratingLabel(0) == "Manual")
    }
}

@Suite struct DeckPickerTests {
    private let tree: [DeckTreeNode] = [
        DeckTreeNode(id: DeckID(1), name: "A", fullName: "A", children: [
            DeckTreeNode(id: DeckID(2), name: "B", fullName: "A::B", children: [
                DeckTreeNode(id: DeckID(3), name: "C", fullName: "A::B::C"),
            ]),
            DeckTreeNode(id: DeckID(4), name: "F", fullName: "A::F", isFiltered: true),
        ]),
        DeckTreeNode(id: DeckID(5), name: "D", fullName: "D"),
    ]

    @Test func flatten_drops_filtered_decks_and_tracks_depth() {
        let options = DeckPickerSheet.flatten(tree, excluded: [])
        #expect(options.map(\.id) == [DeckID(1), DeckID(2), DeckID(3), DeckID(5)])
        #expect(options.map(\.depth) == [0, 1, 2, 0])
        #expect(options[2].leafName == "C")
    }

    @Test func move_excludes_the_whole_subtree() {
        let subtree = DeckPickerSheet.subtreeIDs(of: DeckID(2), in: tree)
        #expect(subtree == [DeckID(2), DeckID(3)])
        let options = DeckPickerSheet.flatten(tree, excluded: subtree)
        #expect(options.map(\.id) == [DeckID(1), DeckID(5)])
    }
}
