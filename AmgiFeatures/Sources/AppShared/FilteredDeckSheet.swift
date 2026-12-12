//
//  FilteredDeckSheet.swift
//  AppShared
//
//  Anki's filtered-deck dialog: name, search, limit, order, optional second
//  filter and rescheduling. Creates a new filtered deck (optionally seeded
//  with a search, as Browse does) or edits an existing one.
//

public import SwiftUI
import Theme
import AnkiClients
public import AnkiKit
import Dependencies

@MainActor
public struct FilteredDeckSheet: View {
    /// `nil` creates a new deck.
    let deckId: DeckID?
    /// Replaces the default search of a new deck.
    let initialSearch: String?
    /// Called with the saved deck's id after it was built.
    let onSaved: (DeckID) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Dependency(\.deckClient) private var deckClient
    @Dependency(\.collectionStore) private var store

    @State private var draft: FilteredDeckDraft?
    @State private var useSecondFilter = false
    @State private var limitText = ""
    @State private var secondLimitText = ""
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var loadError: String?

    public init(deckId: DeckID? = nil, initialSearch: String? = nil, onSaved: @escaping (DeckID) -> Void = { _ in }) {
        self.deckId = deckId
        self.initialSearch = initialSearch
        self.onSaved = onSaved
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let binding = Binding($draft) {
                    form(binding)
                } else if let loadError {
                    ContentUnavailableView(
                        "Couldn't Load Deck",
                        systemImage: "exclamationmark.triangle",
                        description: Text(loadError)
                    )
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle(deckId == nil ? "New Filtered Deck" : "Filtered Deck Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(deckId == nil ? "Build" : "Rebuild") { Task { await save() } }
                        .disabled(!canSave || isSaving)
                }
            }
            .alert(
                "Couldn't build deck",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }),
                presenting: errorMessage
            ) { _ in
                Button("OK") {}
            } message: { message in
                Text(message)
            }
            .task { await load() }
        }
    }

    private var canSave: Bool {
        guard let draft else { return false }
        return !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
            && Self.parseLimit(limitText) != nil
            && (!useSecondFilter || Self.parseLimit(secondLimitText) != nil)
    }

    @ViewBuilder
    private func form(_ draft: Binding<FilteredDeckDraft>) -> some View {
        Form {
            Section("Name") {
                TextField("Name", text: draft.name)
                    .autocorrectionDisabled()
            }
            .listRowBackground(palette.surfaceElevated)

            Section {
                TextField("Search", text: draft.primary.search, axis: .vertical)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .amgiFont(.body, .monospaced)
                limitField(text: $limitText)
                orderPicker(draft.primary.order)
            } header: {
                Text("Filter")
            } footer: {
                Text("Uses Anki search syntax, e.g. deck:French is:due, or tag:verbs -is:suspended.")
            }
            .listRowBackground(palette.surfaceElevated)

            Section {
                Toggle("Second Filter", isOn: $useSecondFilter.animation())
                if useSecondFilter {
                    TextField("Search", text: secondaryBinding(draft).search, axis: .vertical)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .amgiFont(.body, .monospaced)
                    limitField(text: $secondLimitText)
                    orderPicker(secondaryBinding(draft).order)
                }
            }
            .listRowBackground(palette.surfaceElevated)

            Section {
                Toggle("Reschedule Cards Based on My Answers", isOn: draft.reschedule)
            } footer: {
                Text("When off, reviews in this deck are a preview: they don't change the cards' schedules.")
            }
            .listRowBackground(palette.surfaceElevated)
        }
    }

    private func limitField(text: Binding<String>) -> some View {
        LabeledContent("Limit") {
            TextField("100", text: text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        }
    }

    private func orderPicker(_ order: Binding<FilteredDeckDraft.Order>) -> some View {
        Picker("Order", selection: order) {
            ForEach(FilteredDeckDraft.Order.allCases) { order in
                Text(order.label).tag(order)
            }
        }
    }

    private func secondaryBinding(_ draft: Binding<FilteredDeckDraft>) -> Binding<FilteredDeckDraft.Term> {
        Binding(
            get: { draft.wrappedValue.secondary ?? Self.defaultSecondary },
            set: { draft.wrappedValue.secondary = $0 }
        )
    }

    static let defaultSecondary = FilteredDeckDraft.Term(search: "", limit: 20, order: .due)

    static func parseLimit(_ text: String) -> Int? {
        guard let value = Int(text.trimmingCharacters(in: .whitespaces)), value > 0, value <= 99_999 else {
            return nil
        }
        return value
    }

    private func load() async {
        guard draft == nil else { return }
        do {
            var loaded = try await deckClient.filteredDeckDraft(deckId)
            if let initialSearch, !initialSearch.trimmingCharacters(in: .whitespaces).isEmpty {
                loaded.primary.search = initialSearch
            }
            limitText = "\(loaded.primary.limit)"
            if let secondary = loaded.secondary {
                useSecondFilter = true
                secondLimitText = "\(secondary.limit)"
            } else {
                secondLimitText = "\(Self.defaultSecondary.limit)"
            }
            draft = loaded
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func save() async {
        guard var draft, let limit = Self.parseLimit(limitText) else { return }
        draft.name = draft.name.trimmingCharacters(in: .whitespaces)
        draft.primary.limit = limit
        if useSecondFilter, let second = Self.parseLimit(secondLimitText) {
            var term = draft.secondary ?? Self.defaultSecondary
            term.limit = second
            draft.secondary = term
        } else {
            draft.secondary = nil
        }
        isSaving = true
        defer { isSaving = false }
        do {
            let id = try await deckClient.saveFilteredDeck(draft)
            store.apply(CollectionChanges(card: true, deck: true, studyQueues: true))
            dismiss()
            onSaved(id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
