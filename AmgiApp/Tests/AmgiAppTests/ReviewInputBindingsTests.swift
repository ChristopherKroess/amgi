//
//  ReviewInputBindingsTests.swift
//  AmgiAppTests
//

import AnkiKit
import Foundation
import Testing
@testable import ReviewCore

/// #35, #94: the stored binding set, its defaults and its tolerance of values
/// written by other builds.
struct ReviewInputBindingsTests {
    @Test func swipesStartUnboundSoTheCardKeepsEveryTouch() {
        let defaults = ReviewInputBindings.defaults
        #expect(!defaults.hasSwipeBindings)
        for direction in ReviewSwipeDirection.allCases {
            #expect(defaults.binding(for: direction) == .unbound)
        }
    }

    @Test func controllerDefaultsRevealOnlyFromA() {
        let defaults = ReviewInputBindings.defaults
        #expect(defaults.action(for: .buttonA, on: .question) == .showAnswer)
        #expect(defaults.action(for: .buttonA, on: .answer) == .good)
        #expect(defaults.action(for: .buttonB, on: .answer) == .again)
        #expect(defaults.action(for: .dpadLeft, on: .answer) == .again)
        #expect(defaults.action(for: .dpadUp, on: .answer) == .easy)
        #expect(defaults.action(for: .leftShoulder, on: .question) == .undo)
        let revealers = ReviewGamepadButton.allCases.filter {
            defaults.action(for: $0, on: .question) == .showAnswer
        }
        #expect(revealers == [.buttonA])
    }

    @Test func aRoundTripKeepsEveryChoiceIncludingClearedDefaults() throws {
        var bindings = ReviewInputBindings.defaults
        bindings.swipes[.left] = ReviewInputBinding(question: .showAnswer, answer: .again)
        bindings.gamepad[.buttonA] = .unbound
        let restored = try #require(ReviewInputBindings(rawValue: bindings.rawValue))
        #expect(restored == bindings)
        #expect(restored.binding(for: .buttonA) == .unbound, "a cleared default stays cleared")
        #expect(restored.hasSwipeBindings)
    }

    @Test func inputsMissingFromTheStoredValueTakeTheirDefault() throws {
        let stored = #"{"swipes":{"right":{"question":"none","answer":"good"}}}"#
        let restored = try #require(ReviewInputBindings(rawValue: stored))
        #expect(restored.action(for: .right, on: .answer) == .good)
        #expect(restored.binding(for: .buttonA) == ReviewInputBindings.defaults.binding(for: .buttonA))
    }

    @Test func unknownActionsAndInputsAreDroppedNotFatal() throws {
        let stored = #"{"swipes":{"diagonal":{"question":"none","answer":"good"},"up":{"question":"teleport","answer":"easy"}},"gamepad":{}}"#
        let restored = try #require(ReviewInputBindings(rawValue: stored))
        #expect(restored.binding(for: .up) == ReviewInputBinding(question: .none, answer: .easy))
    }

    @Test func garbageIsRejectedSoTheCallerFallsBackToDefaults() {
        #expect(ReviewInputBindings(rawValue: "not json") == nil)
    }
}

/// Cloze and Image Occlusion cards share one template; their ordinal is the
/// cloze number, which used to index past the template list.
struct TemplateIndexTests {
    @Test func standardNotetypeUsesTheCardOrdinal() {
        let notetype = Notetype(templates: [.init(name: "Forward"), .init(name: "Reverse")])
        #expect(templateIndex(forCardOrd: 1, in: notetype) == 1)
    }

    @Test func clozeNotetypeAlwaysUsesItsOneTemplate() {
        let notetype = Notetype(config: .init(kind: .cloze), templates: [.init(name: "Cloze")])
        #expect(templateIndex(forCardOrd: 0, in: notetype) == 0)
        #expect(templateIndex(forCardOrd: 4, in: notetype) == 0)
    }

    @Test func unknownNotetypeFallsBackToTheOrdinal() {
        #expect(templateIndex(forCardOrd: 2, in: nil) == 2)
    }
}
