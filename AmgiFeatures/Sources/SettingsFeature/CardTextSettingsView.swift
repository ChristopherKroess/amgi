//
//  CardTextSettingsView.swift
//  SettingsFeature
//
//  Size and weight of a card's heading (its first line) and body text, for
//  cards shown with the built-in renderer. A live preview sits on top.
//

import SwiftUI
import AmgiCardWeb
import ReviewCore
import Theme

struct CardTextSettingsView: View {
    @StoredCardTextStyle(fallback: .phoneDefault) private var style
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.palette) private var palette

    var body: some View {
        SettingsPage {
            preview

            SettingsSectionHeader(title: "Heading")
            SettingsGroup {
                SettingsToggleRow(
                    title: "Set first line as heading",
                    systemImage: "textformat.size.larger",
                    tone: .accent,
                    isOn: $style.emphasizeFirstLine
                )
                if style.emphasizeFirstLine {
                    SettingsSeparator()
                    SizeSliderRow(
                        title: "Size",
                        value: $style.headingSize,
                        range: CardTextStyle.headingSizeRange
                    )
                    SettingsSeparator()
                    weightRow(title: "Weight", selection: $style.headingWeight)
                }
            }

            SettingsSectionHeader(title: "Body Text")
            SettingsGroup {
                SizeSliderRow(
                    title: "Size",
                    value: $style.bodySize,
                    range: CardTextStyle.bodySizeRange
                )
                SettingsSeparator()
                weightRow(title: "Weight", selection: $style.bodyWeight)
            }

            SettingsSectionHeader(title: "Font")
            SettingsGroup {
                SettingsPickerRow(
                    title: "Typeface",
                    systemImage: "character.textbox",
                    tone: .link,
                    selection: $style.design
                ) {
                    ForEach(CardTextStyle.Design.allCases) { Text($0.title).tag($0) }
                }
                SettingsSeparator()
                SettingsButtonRow(
                    title: "Reset to Defaults",
                    systemImage: "arrow.counterclockwise",
                    tone: .neutral
                ) {
                    withAnimation(AmgiMotion.standard) { style = .phoneDefault }
                }
            }
            SettingsFootnote(
                "Applies to cards shown with the built-in renderer. Cards shown with their own HTML template "
                    + "keep their template's styling. Sizes still follow the system text size."
            )
        }
        .navigationTitle("Card Text")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The answer side as the reviewer now shows it: question and answer
    /// in a card each.
    private var preview: some View {
        VStack(spacing: AmgiSpacing.sm) {
            previewCard {
                if style.emphasizeFirstLine {
                    Text("Module 1 · Intro")
                        .font(style.headingFont(scale: textScale))
                }
                Text("Task type: predict a number")
                    .font(style.bodyFont(scale: textScale))
            }
            previewCard {
                Text("Regression (supervised)")
                    .font(style.bodyFont(scale: textScale))
            }
        }
        .padding(.horizontal)
        .animation(AmgiMotion.standard, value: style)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview")
    }

    private func previewCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: AmgiSpacing.sm) { content() }
            .multilineTextAlignment(.center)
            .foregroundStyle(palette.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .padding(.horizontal, 16)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: AmgiRadius.card, style: .continuous))
    }

    private func weightRow(title: String, selection: Binding<CardTextStyle.Weight>) -> some View {
        SettingsPickerRow(title: title, systemImage: "bold", tone: .review, selection: selection) {
            ForEach(CardTextStyle.Weight.allCases) { Text($0.title).tag($0) }
        }
    }
}

/// A size row: label and value on top, slider below.
private struct SizeSliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: AmgiSpacing.md) {
            SettingsIconTile(systemImage: "textformat.size", tone: .info)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title)
                        .amgiFont(.body)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text("\(Int(value.rounded())) pt")
                        .amgiFont(.body)
                        .monospacedDigit()
                        .foregroundStyle(palette.textSecondary)
                }
                Slider(value: $value, in: range, step: 1)
                    .tint(palette.accent)
                    .accessibilityLabel(title)
                    .accessibilityValue("\(Int(value.rounded())) points")
            }
        }
        .padding(.horizontal, AmgiSpacing.lg)
        .padding(.vertical, AmgiSpacing.md)
    }
}

#if DEBUG
#Preview {
    NavigationStack { CardTextSettingsView() }
}
#endif
