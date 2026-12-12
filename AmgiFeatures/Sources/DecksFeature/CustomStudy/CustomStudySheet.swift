//
//  CustomStudySheet.swift
//  DecksFeature
//
//  Anki's Custom Study dialog: raise today's limits, or build a "Custom
//  Study Session" filtered deck from forgotten, upcoming, new or tagged
//  cards.
//

import SwiftUI
import Theme
import AnkiKit

struct CustomStudySheet: View {
    let deckName: String
    /// Called after a successful run; a non-nil deck is the session deck
    /// to open.
    let onFinished: (DeckInfo?) -> Void

    @State private var model: CustomStudyModel
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    init(deckId: DeckID, deckName: String, onFinished: @escaping (DeckInfo?) -> Void) {
        self.deckName = deckName
        self.onFinished = onFinished
        _model = State(initialValue: CustomStudyModel(deckId: deckId))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Option", selection: $model.option) {
                        ForEach(CustomStudyModel.Option.allCases) { option in
                            Label(option.title, systemImage: option.systemImage).tag(option)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text(deckName)
                }
                .listRowBackground(palette.surfaceElevated)

                Section {
                    if model.option == .cram {
                        Picker("Cards", selection: $model.cramKind) {
                            ForEach(CustomStudyMode.CramKind.allCases, id: \.self) { kind in
                                Text(kind.label).tag(kind)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }
                    LabeledContent(model.option.fieldLabel) {
                        HStack(spacing: 6) {
                            TextField("0", text: $model.amountText)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .frame(minWidth: 60)
                            Text(model.option.unit)
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                } footer: {
                    footer
                }
                .listRowBackground(palette.surfaceElevated)

                if model.option == .cram {
                    tagsSection
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle("Custom Study")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Study") { Task { await run() } }
                        .disabled(model.mode == nil || model.isRunning)
                }
            }
            .alert(
                "Custom Study",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }),
                presenting: errorMessage
            ) { _ in
                Button("OK") {}
            } message: { message in
                Text(message)
            }
            .task { await model.load() }
        }
    }

    @ViewBuilder
    private var footer: some View {
        if let hint = model.availabilityHint {
            Text(hint)
        } else if model.option == .cram && model.cramKind == .all {
            Text("Cards are shown in random order and their schedules are not changed.")
        } else if model.option.createsSessionDeck {
            Text("Builds a \"\(CustomStudyModel.sessionDeckName)\" deck, replacing any previous one. Empty it to return its cards.")
        }
    }

    private var tagsSection: some View {
        Section {
            if model.tagNames.isEmpty {
                Text("This deck's cards have no tags.")
                    .foregroundStyle(palette.textSecondary)
            } else {
                ForEach(model.tagNames, id: \.self) { tag in
                    Button {
                        model.cycleTag(tag)
                    } label: {
                        HStack {
                            Text(tag)
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            tagStateBadge(model.tagStates[tag] ?? .unused)
                        }
                    }
                    .accessibilityValue(Self.accessibilityValue(model.tagStates[tag] ?? .unused))
                }
            }
        } header: {
            Text("Tags")
        } footer: {
            Text("Tap a tag to require it, again to exclude it, and once more to clear. With no required tags, every card qualifies.")
        }
        .listRowBackground(palette.surfaceElevated)
    }

    @ViewBuilder
    private func tagStateBadge(_ state: CustomStudyModel.TagState) -> some View {
        switch state {
        case .unused:
            Image(systemName: "circle").foregroundStyle(palette.textTertiary)
        case .include:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.positive)
        case .exclude:
            Image(systemName: "minus.circle.fill").foregroundStyle(palette.danger)
        }
    }

    private static func accessibilityValue(_ state: CustomStudyModel.TagState) -> String {
        switch state {
        case .unused: "Not used"
        case .include: "Required"
        case .exclude: "Excluded"
        }
    }

    private func run() async {
        switch await model.run() {
        case .limitsRaised:
            dismiss()
            onFinished(nil)
        case .sessionDeck(let deck):
            dismiss()
            onFinished(deck)
        case .failure(let message):
            errorMessage = message
        }
    }
}

private extension CustomStudyModel.Option {
    var createsSessionDeck: Bool {
        switch self {
        case .newLimit, .reviewLimit: false
        default: true
        }
    }
}
