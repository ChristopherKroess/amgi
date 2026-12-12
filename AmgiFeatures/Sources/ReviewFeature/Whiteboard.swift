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

/// The drawing surface over the card. Its tools live in the navigation bar
/// (`WhiteboardToolbar`), which takes over from the review controls while
/// the whiteboard is on, so nothing floats over the card itself. Markings
/// stay on the card after the tools close, until the next card.
struct WhiteboardOverlay: View {
    let controller: WhiteboardController

    @Environment(\.palette) private var palette

    var body: some View {
        WhiteboardCanvas(controller: controller, defaultInk: UIColor(palette.textPrimary))
            .accessibilityLabel("Whiteboard")
            .accessibilityHint("Draw or highlight on the card. Stays until the next card.")
    }
}

/// The navigation bar while drawing, the way Notes does it: the three tools
/// on the left, undo and the pencil (to finish) on the right. Tapping the
/// tool that is already selected opens its options — colours for pen and
/// highlighter, plus straight lines for the highlighter, and Clear for the
/// eraser — which keeps the bar to five items, so it fits small phones.
struct WhiteboardToolbar: ToolbarContent {
    let controller: WhiteboardController
    let shortcutsEnabled: Bool
    let onDone: () -> Void

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            WhiteboardToolButton(controller: controller, tool: .pen, label: "Pen", systemImage: "pencil.tip")
            WhiteboardToolButton(controller: controller, tool: .highlighter, label: "Highlighter", systemImage: "highlighter")
            WhiteboardToolButton(controller: controller, tool: .eraser, label: "Eraser", systemImage: "eraser")
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            WhiteboardActionButton(label: "Undo Stroke", systemImage: "arrow.uturn.backward") {
                controller.undo()
            }
            .disabled(!controller.canUndo)
            .keyboardShortcut(shortcutsEnabled ? KeyboardShortcut("z", modifiers: .command) : nil)
            WhiteboardDoneButton(shortcutsEnabled: shortcutsEnabled, onDone: onDone)
        }
    }
}

private struct WhiteboardToolButton: View {
    let controller: WhiteboardController
    let tool: WhiteboardController.Tool
    let label: String
    let systemImage: String

    @Environment(\.palette) private var palette
    @State private var showOptions = false

    private var selected: Bool { controller.tool == tool }

    /// Pen and highlighter wear their ink, so the colour shows without
    /// opening anything; the eraser shows selection in the accent.
    private var tint: Color {
        switch tool {
        case .pen:
            Color(uiColor: controller.penSwatch.color(defaultInk: controller.defaultInk))
        case .highlighter:
            Color(uiColor: controller.highlighterSwatch.color(defaultInk: controller.defaultInk))
        case .eraser:
            palette.accent
        }
    }

    var body: some View {
        Button {
            if selected {
                showOptions = true
            } else {
                controller.tool = tool
            }
        } label: {
            Image(systemName: systemImage)
                .symbolVariant(selected ? .fill : .none)
                .foregroundStyle(selected ? tint : palette.textSecondary)
                .padding(.bottom, 3)
                .overlay(alignment: .bottom) {
                    // A short bar under the active tool, like Notes.
                    Capsule()
                        .fill(selected ? tint : .clear)
                        .frame(width: 14, height: 3)
                }
        }
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(selected ? "Shows options" : "")
        .popover(isPresented: $showOptions) {
            Group {
                if tool == .eraser {
                    WhiteboardEraserOptions(controller: controller) { showOptions = false }
                } else {
                    WhiteboardPalette(controller: controller)
                }
            }
            .presentationCompactAdaptation(.popover)
        }
    }

    private var accessibilityLabel: String {
        switch tool {
        case .pen: "\(label), \(controller.penSwatch.name)"
        case .highlighter: "\(label), \(controller.highlighterSwatch.name)"
        case .eraser: label
        }
    }
}

private struct WhiteboardEraserOptions: View {
    let controller: WhiteboardController
    let dismiss: () -> Void

    var body: some View {
        Button(role: .destructive) {
            controller.clear(recordUndo: true)
            dismiss()
        } label: {
            Label("Clear Whiteboard", systemImage: "trash")
                .amgiFont(.body)
        }
        .disabled(controller.isEmpty)
        .padding(16)
    }
}

private struct WhiteboardActionButton: View {
    let label: String
    let systemImage: String
    let action: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .foregroundStyle(isEnabled ? palette.textPrimary : palette.textTertiary)
        }
        .accessibilityLabel(label)
    }
}

private struct WhiteboardDoneButton: View {
    let shortcutsEnabled: Bool
    let onDone: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: onDone) {
            Image(systemName: "pencil.and.scribble")
                .foregroundStyle(palette.accent)
        }
        .keyboardShortcut(shortcutsEnabled ? KeyboardShortcut("w", modifiers: .command) : nil)
        .accessibilityLabel("Hide Whiteboard")
    }
}

private struct WhiteboardPalette: View {
    let controller: WhiteboardController

    @Environment(\.palette) private var palette

    var body: some View {
        let swatches = controller.tool == .highlighter ? WhiteboardSwatch.highlighter : WhiteboardSwatch.pen
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 6), count: 6), spacing: 6) {
                ForEach(swatches) { swatch in
                    let selected = swatch == controller.currentSwatch
                    Button {
                        controller.setSwatch(swatch)
                    } label: {
                        Circle()
                            .fill(Color(uiColor: swatch.color(defaultInk: controller.defaultInk)))
                            .frame(width: 26, height: 26)
                            .overlay(
                                Circle()
                                    .strokeBorder(selected ? palette.accent : palette.separator, lineWidth: selected ? 2.5 : 1)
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

            if controller.tool == .highlighter {
                Toggle(isOn: Binding(
                    get: { controller.straightHighlights },
                    set: { controller.straightHighlights = $0 }
                )) {
                    Label("Straight lines", systemImage: "line.diagonal")
                        .amgiFont(.body)
                        .foregroundStyle(palette.textPrimary)
                }
                .tint(palette.accent)
            }
        }
        .padding(16)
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
        // PencilKit treats ink as light-mode colour and inverts it in dark
        // mode: white ink drew near-black and yellow highlights olive. The
        // swatches are already the colours meant on screen, so draw them as is.
        canvas.overrideUserInterfaceStyle = .light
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
#else
import Observation

/// No whiteboard without PencilKit (macOS); the reviewer still holds one.
@Observable
@MainActor
final class WhiteboardController {}
#endif
