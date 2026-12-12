//
//  DeckPickerSheet.swift
//  AppShared
//
//  A searchable deck list used by Browse's Change Deck and the deck screen's
//  Move Deck. Filtered decks are never offered: cards cannot be moved into
//  one, and a deck cannot be nested under one.
//

public import SwiftUI
import Theme
public import AnkiKit
import Dependencies

@MainActor
public struct DeckPickerSheet: View {
    public struct Option: Identifiable, Hashable, Sendable {
        public let id: DeckID
        public let fullName: String
        public let depth: Int
        public var leafName: String {
            String(fullName.split(separator: "::").last ?? Substring(fullName))
        }
    }

    let title: String
    let confirmLabel: String
    /// Decks that may not be chosen (for Move Deck: the deck itself and its
    /// descendants).
    let excluded: Set<DeckID>
    /// Offer a "Top Level" row that resolves to `nil`.
    let allowsTopLevel: Bool
    let onPick: (DeckID?) async -> String?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Dependency(\.collectionStore) private var store

    @State private var options: [Option] = []
    @State private var query = ""
    @State private var isWorking = false
    @State private var errorMessage: String?

    public init(
        title: String,
        confirmLabel: String = "Move",
        excluded: Set<DeckID> = [],
        allowsTopLevel: Bool = false,
        onPick: @escaping (DeckID?) async -> String?
    ) {
        self.title = title
        self.confirmLabel = confirmLabel
        self.excluded = excluded
        self.allowsTopLevel = allowsTopLevel
        self.onPick = onPick
    }

    private var filtered: [Option] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return options }
        return options.filter { $0.fullName.localizedCaseInsensitiveContains(q) }
    }

    public var body: some View {
        NavigationStack {
            List {
                if allowsTopLevel && query.isEmpty {
                    row(label: "Top Level", systemImage: "arrow.up.to.line", depth: 0) {
                        await pick(nil)
                    }
                }
                ForEach(filtered) { option in
                    row(
                        label: query.isEmpty ? option.leafName : option.fullName,
                        systemImage: "rectangle.stack",
                        depth: query.isEmpty ? option.depth : 0
                    ) {
                        await pick(option.id)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search decks")
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .overlay {
                if isWorking { ProgressView() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .alert(
                "Couldn't \(confirmLabel.lowercased())",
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

    private func row(
        label: String,
        systemImage: String,
        depth: Int,
        action: @escaping () async -> Void
    ) -> some View {
        Button {
            Task { await action() }
        } label: {
            Label(label, systemImage: systemImage)
                .foregroundStyle(palette.textPrimary)
                .padding(.leading, CGFloat(depth) * 16)
        }
        .disabled(isWorking)
        .listRowBackground(palette.surfaceElevated)
    }

    private func load() async {
        let tree = (try? await store.tree()) ?? []
        options = Self.flatten(tree, excluded: excluded)
    }

    private func pick(_ id: DeckID?) async {
        isWorking = true
        defer { isWorking = false }
        if let failure = await onPick(id) {
            errorMessage = failure
        } else {
            dismiss()
        }
    }

    /// Depth-first flattening that drops filtered decks and excluded
    /// subtrees.
    nonisolated public static func flatten(_ nodes: [DeckTreeNode], excluded: Set<DeckID>, depth: Int = 0) -> [Option] {
        nodes.flatMap { node -> [Option] in
            guard !node.isFiltered, !excluded.contains(node.id) else { return [] }
            return [Option(id: node.id, fullName: node.fullName, depth: depth)]
                + flatten(node.children, excluded: excluded, depth: depth + 1)
        }
    }

    /// A deck plus every descendant, for excluding a subtree from Move Deck.
    nonisolated public static func subtreeIDs(of id: DeckID, in nodes: [DeckTreeNode]) -> Set<DeckID> {
        for node in nodes {
            if node.id == id { return collect(node) }
            let found = subtreeIDs(of: id, in: node.children)
            if !found.isEmpty { return found }
        }
        return []
    }

    nonisolated private static func collect(_ node: DeckTreeNode) -> Set<DeckID> {
        node.children.reduce(into: [node.id]) { $0.formUnion(collect($1)) }
    }
}
