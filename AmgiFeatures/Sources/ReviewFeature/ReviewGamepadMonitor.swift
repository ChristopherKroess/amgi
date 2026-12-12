//
//  ReviewGamepadMonitor.swift
//  ReviewFeature
//

#if canImport(GameController)
import GameController
import Observation
import ReviewCore

/// Listens to every connected game controller while the reviewer is on
/// screen and reports button presses as `ReviewGamepadButton`s (#35, #94).
///
/// Presses only — a held button reports once — and handlers run on the main
/// queue, so `onPress` can drive the session directly.
@MainActor
@Observable
final class ReviewGamepadMonitor {
    /// The most recently connected controller's name, for the settings screen.
    private(set) var connectedControllerName: String?

    @ObservationIgnored var onPress: ((ReviewGamepadButton) -> Void)?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var attached: [ObjectIdentifier: GCController] = [:]

    func start() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: .GCControllerDidConnect, object: nil, queue: .main
        ) { [weak self] _ in
            // Re-scan rather than pass the controller across isolation.
            MainActor.assumeIsolated { self?.refresh() }
        })
        observers.append(center.addObserver(
            forName: .GCControllerDidDisconnect, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        })
        GCController.controllers().forEach(attach)
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        attached.values.forEach(clearHandlers)
        attached.removeAll()
        connectedControllerName = nil
    }

    /// Attaches every connected controller and lets go of any that left.
    private func refresh() {
        let current = GCController.controllers()
        let live = Set(current.map(ObjectIdentifier.init))
        for (key, controller) in attached where !live.contains(key) {
            detach(controller)
        }
        current.forEach(attach)
    }

    private func attach(_ controller: GCController) {
        let key = ObjectIdentifier(controller)
        guard attached[key] == nil, let pad = controller.extendedGamepad else { return }
        attached[key] = controller
        connectedControllerName = controller.vendorName ?? "Game Controller"
        controller.handlerQueue = .main

        for button in ReviewGamepadButton.allCases {
            Self.input(button, on: pad).pressedChangedHandler = { [weak self] _, _, pressed in
                guard pressed else { return }
                MainActor.assumeIsolated { self?.onPress?(button) }
            }
        }
    }

    private func detach(_ controller: GCController) {
        let key = ObjectIdentifier(controller)
        guard let known = attached.removeValue(forKey: key) else { return }
        clearHandlers(known)
        connectedControllerName = attached.values.first.map { $0.vendorName ?? "Game Controller" }
    }

    private func clearHandlers(_ controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }
        for button in ReviewGamepadButton.allCases {
            Self.input(button, on: pad).pressedChangedHandler = nil
        }
    }

    private static func input(_ button: ReviewGamepadButton, on pad: GCExtendedGamepad) -> GCControllerButtonInput {
        switch button {
        case .buttonA: pad.buttonA
        case .buttonB: pad.buttonB
        case .buttonX: pad.buttonX
        case .buttonY: pad.buttonY
        case .leftShoulder: pad.leftShoulder
        case .rightShoulder: pad.rightShoulder
        case .leftTrigger: pad.leftTrigger
        case .rightTrigger: pad.rightTrigger
        case .dpadUp: pad.dpad.up
        case .dpadDown: pad.dpad.down
        case .dpadLeft: pad.dpad.left
        case .dpadRight: pad.dpad.right
        }
    }
}
#endif
