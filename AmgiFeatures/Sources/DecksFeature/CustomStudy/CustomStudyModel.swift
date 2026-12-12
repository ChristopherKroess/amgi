//
//  CustomStudyModel.swift
//  DecksFeature
//
//  State for Anki's Custom Study dialog.
//

import Foundation
import AppShared
import AnkiKit
import AnkiClients
import Dependencies

@Observable
@MainActor
final class CustomStudyModel {
    enum Option: String, CaseIterable, Identifiable {
        case newLimit, reviewLimit, forgotten, ahead, preview, cram

        var id: String { rawValue }

        var title: String {
            switch self {
            case .newLimit: "Increase today's new card limit"
            case .reviewLimit: "Increase today's review card limit"
            case .forgotten: "Review forgotten cards"
            case .ahead: "Review ahead"
            case .preview: "Preview new cards"
            case .cram: "Study by card state or tag"
            }
        }

        var systemImage: String {
            switch self {
            case .newLimit: "plus.rectangle.on.rectangle"
            case .reviewLimit: "arrow.clockwise.square"
            case .forgotten: "exclamationmark.arrow.circlepath"
            case .ahead: "forward"
            case .preview: "eye"
            case .cram: "tag"
            }
        }

        var fieldLabel: String {
            switch self {
            case .newLimit, .reviewLimit: "Increase by"
            case .forgotten: "Forgotten in the last"
            case .ahead: "Due in the next"
            case .preview: "Added in the last"
            case .cram: "Select"
            }
        }

        var unit: String {
            switch self {
            case .newLimit, .reviewLimit, .cram: "cards"
            case .forgotten, .ahead, .preview: "days"
            }
        }
    }

    enum TagState: Equatable { case unused, include, exclude }

    let deckId: DeckID

    var option: Option = .newLimit {
        didSet { if oldValue != option { amountText = defaultAmount(for: option) } }
    }
    var amountText = "10"
    var cramKind: CustomStudyMode.CramKind = .new
    var tagStates: [String: TagState] = [:]
    private(set) var defaults: CustomStudyDefaults?
    private(set) var loadError: String?
    var isRunning = false

    @ObservationIgnored @Dependency(\.deckClient) private var deckClient
    @ObservationIgnored @Dependency(\.collectionStore) private var store

    init(deckId: DeckID) {
        self.deckId = deckId
    }

    var tagNames: [String] { defaults?.tags.map(\.name) ?? [] }

    var amount: UInt32? {
        guard let value = UInt32(amountText.trimmingCharacters(in: .whitespaces)), value > 0, value <= 9_999 else {
            return nil
        }
        return value
    }

    /// The "N cards available" hint under the limit options.
    var availabilityHint: String? {
        guard let defaults else { return nil }
        switch option {
        case .newLimit:
            return Self.availability(defaults.availableNew, children: defaults.availableNewInChildren, noun: "new")
        case .reviewLimit:
            return Self.availability(defaults.availableReview, children: defaults.availableReviewInChildren, noun: "review")
        default:
            return nil
        }
    }

    static func availability(_ count: Int, children: Int, noun: String) -> String {
        let base = "\(count) \(noun) card\(count == 1 ? "" : "s") available beyond today's limit"
        return children > 0 ? base + " (\(children) more in subdecks)" : base + "."
    }

    func load() async {
        do {
            let loaded = try await deckClient.customStudyDefaults(deckId)
            defaults = loaded
            tagStates = Dictionary(uniqueKeysWithValues: loaded.tags.map {
                ($0.name, $0.include ? TagState.include : ($0.exclude ? .exclude : .unused))
            })
            amountText = defaultAmount(for: option)
        } catch {
            loadError = error.localizedDescription
        }
    }

    func cycleTag(_ name: String) {
        tagStates[name] = switch tagStates[name] ?? .unused {
        case .unused: .include
        case .include: .exclude
        case .exclude: .unused
        }
    }

    var mode: CustomStudyMode? {
        guard let amount else { return nil }
        switch option {
        case .newLimit: return .increaseNewLimit(Int32(amount))
        case .reviewLimit: return .increaseReviewLimit(Int32(amount))
        case .forgotten: return .reviewForgotten(days: amount)
        case .ahead: return .reviewAhead(days: amount)
        case .preview: return .previewNew(days: amount)
        case .cram:
            let include = tagStates.filter { $0.value == .include }.map(\.key).sorted()
            let exclude = tagStates.filter { $0.value == .exclude }.map(\.key).sorted()
            return .cram(kind: cramKind, limit: amount, includeTags: include, excludeTags: exclude)
        }
    }

    enum Outcome: Equatable {
        /// Today's limits went up; study the same deck.
        case limitsRaised
        /// A "Custom Study Session" deck was built.
        case sessionDeck(DeckInfo?)
        case failure(String)
    }

    func run() async -> Outcome {
        guard let mode else { return .failure("Enter a number between 1 and 9999.") }
        isRunning = true
        defer { isRunning = false }
        do {
            try await deckClient.customStudy(deckId, mode)
            store.apply(CollectionChanges(card: true, deck: true, studyQueues: true))
            guard mode.createsFilteredDeck else { return .limitsRaised }
            let decks = try? await deckClient.fetchAll()
            let session = decks?.first { $0.name == Self.sessionDeckName }
            return .sessionDeck(session)
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    private static func positive(_ value: Int?) -> Int? {
        guard let value, value > 0 else { return nil }
        return value
    }

    /// The name Anki's engine gives the deck custom study builds.
    static let sessionDeckName = "Custom Study Session"

    private func defaultAmount(for option: Option) -> String {
        switch option {
        case .newLimit: "\(Self.positive(defaults?.extendNew) ?? 10)"
        case .reviewLimit: "\(Self.positive(defaults?.extendReview) ?? 50)"
        case .forgotten, .ahead, .preview: "1"
        case .cram: "100"
        }
    }
}
