//
//  CardTextStyle.swift
//  AmgiCardWeb
//
//  How the native renderer sets a card's text: the heading (the card's first
//  line) and the body, each with its own size and weight. Plain values and
//  UserDefaults keys only, so the iPhone settings screen, the iPhone reviewer
//  and the watch can all read it without a UI framework here.
//

public import Foundation

public struct CardTextStyle: Sendable, Equatable {
    public enum Weight: String, CaseIterable, Sendable, Identifiable {
        case regular, medium, semibold, bold, heavy
        public var id: String { rawValue }
        public var title: String { rawValue.capitalized }
    }

    public enum Design: String, CaseIterable, Sendable, Identifiable {
        case serif, system, rounded
        public var id: String { rawValue }
        public var title: String {
            switch self {
            case .serif: "Serif"
            case .system: "Sans Serif"
            case .rounded: "Rounded"
            }
        }
    }

    public var headingSize: Double
    public var headingWeight: Weight
    public var bodySize: Double
    public var bodyWeight: Weight
    public var design: Design
    /// Set the card's first line apart as a heading. Off, every line is body.
    public var emphasizeFirstLine: Bool

    public init(
        headingSize: Double,
        headingWeight: Weight,
        bodySize: Double,
        bodyWeight: Weight,
        design: Design,
        emphasizeFirstLine: Bool = true
    ) {
        self.headingSize = headingSize
        self.headingWeight = headingWeight
        self.bodySize = bodySize
        self.bodyWeight = bodyWeight
        self.design = design
        self.emphasizeFirstLine = emphasizeFirstLine
    }

    /// iPhone: a heading that leaves room for the card, not a poster.
    public static let phoneDefault = CardTextStyle(
        headingSize: 30, headingWeight: .semibold,
        bodySize: 20, bodyWeight: .regular,
        design: .serif
    )

    /// Watch: body-sized but bold heading, so it reads as one at a glance.
    public static let watchDefault = CardTextStyle(
        headingSize: 19, headingWeight: .bold,
        bodySize: 16, bodyWeight: .regular,
        design: .system
    )

    public static let headingSizeRange: ClosedRange<Double> = 14...56
    public static let bodySizeRange: ClosedRange<Double> = 11...36

    public enum Keys {
        public static let headingSize = "card_text_heading_size"
        public static let headingWeight = "card_text_heading_weight"
        public static let bodySize = "card_text_body_size"
        public static let bodyWeight = "card_text_body_weight"
        public static let design = "card_text_design"
        public static let emphasizeFirstLine = "card_text_emphasize_first_line"
    }

    /// Reads the stored style, falling back field by field to `fallback`.
    public static func load(from defaults: UserDefaults = .standard, fallback: CardTextStyle) -> CardTextStyle {
        func double(_ key: String, _ value: Double) -> Double {
            defaults.object(forKey: key) as? Double ?? value
        }
        return CardTextStyle(
            headingSize: double(Keys.headingSize, fallback.headingSize),
            headingWeight: defaults.string(forKey: Keys.headingWeight).flatMap(Weight.init(rawValue:)) ?? fallback.headingWeight,
            bodySize: double(Keys.bodySize, fallback.bodySize),
            bodyWeight: defaults.string(forKey: Keys.bodyWeight).flatMap(Weight.init(rawValue:)) ?? fallback.bodyWeight,
            design: defaults.string(forKey: Keys.design).flatMap(Design.init(rawValue:)) ?? fallback.design,
            emphasizeFirstLine: defaults.object(forKey: Keys.emphasizeFirstLine) as? Bool ?? fallback.emphasizeFirstLine
        )
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(headingSize, forKey: Keys.headingSize)
        defaults.set(headingWeight.rawValue, forKey: Keys.headingWeight)
        defaults.set(bodySize, forKey: Keys.bodySize)
        defaults.set(bodyWeight.rawValue, forKey: Keys.bodyWeight)
        defaults.set(design.rawValue, forKey: Keys.design)
        defaults.set(emphasizeFirstLine, forKey: Keys.emphasizeFirstLine)
    }

    public static func reset(in defaults: UserDefaults = .standard) {
        for key in [Keys.headingSize, Keys.headingWeight, Keys.bodySize, Keys.bodyWeight,
                    Keys.design, Keys.emphasizeFirstLine] {
            defaults.removeObject(forKey: key)
        }
    }
}
