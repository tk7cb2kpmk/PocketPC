import Combine
import Foundation
import GameController
import UIKit

@MainActor
final class ControllerInputState: ObservableObject {
    @Published private(set) var pressedButtons: Set<XboxButton> = []
    @Published private(set) var pressedDPad: Set<DPadDirection> = []
    @Published private(set) var connectedHardwareControllerName: String?

    var hapticsEnabled: Bool = true
    var onButtonChange: ((XboxButton, Bool) -> Void)?
    var onDPadChange: ((DPadDirection, Bool) -> Void)?

    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    private var observers: [NSObjectProtocol] = []

    init() {
        impactLight.prepare()
        impactMedium.prepare()
        setupHardwareControllerObservers()
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func setButton(_ button: XboxButton, pressed: Bool, triggerHaptics: Bool = true) {
        let alreadyPressed = pressedButtons.contains(button)
        guard alreadyPressed != pressed else { return }

        if pressed {
            pressedButtons.insert(button)
            if triggerHaptics && hapticsEnabled {
                switch button {
                case .a, .b, .x, .y:
                    impactMedium.impactOccurred()
                case .lb, .rb, .start, .select:
                    impactLight.impactOccurred()
                }
            }
        } else {
            pressedButtons.remove(button)
        }

        onButtonChange?(button, pressed)
    }

    func setDPad(_ direction: DPadDirection, pressed: Bool, triggerHaptics: Bool = true) {
        let alreadyPressed = pressedDPad.contains(direction)
        guard alreadyPressed != pressed else { return }

        if pressed {
            pressedDPad.insert(direction)
            if triggerHaptics && hapticsEnabled {
                impactLight.impactOccurred()
            }
        } else {
            pressedDPad.remove(direction)
        }

        onDPadChange?(direction, pressed)
    }

    func releaseAll() {
        let buttons = Array(pressedButtons)
        for button in buttons {
            setButton(button, pressed: false, triggerHaptics: false)
        }
        let dirs = Array(pressedDPad)
        for dir in dirs {
            setDPad(dir, pressed: false, triggerHaptics: false)
        }
    }

    private func setupHardwareControllerObservers() {
        let didConnect = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            Task { @MainActor in
                self?.attach(controller)
            }
        }

        let didDisconnect = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.connectedHardwareControllerName = GCController.controllers().first?.vendorName
            }
        }

        observers = [didConnect, didDisconnect]

        if let existing = GCController.controllers().first {
            attach(existing)
        }
    }

    private func attach(_ controller: GCController) {
        connectedHardwareControllerName = controller.vendorName ?? "Controller"
        guard let gamepad = controller.extendedGamepad else { return }

        gamepad.buttonA.valueChangedHandler = { [weak self] _, _, pressed in
            Task { @MainActor in self?.setButton(.a, pressed: pressed, triggerHaptics: false) }
        }
        gamepad.buttonB.valueChangedHandler = { [weak self] _, _, pressed in
            Task { @MainActor in self?.setButton(.b, pressed: pressed, triggerHaptics: false) }
        }
        gamepad.buttonX.valueChangedHandler = { [weak self] _, _, pressed in
            Task { @MainActor in self?.setButton(.x, pressed: pressed, triggerHaptics: false) }
        }
        gamepad.buttonY.valueChangedHandler = { [weak self] _, _, pressed in
            Task { @MainActor in self?.setButton(.y, pressed: pressed, triggerHaptics: false) }
        }
        gamepad.leftShoulder.valueChangedHandler = { [weak self] _, _, pressed in
            Task { @MainActor in self?.setButton(.lb, pressed: pressed, triggerHaptics: false) }
        }
        gamepad.rightShoulder.valueChangedHandler = { [weak self] _, _, pressed in
            Task { @MainActor in self?.setButton(.rb, pressed: pressed, triggerHaptics: false) }
        }
        gamepad.buttonMenu.valueChangedHandler = { [weak self] _, _, pressed in
            Task { @MainActor in self?.setButton(.start, pressed: pressed, triggerHaptics: false) }
        }
        gamepad.buttonOptions?.valueChangedHandler = { [weak self] _, _, pressed in
            Task { @MainActor in self?.setButton(.select, pressed: pressed, triggerHaptics: false) }
        }
        gamepad.dpad.valueChangedHandler = { [weak self] _, xValue, yValue in
            Task { @MainActor in
                self?.setDPad(.left, pressed: xValue < -0.5, triggerHaptics: false)
                self?.setDPad(.right, pressed: xValue > 0.5, triggerHaptics: false)
                self?.setDPad(.down, pressed: yValue < -0.5, triggerHaptics: false)
                self?.setDPad(.up, pressed: yValue > 0.5, triggerHaptics: false)
            }
        }
    }
}
