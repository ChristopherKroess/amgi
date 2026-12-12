//
//  ReviewInputSettingsView.swift
//  SettingsFeature
//

import SwiftUI
import AppCore
import Theme
import Sharing
import ReviewCore
import Combine
#if canImport(GameController)
import GameController
#endif

/// Swipe and game-controller bindings for the reviewer (#35, #94). Each input
/// names an action for the question and one for the answer.
struct ReviewInputSettingsView: View {
    @Shared(.appStorage(ReviewPreferences.Keys.inputBindings))
    private var bindings = ReviewInputBindings.defaults

    @State private var controllerName: String?
    @State private var confirmReset = false

    var body: some View {
        SettingsPage {
            if ReviewInputBindings.swipesEnabled {
            SettingsSectionHeader(title: "Swipes")
            SettingsGroup {
                ForEach(Array(ReviewSwipeDirection.allCases.enumerated()), id: \.element) { index, direction in
                    if index > 0 { SettingsSeparator() }
                    ReviewInputBindingRow(
                        title: direction.title,
                        systemImage: direction.systemImage,
                        binding: swipeBinding(direction)
                    )
                }
            }
            SettingsFootnote(
                "Swipes on the card never take over links, buttons, selected text or content that scrolls. "
                    + "A vertical swipe on a long card only counts at its top or bottom edge. "
                    + "Cards shown with the built-in renderer take left and right swipes."
            )
            }

            SettingsSectionHeader(title: "Game Controller")
            SettingsGroup {
                SettingsValueRow(
                    title: "Connected",
                    value: controllerName ?? "None",
                    systemImage: "gamecontroller",
                    tone: .neutral,
                    isMuted: controllerName == nil
                )
                ForEach(ReviewGamepadButton.allCases) { button in
                    SettingsSeparator()
                    ReviewInputBindingRow(
                        title: button.title,
                        systemImage: button.systemImage,
                        binding: gamepadBinding(button)
                    )
                }
            }
            SettingsFootnote(
                "Grades only count once the answer is showing, and a second press within a quarter "
                    + "of a second is ignored, so a quick double press can't grade the next card."
            )

            SettingsSectionHeader(title: "Defaults")
            SettingsGroup {
                SettingsButtonRow(
                    title: "Restore Default Controls",
                    systemImage: "arrow.counterclockwise",
                    tone: .danger,
                    isDestructive: true
                ) {
                    confirmReset = true
                }
                .disabled(bindings == .defaults)
            }
        }
        .navigationTitle("Gestures & Controllers")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Restore the default controls?",
            isPresented: $confirmReset,
            titleVisibility: .visible
        ) {
            Button("Restore Defaults", role: .destructive) {
                $bindings.withLock { $0 = .defaults }
            }
        } message: {
            Text(ReviewInputBindings.swipesEnabled ? "Swipes go back to doing nothing and the controller to its standard layout." : "The controller goes back to its standard layout.")
        }
        #if canImport(GameController)
        .onAppear { controllerName = Self.currentControllerName() }
        .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidConnect)) { _ in
            controllerName = Self.currentControllerName()
        }
        .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidDisconnect)) { _ in
            controllerName = Self.currentControllerName()
        }
        #endif
    }

    private func swipeBinding(_ direction: ReviewSwipeDirection) -> Binding<ReviewInputBinding> {
        Binding(
            get: { bindings.binding(for: direction) },
            set: { value in $bindings.withLock { $0.swipes[direction] = value } }
        )
    }

    private func gamepadBinding(_ button: ReviewGamepadButton) -> Binding<ReviewInputBinding> {
        Binding(
            get: { bindings.binding(for: button) },
            set: { value in $bindings.withLock { $0.gamepad[button] = value } }
        )
    }

    #if canImport(GameController)
    private static func currentControllerName() -> String? {
        GCController.controllers()
            .first { $0.extendedGamepad != nil }
            .map { $0.vendorName ?? "Game Controller" }
    }
    #endif
}

/// One input: its name, then what it does on each side, as two compact menus.
private struct ReviewInputBindingRow: View {
    @Environment(\.palette) private var palette

    let title: String
    let systemImage: String
    @Binding var binding: ReviewInputBinding

    var body: some View {
        HStack(alignment: .center, spacing: AmgiSpacing.md) {
            SettingsIconTile(systemImage: systemImage, tone: binding == .unbound ? .neutral : .accent)
            Text(title)
                .amgiFont(.body)
                .foregroundStyle(palette.textPrimary)
                .lineLimit(2)
            Spacer(minLength: AmgiSpacing.sm)
            VStack(alignment: .trailing, spacing: AmgiSpacing.xxs) {
                sideMenu("Question", selection: $binding.question, allowsGrades: false)
                sideMenu("Answer", selection: $binding.answer, allowsGrades: true)
            }
        }
        .padding(.horizontal, AmgiSpacing.lg)
        .padding(.vertical, AmgiSpacing.sm)
        .frame(minHeight: 44)
        .accessibilityElement(children: .contain)
    }

    private func sideMenu(
        _ side: String,
        selection: Binding<ReviewInputAction>,
        allowsGrades: Bool
    ) -> some View {
        Menu {
            Picker("\(title) on the \(side.lowercased())", selection: selection) {
                ForEach(actions(allowsGrades: allowsGrades)) { action in
                    Text(action.title).tag(action)
                }
            }
        } label: {
            HStack(spacing: AmgiSpacing.xs) {
                Text(side)
                    .amgiFont(.micro)
                    .foregroundStyle(palette.textTertiary)
                Text(selection.wrappedValue.title)
                    .amgiFont(.caption)
                    .foregroundStyle(selection.wrappedValue == .none ? palette.textSecondary : palette.accent)
                Image(systemName: "chevron.up.chevron.down")
                    .amgiFont(.micro)
                    .foregroundStyle(palette.textTertiary)
            }
        }
        .accessibilityLabel("\(title), on the \(side.lowercased())")
        .accessibilityValue(selection.wrappedValue.title)
    }

    /// Grades mean nothing before the answer shows, and revealing it means
    /// nothing after, so each side offers only what it can run.
    private func actions(allowsGrades: Bool) -> [ReviewInputAction] {
        ReviewInputAction.allCases.filter { action in
            if action.rating != nil { return allowsGrades }
            if action == .showAnswer { return !allowsGrades }
            return true
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        ReviewInputSettingsView()
    }
}
#endif
