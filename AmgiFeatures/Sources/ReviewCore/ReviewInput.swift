//
//  ReviewInput.swift
//  ReviewCore
//

public import AnkiKit
import Foundation

// MARK: - Actions

/// What a reviewer input can do (#35, #94). Gestures and controller buttons
/// bind to these rather than each carrying behaviour of its own, so every input
/// method answers to the same guards in `ReviewSession.perform(_:)`.
public enum ReviewInputAction: String, CaseIterable, Codable, Sendable, Identifiable {
    case none
    case showAnswer
    case again
    case hard
    case good
    case easy
    case undo
    case replayAudio

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: "Nothing"
        case .showAnswer: "Show Answer"
        case .again: "Again"
        case .hard: "Hard"
        case .good: "Good"
        case .easy: "Easy"
        case .undo: "Undo"
        case .replayAudio: "Replay Audio"
        }
    }

    /// An action stored by a newer build decodes as `.none` rather than
    /// failing the whole binding set.
    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = ReviewInputAction(rawValue: raw) ?? .none
    }
}

/// Which side of the card an input arrives on. Each binding names an action
/// for both, the way AnkiMobile maps the question and the answer separately.
public enum ReviewInputSide: Sendable {
    case question
    case answer
}

// MARK: - Inputs

public enum ReviewSwipeDirection: String, CaseIterable, Codable, Sendable, Identifiable {
    case left
    case right
    case up
    case down

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .left: "Swipe Left"
        case .right: "Swipe Right"
        case .up: "Swipe Up"
        case .down: "Swipe Down"
        }
    }

    public var systemImage: String {
        switch self {
        case .left: "arrow.left"
        case .right: "arrow.right"
        case .up: "arrow.up"
        case .down: "arrow.down"
        }
    }
}

/// The game-controller inputs the reviewer listens to — the extended gamepad
/// profile's face buttons, shoulders, triggers and directional pad.
public enum ReviewGamepadButton: String, CaseIterable, Codable, Sendable, Identifiable {
    case buttonA
    case buttonB
    case buttonX
    case buttonY
    case leftShoulder
    case rightShoulder
    case leftTrigger
    case rightTrigger
    case dpadUp
    case dpadDown
    case dpadLeft
    case dpadRight

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .buttonA: "A"
        case .buttonB: "B"
        case .buttonX: "X"
        case .buttonY: "Y"
        case .leftShoulder: "Left Shoulder"
        case .rightShoulder: "Right Shoulder"
        case .leftTrigger: "Left Trigger"
        case .rightTrigger: "Right Trigger"
        case .dpadUp: "D-pad Up"
        case .dpadDown: "D-pad Down"
        case .dpadLeft: "D-pad Left"
        case .dpadRight: "D-pad Right"
        }
    }

    public var systemImage: String {
        switch self {
        case .buttonA: "a.circle"
        case .buttonB: "b.circle"
        case .buttonX: "x.circle"
        case .buttonY: "y.circle"
        case .leftShoulder: "l1.rectangle.roundedbottom"
        case .rightShoulder: "r1.rectangle.roundedbottom"
        case .leftTrigger: "l2.rectangle.roundedtop"
        case .rightTrigger: "r2.rectangle.roundedtop"
        case .dpadUp: "dpad.up.filled"
        case .dpadDown: "dpad.down.filled"
        case .dpadLeft: "dpad.left.filled"
        case .dpadRight: "dpad.right.filled"
        }
    }
}

// MARK: - Bindings

/// One input's action on each side of the card.
public struct ReviewInputBinding: Codable, Equatable, Hashable, Sendable {
    public var question: ReviewInputAction
    public var answer: ReviewInputAction

    public init(question: ReviewInputAction = .none, answer: ReviewInputAction = .none) {
        self.question = question
        self.answer = answer
    }

    public static let unbound = ReviewInputBinding()

    public func action(on side: ReviewInputSide) -> ReviewInputAction {
        switch side {
        case .question: question
        case .answer: answer
        }
    }
}

/// Every reviewer input binding, persisted as one JSON string in user defaults.
///
/// Inputs missing from the stored value take their default, so a build that
/// adds an input keeps a user's existing choices for the rest.
public struct ReviewInputBindings: Equatable, Sendable {
    /// Swipe input on the card is paused: it fought with scrolling more than
    /// it saved taps. Off, swipes reach no action and their settings are
    /// hidden; the stored swipe bindings are kept for when it comes back.
    /// The game-controller bindings are unaffected.
    public static let swipesEnabled = false

    public var swipes: [ReviewSwipeDirection: ReviewInputBinding]
    public var gamepad: [ReviewGamepadButton: ReviewInputBinding]

    public init(
        swipes: [ReviewSwipeDirection: ReviewInputBinding] = [:],
        gamepad: [ReviewGamepadButton: ReviewInputBinding] = [:]
    ) {
        self.swipes = swipes
        self.gamepad = gamepad
    }

    /// Swipes stay unbound, as the reviewer has always behaved: a card's own
    /// scrolling and selection come first until the user opts in. The
    /// controller gets a layout close to AnkiMobile's: A shows the answer and
    /// then grades Good; B, X and Y are Again, Hard and Easy; the D-pad's left,
    /// down, right and up are Again, Hard, Good and Easy; the shoulders undo
    /// and replay. Only A acts on the question, so a stray press while the
    /// answer is hidden cannot both reveal and grade.
    public static let defaults = ReviewInputBindings(
        swipes: [:],
        gamepad: [
            .buttonA: ReviewInputBinding(question: .showAnswer, answer: .good),
            .buttonB: ReviewInputBinding(answer: .again),
            .buttonX: ReviewInputBinding(answer: .hard),
            .buttonY: ReviewInputBinding(answer: .easy),
            .dpadLeft: ReviewInputBinding(answer: .again),
            .dpadDown: ReviewInputBinding(answer: .hard),
            .dpadRight: ReviewInputBinding(answer: .good),
            .dpadUp: ReviewInputBinding(answer: .easy),
            .leftShoulder: ReviewInputBinding(question: .undo, answer: .undo),
            .rightShoulder: ReviewInputBinding(question: .replayAudio, answer: .replayAudio),
        ]
    )

    public func binding(for swipe: ReviewSwipeDirection) -> ReviewInputBinding {
        swipes[swipe] ?? .unbound
    }

    public func binding(for button: ReviewGamepadButton) -> ReviewInputBinding {
        gamepad[button] ?? .unbound
    }

    public func action(for swipe: ReviewSwipeDirection, on side: ReviewInputSide) -> ReviewInputAction {
        binding(for: swipe).action(on: side)
    }

    public func action(for button: ReviewGamepadButton, on side: ReviewInputSide) -> ReviewInputAction {
        binding(for: button).action(on: side)
    }

    /// Equal when every input does the same thing: a missing entry and an
    /// explicit `.unbound` one mean the same.
    public static func == (lhs: Self, rhs: Self) -> Bool {
        ReviewSwipeDirection.allCases.allSatisfy { lhs.binding(for: $0) == rhs.binding(for: $0) }
            && ReviewGamepadButton.allCases.allSatisfy { lhs.binding(for: $0) == rhs.binding(for: $0) }
    }

    /// Whether any swipe does something — the card only reports swipes when
    /// one would, so unbound users keep every touch for the card itself.
    public var hasSwipeBindings: Bool {
        swipes.values.contains { $0 != .unbound }
    }
}

extension ReviewInputBindings: Codable {
    private enum CodingKeys: String, CodingKey {
        case swipes
        case gamepad
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let storedSwipes = try container.decodeIfPresent([String: ReviewInputBinding].self, forKey: .swipes) ?? [:]
        let storedGamepad = try container.decodeIfPresent([String: ReviewInputBinding].self, forKey: .gamepad) ?? [:]
        var swipes = Self.defaults.swipes
        for (key, binding) in storedSwipes {
            if let direction = ReviewSwipeDirection(rawValue: key) { swipes[direction] = binding }
        }
        var gamepad = Self.defaults.gamepad
        for (key, binding) in storedGamepad {
            if let button = ReviewGamepadButton(rawValue: key) { gamepad[button] = binding }
        }
        self.init(swipes: swipes, gamepad: gamepad)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        // Every input is written out, unbound ones included, so clearing a
        // default binding survives the defaults being merged back in on read.
        let swipes = Dictionary(uniqueKeysWithValues: ReviewSwipeDirection.allCases.map {
            ($0.rawValue, binding(for: $0))
        })
        let gamepad = Dictionary(uniqueKeysWithValues: ReviewGamepadButton.allCases.map {
            ($0.rawValue, binding(for: $0))
        })
        try container.encode(swipes, forKey: .swipes)
        try container.encode(gamepad, forKey: .gamepad)
    }
}

/// Stored as a JSON string so `@Shared(.appStorage)` can hold it directly.
extension ReviewInputBindings: RawRepresentable {
    public init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(ReviewInputBindings.self, from: data)
        else { return nil }
        self = decoded
    }

    public var rawValue: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - Dispatch

extension ReviewSession {
    /// The side an input arriving now applies to.
    public var inputSide: ReviewInputSide { showAnswer ? .answer : .question }

    /// Runs a bound reviewer action, if the session can take it right now.
    ///
    /// Grades only land on a revealed answer and never mid-transition, so an
    /// input that arrives while the next card is loading cannot rate it.
    /// Returns whether the action ran.
    @discardableResult
    public func perform(_ action: ReviewInputAction) -> Bool {
        guard currentCardId != nil, !isFinished else { return false }
        switch action {
        case .none:
            return false
        case .showAnswer:
            guard !showAnswer, !isAdvancing else { return false }
            revealAnswer()
            return true
        case .again, .hard, .good, .easy:
            guard showAnswer, !isAdvancing, let rating = action.rating else { return false }
            answer(rating: rating)
            return true
        case .undo:
            guard canUndo, !isAdvancing else { return false }
            undo()
            return true
        case .replayAudio:
            bumpReplayRequest()
            return true
        }
    }
}

extension ReviewInputAction {
    /// The grade an answer action gives, if it is one.
    public var rating: Rating? {
        switch self {
        case .again: .again
        case .hard: .hard
        case .good: .good
        case .easy: .easy
        default: nil
        }
    }
}
