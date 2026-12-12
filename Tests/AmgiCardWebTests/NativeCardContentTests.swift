//
//  NativeCardContentTests.swift
//  AmgiCardWebTests
//
//  Created by Vladimir Gusev on 20.07.2026.
//

import Foundation
import Testing
@testable import AmgiCardWeb

@Suite struct NativeCardContentTests {
    private func texts(_ content: NativeCardContent) -> [String] {
        content.blocks.compactMap {
            if case .text(let attributed) = $0 { return String(attributed.characters) }
            return nil
        }
    }

    @Test func plainTextIsOneBlock() {
        let content = NativeCardContent.parse(html: "猫")
        #expect(texts(content) == ["猫"])
        #expect(content.audioFiles.isEmpty)
    }

    @Test func brSplitsBlocks() {
        let content = NativeCardContent.parse(html: "cat<br>a small feline")
        #expect(texts(content) == ["cat", "a small feline"])
    }

    @Test func divsSplitBlocks() {
        let content = NativeCardContent.parse(html: "<div>front</div><div>back</div>")
        #expect(texts(content) == ["front", "back"])
    }

    @Test func hrBecomesDivider() {
        let content = NativeCardContent.parse(html: "a<hr>b")
        #expect(content.blocks.count == 3)
        #expect(content.blocks[1] == .divider)
    }

    @Test func imgBecomesImageBlock() {
        let content = NativeCardContent.parse(html: "<img src=\"cat.jpg\">")
        #expect(content.blocks == [.image(filename: "cat.jpg")])
    }

    @Test func soundMarkerExtractedNotRendered() {
        let content = NativeCardContent.parse(html: "hello [sound:hello.mp3]")
        #expect(content.audioFiles == ["hello.mp3"])
        #expect(texts(content) == ["hello"])
    }

    @Test func multipleSoundsKeepOrder() {
        let content = NativeCardContent.parse(html: "[sound:a.mp3][sound:b.mp3]")
        #expect(content.audioFiles == ["a.mp3", "b.mp3"])
        #expect(content.blocks.isEmpty)
    }

    @Test func boldSurvivesAsAttributedRun() {
        let content = NativeCardContent.parse(html: "a <b>bold</b> word")
        guard case .text(let attributed) = content.blocks.first else {
            Issue.record("expected text block")
            return
        }
        #expect(String(attributed.characters) == "a bold word")
        let hasBoldRun = attributed.runs.contains { run in
            run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true
        }
        #expect(hasBoldRun)
    }

    @Test func italicSurvivesAsAttributedRun() {
        let content = NativeCardContent.parse(html: "an <i>example</i>")
        guard case .text(let attributed) = content.blocks.first else {
            Issue.record("expected text block")
            return
        }
        let hasItalicRun = attributed.runs.contains { run in
            run.inlinePresentationIntent?.contains(.emphasized) == true
        }
        #expect(hasItalicRun)
    }

    @Test func entitiesAreDecoded() {
        let content = NativeCardContent.parse(html: "a &amp; b&nbsp;&lt;c&gt;")
        #expect(texts(content) == ["a & b \u{003C}c\u{003E}"])
    }

    @Test func literalAsterisksAreNotMarkdown() {
        let content = NativeCardContent.parse(html: "2 * 3 * 4")
        #expect(texts(content) == ["2 * 3 * 4"])
    }

    @Test func emptyBlocksAreDropped() {
        let content = NativeCardContent.parse(html: "<div>a</div><div></div><br><div> </div>")
        #expect(texts(content) == ["a"])
    }

    @Test func unknownTagsAreStripped() {
        let content = NativeCardContent.parse(html: "<span style=\"x\">word</span>")
        #expect(texts(content) == ["word"])
    }

    // MARK: - Answer separation

    @Test func answerMarkerSplitsBackIntoQuestionAndAnswer() {
        let back = NativeCardContent.parse(
            html: "<div class=m>Module 1</div><div>Task: predict a number</div>\n\n<hr id=answer>\n\n<b>Regression</b> (supervised)"
        )
        #expect(back.blocks.contains(.divider) == false)
        let sections = back.answerSections(front: nil)
        #expect(sections.map { $0.question.count } == 2)
        #expect(sections.map { $0.answer.count } == 1)
        if case .text(let answer)? = sections?.answer.first {
            #expect(String(answer.characters) == "Regression (supervised)")
        } else {
            Issue.record("answer should be text")
        }
    }

    @Test func quotedAnswerMarkerIsRecognized() {
        let back = NativeCardContent.parse(html: "q<hr id=\"answer\" class=x>a")
        #expect(back.answerStart == 1)
        #expect(texts(back) == ["q", "a"])
    }

    @Test func plainDividerAfterFrontSideIsTheFallbackSplit() {
        let front = NativeCardContent.parse(html: "cat")
        let back = NativeCardContent.parse(html: "cat<hr>a small feline")
        let sections = back.answerSections(front: front)
        #expect(sections?.question == front.blocks)
        #expect(sections.map { $0.answer.count } == 1)
    }

    @Test func backWithoutQuestionPartHasNoSections() {
        let front = NativeCardContent.parse(html: "cat")
        let back = NativeCardContent.parse(html: "a small feline")
        #expect(back.answerSections(front: front) == nil)
    }

    @Test func styleAndScriptBodiesAreDropped() {
        let content = NativeCardContent.parse(html: "<style>.card { color: red }</style>word<script>var x = 1</script>")
        #expect(texts(content) == ["word"])
    }
}
