//
//  ReviewInputRouter.swift
//  ReviewFeature
//

import ReviewCore

/// Turns a swipe or controller press into the bound reviewer action (#35, #94).
///
/// One router serves every input method, so they share one gate: inputs are
/// dropped while a sheet covers the reviewer, and a second action within
/// `minimumGap` of the last is ignored — a bounced button or a quick double
/// press reveals and grades, but cannot also grade the card that follows.
@MainActor
final class ReviewInputRouter {
    weak var session: ReviewSession?
    var bindings: ReviewInputBindings = .defaults
    var isEnabled = true

    static let minimumGap: Duration = .milliseconds(250)
    private var lastActionAt: ContinuousClock.Instant?

    func handle(_ swipe: ReviewSwipeDirection) {
        guard let session else { return }
        run(bindings.action(for: swipe, on: session.inputSide))
    }

    func handle(_ button: ReviewGamepadButton) {
        guard let session else { return }
        run(bindings.action(for: button, on: session.inputSide))
    }

    private func run(_ action: ReviewInputAction) {
        guard isEnabled, action != .none, let session else { return }
        let now = ContinuousClock.now
        if let lastActionAt, lastActionAt.duration(to: now) < Self.minimumGap { return }
        if session.perform(action) { lastActionAt = now }
    }
}
