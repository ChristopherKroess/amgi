//
//  CardInfoView.swift
//  AppShared
//
//  Anki's "Card Info" screen: the card's scheduling summary and its full
//  review history. Reached from the review menu and from Browse.
//

public import SwiftUI
import Theme
import AnkiClients
public import AnkiKit
import Dependencies

@MainActor
public struct CardInfoView: View {
    let cardId: CardID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Dependency(\.cardClient) private var cardClient

    @State private var info: CardStatsInfo?
    @State private var errorMessage: String?

    public init(cardId: CardID) {
        self.cardId = cardId
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let info {
                    content(info)
                } else if let errorMessage {
                    ContentUnavailableView {
                        Label("Card Info Unavailable", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Try Again") { Task { await load() } }
                    }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle("Card Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task(id: cardId) { await load() }
    }

    private func load() async {
        errorMessage = nil
        do {
            info = try await cardClient.cardStats(cardId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Content

    private func content(_ info: CardStatsInfo) -> some View {
        List {
            Section {
                ForEach(CardInfoFormatter.summaryRows(info), id: \.label) { row in
                    LabeledContent(row.label) {
                        Text(row.value)
                            .foregroundStyle(palette.textPrimary)
                            .multilineTextAlignment(.trailing)
                            .textSelection(.enabled)
                    }
                    .foregroundStyle(palette.textSecondary)
                    .listRowBackground(palette.surfaceElevated)
                }
            }

            Section {
                if info.revlog.isEmpty {
                    Text("This card has not been reviewed yet.")
                        .foregroundStyle(palette.textSecondary)
                        .listRowBackground(palette.surfaceElevated)
                } else {
                    ForEach(info.revlog) { entry in
                        revlogRow(entry)
                            .listRowBackground(palette.surfaceElevated)
                    }
                }
            } header: {
                Text("Review History")
            }
        }
    }

    private func revlogRow(_ entry: CardStatsInfo.RevlogEntry) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(CardInfoFormatter.dateTime(entry.time))
                    .foregroundStyle(palette.textPrimary)
                Text(entry.kind.label)
                    .amgiFont(.caption)
                    .foregroundStyle(kindColor(entry.kind))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(CardInfoFormatter.ratingLabel(entry.rating))
                    .foregroundStyle(ratingColor(entry.rating))
                Text(CardInfoFormatter.revlogDetail(entry))
                    .amgiFont(.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func ratingColor(_ rating: Int) -> Color {
        switch rating {
        case 1: palette.danger
        case 2: palette.warning
        case 3: palette.positive
        case 4: palette.info
        default: palette.textSecondary
        }
    }

    private func kindColor(_ kind: CardStatsInfo.RevlogEntry.Kind) -> Color {
        switch kind {
        case .learning: palette.cardStateLearning
        case .review: palette.cardStateReview
        case .relearning: palette.cardStateRelearn
        default: palette.textSecondary
        }
    }
}

// MARK: - Formatting

/// Pure formatting for Card Info, kept apart from the view so it can be
/// unit-tested.
public enum CardInfoFormatter {
    public struct Row: Equatable, Sendable {
        public let label: String
        public let value: String
    }

    public static func summaryRows(_ info: CardStatsInfo, now: Date = .now) -> [Row] {
        var rows: [Row] = []
        rows.append(Row(label: "Added", value: date(info.added)))
        if let first = info.firstReview {
            rows.append(Row(label: "First Review", value: date(first)))
        }
        if let latest = info.latestReview {
            rows.append(Row(label: "Latest Review", value: date(latest)))
        }
        if let due = info.dueDate {
            rows.append(Row(label: "Due", value: date(due)))
        } else if let position = info.duePosition {
            rows.append(Row(label: "Position", value: "#\(position)"))
        }
        if info.interval > 0 {
            rows.append(Row(label: "Interval", value: duration(days: Double(info.interval))))
        }
        if let difficulty = info.difficulty {
            // FSRS difficulty is 1…10; Anki presents it as 0…100%.
            rows.append(Row(label: "Difficulty", value: percent((difficulty - 1) / 9)))
        } else if info.easePermille > 0 {
            rows.append(Row(label: "Ease", value: percent(Double(info.easePermille) / 1000, clamped: false)))
        }
        if let stability = info.stability {
            rows.append(Row(label: "Stability", value: duration(days: stability)))
        }
        if let retrievability = info.retrievability {
            rows.append(Row(label: "Retrievability", value: percent(retrievability)))
        }
        rows.append(Row(label: "Reviews", value: "\(info.reviews)"))
        rows.append(Row(label: "Lapses", value: "\(info.lapses)"))
        if info.reviews > 0 {
            rows.append(Row(label: "Average Time", value: seconds(info.averageSeconds)))
            rows.append(Row(label: "Total Time", value: seconds(info.totalSeconds)))
        }
        rows.append(Row(label: "Card Type", value: info.cardType))
        rows.append(Row(label: "Note Type", value: info.notetype))
        rows.append(Row(label: "Deck", value: info.originalDeck.map { "\($0) (filtered: \(info.deck))" } ?? info.deck))
        if !info.preset.isEmpty {
            rows.append(Row(label: "Preset", value: info.preset))
        }
        rows.append(Row(label: "Card ID", value: "\(info.cardId.rawValue)"))
        rows.append(Row(label: "Note ID", value: "\(info.noteId.rawValue)"))
        return rows
    }

    public static func ratingLabel(_ rating: Int) -> String {
        switch rating {
        case 1: "Again"
        case 2: "Hard"
        case 3: "Good"
        case 4: "Easy"
        default: "Manual"
        }
    }

    public static func revlogDetail(_ entry: CardStatsInfo.RevlogEntry) -> String {
        var parts: [String] = []
        if entry.interval != 0 {
            parts.append("Ivl " + duration(seconds: Double(abs(entry.interval))))
        }
        if let difficulty = entry.difficulty {
            parts.append("D " + percent((difficulty - 1) / 9))
        } else if entry.easePermille > 0 {
            parts.append("Ease " + percent(Double(entry.easePermille) / 1000, clamped: false))
        }
        if entry.takenSeconds > 0 {
            parts.append(seconds(entry.takenSeconds))
        }
        return parts.joined(separator: " · ")
    }

    // MARK: Primitives

    static func date(_ unixSeconds: Int64) -> String {
        Date(timeIntervalSince1970: TimeInterval(unixSeconds))
            .formatted(date: .abbreviated, time: .omitted)
    }

    static func dateTime(_ unixSeconds: Int64) -> String {
        Date(timeIntervalSince1970: TimeInterval(unixSeconds))
            .formatted(date: .abbreviated, time: .shortened)
    }

    /// Difficulty and retrievability are 0…1; SM-2 ease is not (250%).
    static func percent(_ fraction: Double, clamped: Bool = true) -> String {
        let value = clamped ? min(max(fraction, 0), 1) : max(fraction, 0)
        return "\(Int((value * 100).rounded()))%"
    }

    static func seconds(_ value: Double) -> String {
        if value < 60 {
            return String(format: "%.1fs", value)
        }
        return duration(seconds: value)
    }

    /// Anki-style compact duration: 45s, 12m, 3h, 4d, 2.5mo, 1.2y.
    static func duration(seconds value: Double) -> String {
        if value < 60 { return "\(Int(value.rounded()))s" }
        if value < 3600 { return "\(Int((value / 60).rounded()))m" }
        if value < 86_400 { return "\(Int((value / 3600).rounded()))h" }
        return duration(days: value / 86_400)
    }

    static func duration(days: Double) -> String {
        if days < 30 { return "\(Int(days.rounded()))d" }
        if days < 365 { return String(format: "%.1fmo", days / 30) }
        return String(format: "%.1fy", days / 365)
    }
}
