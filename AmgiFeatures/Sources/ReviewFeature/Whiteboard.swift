//
//  Whiteboard.swift
//  ReviewFeature
//
//  AnkiMobile's scratchpad: a transparent drawing surface over the card for
//  working an answer out by finger or Pencil. Cleared on every new card.
//

#if canImport(UIKit) && canImport(PencilKit)
import SwiftUI
import PencilKit
import Theme
import AnkiKit

/// Drawing surface plus a compact control strip (pen, eraser, undo, clear).
struct WhiteboardOverlay: View {
    /// Changing this clears the board — the review passes the card id.
    let clearToken: CardID?

    @Environment(\.palette) private var palette
    @State private var controller = WhiteboardController()

    var body: some View {
        ZStack(alignment: .topTrailing) {
            WhiteboardCanvas(controller: controller, inkColor: UIColor(palette.textPrimary))
                .accessibilityLabel("Whiteboard")
                .accessibilityHint("Draw to work out the answer. Cleared on the next card.")

            controls
                .padding(8)
        }
        .onChange(of: clearToken) { _, _ in controller.clear() }
    }

    private var controls: some View {
        HStack(spacing: 4) {
            toolButton(
                "Pen",
                systemImage: "pencil.tip",
                selected: controller.tool == .pen
            ) { controller.tool = .pen }
            toolButton(
                "Eraser",
                systemImage: "eraser",
                selected: controller.tool == .eraser
            ) { controller.tool = .eraser }
            toolButton("Undo Stroke", systemImage: "arrow.uturn.backward", selected: false) {
                controller.undo()
            }
            .disabled(!controller.canUndo)
            toolButton("Clear Whiteboard", systemImage: "trash", selected: false) {
                controller.clear()
            }
            .disabled(controller.isEmpty)
        }
        .padding(4)
        .amgiMaterial(.light, in: Capsule())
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
                .frame(width: 32, height: 32)
                .foregroundStyle(selected ? palette.accent : palette.textSecondary)
                .background(selected ? palette.accentSoft : .clear, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Owns the `PKCanvasView` so SwiftUI controls can drive it.
@Observable
@MainActor
final class WhiteboardController {
    enum Tool { case pen, eraser }

    var tool: Tool = .pen {
        didSet { applyTool() }
    }
    private(set) var isEmpty = true
    private(set) var canUndo = false

    @ObservationIgnored let canvas = PKCanvasView()
    @ObservationIgnored var inkColor: UIColor = .label {
        didSet { applyTool() }
    }

    init() {
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        // Finger and Pencil both draw: AnkiMobile's whiteboard is finger-first.
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.contentInsetAdjustmentBehavior = .never
        applyTool()
    }

    func clear() {
        canvas.drawing = PKDrawing()
        canvas.undoManager?.removeAllActions()
        drawingChanged()
    }

    func undo() {
        canvas.undoManager?.undo()
        drawingChanged()
    }

    func drawingChanged() {
        isEmpty = canvas.drawing.strokes.isEmpty
        canUndo = canvas.undoManager?.canUndo ?? !isEmpty
    }

    private func applyTool() {
        switch tool {
        case .pen:
            canvas.tool = PKInkingTool(.pen, color: inkColor, width: 4)
        case .eraser:
            canvas.tool = PKEraserTool(.vector)
        }
    }
}

private struct WhiteboardCanvas: UIViewRepresentable {
    let controller: WhiteboardController
    let inkColor: UIColor

    func makeUIView(context: Context) -> PKCanvasView {
        controller.inkColor = inkColor
        controller.canvas.delegate = context.coordinator
        return controller.canvas
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        if controller.inkColor != inkColor {
            controller.inkColor = inkColor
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
