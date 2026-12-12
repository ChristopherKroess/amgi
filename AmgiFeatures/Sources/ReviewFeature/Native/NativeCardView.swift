//
//  NativeCardView.swift
//  ReviewFeature
//
//  Created by Vladimir Gusev on 20.07.2026.
//

import SwiftUI
import UI
import Theme
import AmgiCardWeb
import ReviewCore

/// Native SwiftUI renderer for allowlist-simple cards (R11). Renders the
/// side's parsed blocks on radius-24 `AmgiCard` surfaces. The first text block
/// is the heading, the rest body copy, both set from the user's
/// `CardTextStyle`. On the answer side the question part (Anki's
/// `{{FrontSide}}`) and the answer get a card each, split at
/// `<hr id=answer>`, instead of running together in one.
struct NativeCardView: View {
    let content: NativeCardContent
    let isAnswerSide: Bool
    /// The front side, for backs whose template has no `<hr id=answer>`.
    var questionContent: NativeCardContent? = nil
    let mediaFolder: URL?

    @Environment(\.palette) private var palette
    @StoredCardTextStyle(fallback: .phoneDefault) private var style
    /// Dynamic Type factor applied on top of the chosen point sizes.
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    private static let cardInsets = EdgeInsets(top: 32, leading: 24, bottom: 32, trailing: 24)

    var body: some View {
        ScrollView {
            VStack(spacing: AmgiSpacing.md) {
                if isAnswerSide, let sections = content.answerSections(front: questionContent) {
                    card(sections.question, headingIndex: headingIndex(in: sections.question))
                    card(sections.answer, headingIndex: nil)
                } else {
                    card(content.blocks, headingIndex: headingIndex(in: content.blocks))
                }
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, AmgiSpacing.lg)
        }
    }

    private func card(_ blocks: [NativeCardContent.Block], headingIndex: Int?) -> some View {
        AmgiCard(
            background: .surface,
            cornerRadius: AmgiRadius.card,
            contentInsets: Self.cardInsets
        ) {
            VStack(spacing: AmgiSpacing.lg) {
                ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                    blockView(block, isHeading: index == headingIndex)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func headingIndex(in blocks: [NativeCardContent.Block]) -> Int? {
        guard style.emphasizeFirstLine else { return nil }
        return blocks.firstIndex {
            if case .text = $0 { return true }
            return false
        }
    }

    @ViewBuilder
    private func blockView(_ block: NativeCardContent.Block, isHeading: Bool) -> some View {
        switch block {
        case .text(let attributed):
            // One `Text` with ternary modifier arguments rather than an
            // if/else over two `Text`s: the branches differed only in font and
            // scale factor, and `_ConditionalContent` would give the same
            // block two structural identities.
            Text(attributed)
                .font(isHeading ? style.headingFont(scale: textScale) : style.bodyFont(scale: textScale))
                .minimumScaleFactor(isHeading ? 0.6 : 1)
                .multilineTextAlignment(.center)
                .foregroundStyle(palette.textPrimary)
        case .image(let filename):
            // Decoded and downsampled off the main thread — a full-resolution
            // decode here lands squarely in the answer-reveal frame.
            DownsampledImage(
                url: mediaFolder?.appendingPathComponent(filename),
                maxPixelSize: AmgiImagePixelSize.card
            ) { image in
                image
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: AmgiRadius.small, style: .continuous))
            } placeholder: {
                EmptyView()
            }
        case .divider:
            Rectangle()
                .fill(palette.separator)
                .frame(height: 1)
                .padding(.horizontal, 24)
        }
    }
}

#if DEBUG
#Preview("Front") {
    NativeCardView(
        content: .parse(html: "猫"),
        isAnswerSide: false,
        mediaFolder: nil
    )
}

#Preview("Back") {
    NativeCardView(
        content: .parse(html: "猫<hr id=answer>cat<br><i>The cat sat on the mat.</i>"),
        isAnswerSide: true,
        mediaFolder: nil
    )
}
#endif
