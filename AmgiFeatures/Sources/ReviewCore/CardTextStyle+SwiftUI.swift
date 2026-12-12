//
//  CardTextStyle+SwiftUI.swift
//  ReviewCore
//
//  SwiftUI side of `CardTextStyle`, shared by the iPhone reviewer, its
//  settings screen and the watch.
//

public import SwiftUI
public import AmgiCardWeb

public extension CardTextStyle.Weight {
    var fontWeight: Font.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        }
    }
}

public extension CardTextStyle.Design {
    var fontDesign: Font.Design {
        switch self {
        case .serif: .serif
        case .system: .default
        case .rounded: .rounded
        }
    }
}

public extension CardTextStyle {
    /// `scale` carries Dynamic Type: callers pass a `@ScaledMetric` factor.
    func headingFont(scale: CGFloat = 1) -> Font {
        .system(size: headingSize * scale, weight: headingWeight.fontWeight, design: design.fontDesign)
    }

    func bodyFont(scale: CGFloat = 1) -> Font {
        .system(size: bodySize * scale, weight: bodyWeight.fontWeight, design: design.fontDesign)
    }
}

/// The stored `CardTextStyle`, live: a view holding it re-renders when any of
/// its settings changes.
@propertyWrapper
public struct StoredCardTextStyle: DynamicProperty {
    private typealias Keys = CardTextStyle.Keys

    @AppStorage private var headingSize: Double
    @AppStorage private var headingWeight: String
    @AppStorage private var bodySize: Double
    @AppStorage private var bodyWeight: String
    @AppStorage private var design: String
    @AppStorage private var emphasizeFirstLine: Bool
    private let fallback: CardTextStyle

    public init(fallback: CardTextStyle) {
        self.fallback = fallback
        _headingSize = AppStorage(wrappedValue: fallback.headingSize, Keys.headingSize)
        _headingWeight = AppStorage(wrappedValue: fallback.headingWeight.rawValue, Keys.headingWeight)
        _bodySize = AppStorage(wrappedValue: fallback.bodySize, Keys.bodySize)
        _bodyWeight = AppStorage(wrappedValue: fallback.bodyWeight.rawValue, Keys.bodyWeight)
        _design = AppStorage(wrappedValue: fallback.design.rawValue, Keys.design)
        _emphasizeFirstLine = AppStorage(wrappedValue: fallback.emphasizeFirstLine, Keys.emphasizeFirstLine)
    }

    public var wrappedValue: CardTextStyle {
        get {
            CardTextStyle(
                headingSize: headingSize,
                headingWeight: .init(rawValue: headingWeight) ?? fallback.headingWeight,
                bodySize: bodySize,
                bodyWeight: .init(rawValue: bodyWeight) ?? fallback.bodyWeight,
                design: .init(rawValue: design) ?? fallback.design,
                emphasizeFirstLine: emphasizeFirstLine
            )
        }
        nonmutating set {
            headingSize = newValue.headingSize
            headingWeight = newValue.headingWeight.rawValue
            bodySize = newValue.bodySize
            bodyWeight = newValue.bodyWeight.rawValue
            design = newValue.design.rawValue
            emphasizeFirstLine = newValue.emphasizeFirstLine
        }
    }

    public var projectedValue: Binding<CardTextStyle> {
        Binding(get: { wrappedValue }, set: { wrappedValue = $0 })
    }
}
