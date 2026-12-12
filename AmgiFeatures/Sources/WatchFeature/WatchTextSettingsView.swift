//
//  WatchTextSettingsView.swift
//  WatchFeature
//
//  Heading and body size and weight for cards on the watch. Stored on the
//  watch itself: it keeps its own defaults, apart from the iPhone's.
//

import AmgiCardWeb
import ReviewCore
import SwiftUI

struct WatchTextSettingsView: View {
    @StoredCardTextStyle(fallback: .watchDefault) private var style

    var body: some View {
        List {
            Section {
                Text("Module 1")
                    .font(style.emphasizeFirstLine ? style.headingFont() : style.bodyFont())
                Text("Regression (supervised)")
                    .font(style.bodyFont())
            }
            .listRowBackground(Color.clear)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)

            Section("Heading") {
                Toggle("First line as heading", isOn: $style.emphasizeFirstLine)
                if style.emphasizeFirstLine {
                    Stepper(value: $style.headingSize, in: 12...32, step: 1) {
                        Text("Size \(Int(style.headingSize))")
                    }
                    Picker("Weight", selection: $style.headingWeight) {
                        ForEach(CardTextStyle.Weight.allCases) { Text($0.title).tag($0) }
                    }
                }
            }

            Section("Body") {
                Stepper(value: $style.bodySize, in: 11...28, step: 1) {
                    Text("Size \(Int(style.bodySize))")
                }
                Picker("Weight", selection: $style.bodyWeight) {
                    ForEach(CardTextStyle.Weight.allCases) { Text($0.title).tag($0) }
                }
            }

            Section {
                Picker("Font", selection: $style.design) {
                    ForEach(CardTextStyle.Design.allCases) { Text($0.title).tag($0) }
                }
                Button("Reset") { style = .watchDefault }
            }
        }
        .navigationTitle("Card Text")
    }
}
