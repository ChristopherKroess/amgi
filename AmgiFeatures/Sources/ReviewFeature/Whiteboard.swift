//
//  Whiteboard.swift
//  ReviewFeature
//
//  AnkiMobile's scratchpad: a transparent drawing surface over the card for
//  working an answer out by finger or Pencil, plus a highlighter for marking
//  the card's text. Cleared on every new card.
//

#if canImport(UIKit) && canImport(PencilKit)
import SwiftUI
import PencilKit
import Theme
import AnkiKit

/// Drawing surface plus a floating glass tool strip: pen, highlighter,
/// eraser, colour, straight-line highlighting, undo and clear.
struct WhiteboardOverlay: View {
    /// Changing this clears the board — the review passes the card id.
    let clearToken: CardID?

    @Environment(\.palette) private var palette
    @State private var controller = WhiteboardController()
    @State private var showColors = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            WhiteboardCanvas(controller: controller, defaultInk: UIColor(palette.textPrimary))
                .accessibilityLabel("Whiteboard")
                .accessibilityHint("Draw or highlight to work out the answer. Cleared on the next card.")

            VStack(alignment: .trailing, spacing: 8) {
                controls
                if showColors, controller.tool != .eraser {
                    colorPalette
                        .transition(.scale(scale: 0.9, anchor: .topTrailing).combined(with: .opacity))
                }
            }
            .padding(8)
            .animation(AmgiMotion.standard, value: showColors)
            .animation(AmgiMotion.standard, value: controller.tool)
        }
        .onChange(of: clearToken) { _, _ in controller.clear(recordUndo: false) }
    }

    // MARK: - Tool strip

    private var controls: some View {
        HStack(spacing: 2) {
            toolButton("Pen", systemImage: "pencil.tip", selected: controller.tool == .pen) {
                select(.pen)
            }
            toolButton("Highlighter", systemImage: "highlighter", selected: controller.tool == .highlighter) {
                select(.highlighter)
            }
            toolButton("Eraser", systemImage: "eraser", selected: controller.tool == .eraser) {
                select(.eraser)
            }

            if controller.tool != .eraser {
                divider
                Button {
                    showColors.toggle()
                } label: {
                    Circle()
                        .fill(Color(uiColor: controller.currentSwatch.color(defaultInk: controller.defaultInk)))
                        .frame(width: 20, height: 20)
                        .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1.5))
                        .frame(width: 34, height: 34)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Colour: \(controller.currentSwatch.name)")
                .accessibilityHint("Shows the colours")
            }

            if controller.tool == .highlighter {
                toolButton(
                    controller.straightHighlights ? "Straight Lines On" : "Straight Lines Off",
                    systemImage: "line.diagonal",
                    selected: controller.straightHighlights
                ) {
                    controller.straightHighlights.toggle()
                }
            }

            divider
            toolButton("Undo Stroke", systemImage: "arrow.uturn.backward", selected: false) {
                controller.undo()
            }
            .disabled(!controller.canUndo)
            toolButton("Clear Whiteboard", systemImage: "trash", selected: false) {
                controller.clear(recordUndo: true)
            }
            .disabled(controller.isEmpty)
        }
        .padding(4)
        .amgiMaterial(.light, in: Capsule())
    }

    private var divider: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(width: 1, height: 20)
            .padding(.horizontal, 2)
    }

    private var colorPalette: some View {
        let swatches = controller.tool == .highlighter ? WhiteboardSwatch.highlighter : WhiteboardSwatch.pen
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 4), count: 6), spacing: 4) {
            ForEach(swatches) { swatch in
                let selected = swatch == controller.currentSwatch
                Button {
                    controller.setSwatch(swatch)
                } label: {
                    Circle()
                        .fill(Color(uiColor: swatch.color(defaultInk: controller.defaultInk)))
                        .frame(width: 24, height: 24)
                        .overlay(
                            Circle()
                                .strokeBorder(selected ? palette.accent : .white.opacity(0.35), lineWidth: selected ? 2.5 : 1)
                                .padding(selected ? -4 : 0)
                        )
                        .frame(width: 34, height: 34)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(swatch.name)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .fixedSize()
        .padding(8)
        .amgiMaterial(.light, in: RoundedRectangle(cornerRadius: AmgiRadius.hero, style: .continuous))
    }

    private func select(_ tool: WhiteboardController.Tool) {
        if controller.tool == tool, tool != .eraser {
            showColors.toggle()
        } else {
            controller.tool = tool
        }
    }

    private func toolButton(
        _ label: String,
        systemImage: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .amgiFont(.captionBold)
                .frame(width: 34, height: 34)
                .foregroundStyle(selected ? palette.accent : palette.textPrimary)
                .background(selected ? palette.accentSoft : .clear, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Colours

struct WhiteboardSwatch: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    /// nil = the card's text colour (white in dark mode, black in light).
    let rgb: UInt32?

    func color(defaultInk: UIColor) -> UIColor {
        guard let rgb else { return defaultInk }
        // Ink is drawing state, not app chrome: fixed hues, so a highlight
        // means the same colour whatever the theme.
        return UIColor(Color(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        ))
    }

    static let pen: [WhiteboardSwatch] = [
        .init(id: "ink", name: "Text Colour", rgb: nil),
        .init(id: "red", name: "Red", rgb: 0xFF453A),
        .init(id: "orange", name: "Orange", rgb: 0xFF9F0A),
        .init(id: "yellow", name: "Yellow", rgb: 0xFFD60A),
        .init(id: "green", name: "Green", rgb: 0x30D158),
        .init(id: "mint", name: "Mint", rgb: 0x63E6E2),
        .init(id: "blue", name: "Blue", rgb: 0x0A84FF),
        .init(id: "indigo", name: "Indigo", rgb: 0x5E5CE6),
        .init(id: "purple", name: "Purple", rgb: 0xBF5AF2),
        .init(id: "pink", name: "Pink", rgb: 0xFF375F),
        .init(id: "brown", name: "Brown", rgb: 0xAC8E68),
        .init(id: "gray", name: "Grey", rgb: 0x8E8E93),
    ]

    /// Classic highlighter inks, bright enough to read through.
    static let highlighter: [WhiteboardSwatch] = [
        .init(id: "hl-yellow", name: "Yellow", rgb: 0xFFE600),
        .init(id: "hl-lime", name: "Lime", rgb: 0xA6FF00),
        .init(id: "hl-green", name: "Green", rgb: 0x34E07A),
        .init(id: "hl-cyan", name: "Cyan", rgb: 0x2EE6FF),
        .init(id: "hl-blue", name: "Blue", rgb: 0x4C9BFF),
        .init(id: "hl-violet", name: "Violet", rgb: 0xB57BFF),
        .init(id: "hl-pink", name: "Pink", rgb: 0xFF5FC8),
        .init(id: "hl-rose", name: "Rose", rgb: 0xFF6B81),
        .init(id: "hl-orange", name: "Orange", rgb: 0xFF9F1C),
        .init(id: "hl-peach", name: "Peach", rgb: 0xFFC48C),
        .init(id: "hl-red", name: "Red", rgb: 0xFF3B30),
        .init(id: "hl-white", name: "White", rgb: 0xFFFFFF),
    ]
}

// MARK: - Controller

/// Owns the `PKCanvasView` so SwiftUI controls can drive it. Undo is the
/// board's own history of drawings rather than the canvas's undo manager,
/// because straightening a highlight rewrites the stroke after the fact,
/// which PencilKit's undo stack doesn't know about.
@Observable
@MainActor
final class WhiteboardController {
    enum Tool { case pen, highlighter, eraser }

    var tool: Tool = .pen {
        didSet { applyTool() }
    }
    var straightHighlights: Bool = UserDefaults.standard.bool(forKey: Keys.straight) {
        didSet { UserDefaults.standard.set(straightHighlights, forKey: Keys.straight) }
    }
    private(set) var penSwatch: WhiteboardSwatch
    private(set) var highlighterSwatch: WhiteboardSwatch
    private(set) var isEmpty = true
    private(set) var canUndo = false

    var currentSwatch: WhiteboardSwatch {
        tool == .highlighter ? highlighterSwatch : penSwatch
    }

    @ObservationIgnored let canvas = PKCanvasView()
    @ObservationIgnored var defaultInk: UIColor = .label {
        didSet { applyTool() }
    }
    @ObservationIgnored private var history: [PKDrawing] = []
    @ObservationIgnored private var lastDrawing = PKDrawing()
    @ObservationIgnored private var isRewriting = false

    private enum Keys {
        static let pen = "whiteboard_pen_swatch"
        static let highlighter = "whiteboard_highlighter_swatch"
        static let straight = "whiteboard_straight_highlights"
    }

    private static let penWidth: CGFloat = 4
    /// Stroke-point size for the highlighter. Monoline draws a point about
    /// 1.85x its size wide (measured on device scale), so 14 gives a ~26 pt
    /// band: one line of 20 pt card text.
    private static let highlighterWidth: CGFloat = 14
    private static let highlighterAlpha: CGFloat = 0.45

    init() {
        let defaults = UserDefaults.standard
        penSwatch = WhiteboardSwatch.pen.first { $0.id == defaults.string(forKey: Keys.pen) }
            ?? WhiteboardSwatch.pen[0]
        highlighterSwatch = WhiteboardSwatch.highlighter.first { $0.id == defaults.string(forKey: Keys.highlighter) }
            ?? WhiteboardSwatch.highlighter[0]
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        // Finger and Pencil both draw: AnkiMobile's whiteboard is finger-first.
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.contentInsetAdjustmentBehavior = .never
        applyTool()
    }

    func setSwatch(_ swatch: WhiteboardSwatch) {
        if tool == .highlighter {
            highlighterSwatch = swatch
            UserDefaults.standard.set(swatch.id, forKey: Keys.highlighter)
        } else {
            penSwatch = swatch
            UserDefaults.standard.set(swatch.id, forKey: Keys.pen)
        }
        applyTool()
    }

    func clear(recordUndo: Bool) {
        if recordUndo, !canvas.drawing.strokes.isEmpty {
            history.append(canvas.drawing)
        } else if !recordUndo {
            history.removeAll()
        }
        replaceDrawing(PKDrawing())
    }

    func undo() {
        guard let previous = history.popLast() else { return }
        replaceDrawing(previous)
    }

    /// Called by the canvas delegate for every user edit.
    func drawingChanged() {
        guard !isRewriting else { return }
        let drawing = canvas.drawing
        history.append(lastDrawing)
        if history.count > 100 { history.removeFirst(history.count - 100) }
        if tool == .highlighter,
           drawing.strokes.count == lastDrawing.strokes.count + 1,
           let last = drawing.strokes.last {
            // Monoline ink caps the tool width well below a line of text, so
            // the highlight's real width goes onto the points afterwards.
            let width = Self.highlighterWidth
            let rewrittenStroke = straightHighlights
                ? (Self.straightened(last, width: width) ?? Self.widened(last, width: width))
                : Self.widened(last, width: width)
            var rewritten = drawing
            rewritten.strokes[rewritten.strokes.count - 1] = rewrittenStroke
            isRewriting = true
            canvas.drawing = rewritten
            isRewriting = false
        }
        lastDrawing = canvas.drawing
        refreshState()
    }

    private func replaceDrawing(_ drawing: PKDrawing) {
        isRewriting = true
        canvas.drawing = drawing
        isRewriting = false
        lastDrawing = drawing
        refreshState()
    }

    private func refreshState() {
        isEmpty = canvas.drawing.strokes.isEmpty
        canUndo = !history.isEmpty
    }

    private func applyTool() {
        switch tool {
        case .pen:
            canvas.tool = PKInkingTool(.pen, color: penSwatch.color(defaultInk: defaultInk), width: Self.penWidth)
        case .highlighter:
            // Not `.marker`: its multiply blend all but vanishes on a dark
            // card. A translucent uniform-width line reads on both.
            let ink = PKInk.InkType.monoline
            let width = min(Self.highlighterWidth * 2, ink.validWidthRange.upperBound)
            let color = highlighterSwatch.color(defaultInk: defaultInk).withAlphaComponent(Self.highlighterAlpha)
            canvas.tool = PKInkingTool(ink, color: color, width: width)
        case .eraser:
            canvas.tool = PKEraserTool(.vector)
        }
    }

    /// The stroke as a straight segment from its first point to its last,
    /// levelled when it runs within ~14° of horizontal — the way a ruler-
    /// guided highlight over a line of text would.
    /// The same stroke at a uniform `width`.
    static func widened(_ stroke: PKStroke, width: CGFloat) -> PKStroke {
        let points = stroke.path.map { point in
            PKStrokePoint(
                location: point.location, timeOffset: point.timeOffset,
                size: CGSize(width: width, height: width), opacity: point.opacity,
                force: point.force, azimuth: point.azimuth, altitude: point.altitude
            )
        }
        let path = PKStrokePath(controlPoints: points, creationDate: stroke.path.creationDate)
        return PKStroke(ink: stroke.ink, path: path, transform: stroke.transform, mask: nil)
    }

    static func straightened(_ stroke: PKStroke, width: CGFloat? = nil) -> PKStroke? {
        let points = Array(stroke.path)
        guard let first = points.first, let last = points.last else { return nil }
        let start = first.location
        var end = last.location
        let dx = end.x - start.x
        let dy = end.y - start.y
        guard hypot(dx, dy) > 8 else { return nil }
        if abs(dy) < abs(dx) * 0.25 { end.y = start.y }

        let steps = max(2, Int(hypot(end.x - start.x, end.y - start.y) / 6))
        let controlPoints = (0...steps).map { index -> PKStrokePoint in
            let t = CGFloat(index) / CGFloat(steps)
            return PKStrokePoint(
                location: CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t),
                timeOffset: first.timeOffset + (last.timeOffset - first.timeOffset) * t,
                size: width.map { CGSize(width: $0, height: $0) } ?? first.size,
                opacity: first.opacity,
                force: first.force,
                azimuth: first.azimuth,
                altitude: first.altitude
            )
        }
        let path = PKStrokePath(controlPoints: controlPoints, creationDate: stroke.path.creationDate)
        return PKStroke(ink: stroke.ink, path: path, transform: stroke.transform, mask: nil)
    }
}

private struct WhiteboardCanvas: UIViewRepresentable {
    let controller: WhiteboardController
    let defaultInk: UIColor

    func makeUIView(context: Context) -> PKCanvasView {
        controller.defaultInk = defaultInk
        controller.canvas.delegate = context.coordinator
        return controller.canvas
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        if controller.defaultInk != defaultInk {
            controller.defaultInk = defaultInk
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(controller: controller) }

    @MainActor
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let controller: WhiteboardController
        init(controller: WhiteboardController) { self.controller = controller }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            controller.drawingChanged()
        }
    }
}
#endif
