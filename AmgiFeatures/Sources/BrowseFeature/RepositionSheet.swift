//
//  RepositionSheet.swift
//  BrowseFeature
//
//  Anki's "Reposition New Cards" dialog. Only new cards move; the engine
//  ignores the rest of the selection.
//

import SwiftUI
import Theme
import AnkiKit
import AnkiClients
import Dependencies

struct RepositionSheet: View {
    let cardCountHint: Int
    let onConfirm: (RepositionOptions) async -> String?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Dependency(\.cardClient) private var cardClient

    @State private var startText = "0"
    @State private var stepText = "1"
    @State private var randomize = false
    @State private var shiftExisting = false
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Start Position") {
                        TextField("0", text: $startText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Step") {
                        TextField("1", text: $stepText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                } footer: {
                    Text("Notes selected: \(cardCountHint). Only new cards are repositioned.")
                }
                .listRowBackground(palette.surfaceElevated)

                Section {
                    Toggle("Randomize Order", isOn: $randomize)
                    Toggle("Shift Position of Existing Cards", isOn: $shiftExisting)
                }
                .listRowBackground(palette.surfaceElevated)
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle("Reposition New Cards")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Reposition") { Task { await confirm() } }
                        .disabled(options == nil || isWorking)
                }
            }
            .alert(
                "Couldn't reposition",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }),
                presenting: errorMessage
            ) { _ in
                Button("OK") {}
            } message: { message in
                Text(message)
            }
            .task {
                if let defaults = try? await cardClient.repositionDefaults() {
                    randomize = defaults.randomize
                    shiftExisting = defaults.shiftExisting
                }
            }
        }
    }

    private var options: RepositionOptions? {
        guard let start = Int(startText.trimmingCharacters(in: .whitespaces)), start >= 0,
              let step = Int(stepText.trimmingCharacters(in: .whitespaces)), step >= 1
        else { return nil }
        return RepositionOptions(start: start, step: step, randomize: randomize, shiftExisting: shiftExisting)
    }

    private func confirm() async {
        guard let options else { return }
        isWorking = true
        defer { isWorking = false }
        if let failure = await onConfirm(options) {
            errorMessage = failure
        } else {
            dismiss()
        }
    }
}
