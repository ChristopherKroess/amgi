//
//  WhiteboardStraightenTests.swift
//  AmgiAppTests
//
//  Straight-line highlighting: a wobbly stroke becomes a straight segment,
//  levelled when it runs close to horizontal.
//

import PencilKit
import Testing
@testable import ReviewFeature

@MainActor
@Suite struct WhiteboardStraightenTests {
    private func stroke(_ points: [CGPoint]) -> PKStroke {
        let controlPoints = points.enumerated().map { index, location in
            PKStrokePoint(
                location: location, timeOffset: Double(index) * 0.01,
                size: CGSize(width: 20, height: 20), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2
            )
        }
        let ink = PKInk(.monoline, color: .yellow)
        return PKStroke(ink: ink, path: PKStrokePath(controlPoints: controlPoints, creationDate: .now))
    }

    @Test func nearlyHorizontalStrokeIsLevelled() throws {
        let wobbly = stroke([CGPoint(x: 10, y: 100), CGPoint(x: 60, y: 108), CGPoint(x: 120, y: 94), CGPoint(x: 200, y: 112)])
        let straight = try #require(WhiteboardController.straightened(wobbly))
        let points = Array(straight.path)
        #expect(points.allSatisfy { abs($0.location.y - 100) < 0.5 })
        #expect(abs((points.first?.location.x ?? 0) - 10) < 0.5)
        #expect(abs((points.last?.location.x ?? 0) - 200) < 0.5)
    }

    @Test func steepStrokeKeepsItsAngle() throws {
        let diagonal = stroke([CGPoint(x: 0, y: 0), CGPoint(x: 40, y: 50), CGPoint(x: 100, y: 100)])
        let straight = try #require(WhiteboardController.straightened(diagonal))
        let last = try #require(Array(straight.path).last)
        #expect(abs(last.location.y - 100) < 0.5)
    }

    @Test func aTapIsLeftAlone() {
        #expect(WhiteboardController.straightened(stroke([CGPoint(x: 5, y: 5), CGPoint(x: 7, y: 6)])) == nil)
    }
}

@MainActor
@Suite struct WhiteboardWidenTests {
    @Test func widenedStrokeHasUniformWidth() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 30, y: 5), CGPoint(x: 60, y: 0)].enumerated().map { index, location in
            PKStrokePoint(
                location: location, timeOffset: Double(index) * 0.01,
                size: CGSize(width: 3 + CGFloat(index), height: 3 + CGFloat(index)), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2
            )
        }
        let stroke = PKStroke(ink: PKInk(.monoline, color: .yellow), path: PKStrokePath(controlPoints: points, creationDate: .now))
        let wide = WhiteboardController.widened(stroke, width: 24)
        #expect(Array(wide.path).allSatisfy { $0.size.width == 24 })
        #expect(Array(wide.path).map(\.location) == points.map(\.location))
    }
}
