import Observation
import UIKit

enum SignalOutput: String, CaseIterable, Identifiable {
    case screen = "螢幕"
    case torch = "手電筒"

    var id: Self { self }
}

@MainActor
@Observable
final class MorsePlayer {
    var isPlaying = false
    var isPaused = false
    var isScreenLit = false
    var overlayText: String?
    var errorMessage: String?

    private let torch = TorchController()
    private var playbackTask: Task<Void, Never>?
    private var previousScreenBrightness: CGFloat?
    private var brightnessRestoreTask: Task<Void, Never>?

    func play(_ source: String, output: SignalOutput, wpm: Double, displayText: String?) {
        stop()
        let signals = MorseTiming.signals(for: source)
        guard !signals.isEmpty else { return }

        errorMessage = nil
        overlayText = displayText
        isPlaying = true
        UIApplication.shared.isIdleTimerDisabled = true
        if output == .screen {
            beginScreenOutput()
        }
        let unit = MorseTiming.unitDuration(wpm: wpm)

        playbackTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                for signal in signals {
                    try setSignal(signal.isOn, output: output)
                    try await wait(seconds: unit * Double(signal.units), signal: signal, output: output)
                }
                finishPlayback()
            } catch is CancellationError {
                finishPlayback()
            } catch {
                finishPlayback(error: error.localizedDescription)
            }
        }
    }

    func togglePause() {
        guard isPlaying else { return }
        isPaused.toggle()
    }

    func beginManualSignal(output: SignalOutput) {
        stop()
        errorMessage = nil
        if output == .screen {
            beginScreenOutput()
        }
        do {
            try setSignal(true, output: output)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func endManualSignal(output: SignalOutput) {
        try? setSignal(false, output: output)
        restoreScreenBrightness()
    }

    func stop() {
        playbackTask?.cancel()
        playbackTask = nil
        finishPlayback()
    }

    private func wait(seconds: TimeInterval, signal: MorseSignal, output: SignalOutput) async throws {
        var remaining = seconds
        while remaining > 0 {
            try Task.checkCancellation()
            if isPaused {
                if signal.isOn {
                    try setSignal(false, output: output)
                }
                while isPaused {
                    try Task.checkCancellation()
                    try await Task.sleep(for: .milliseconds(50))
                }
                if signal.isOn {
                    try setSignal(true, output: output)
                }
            }

            let slice = min(remaining, 0.02)
            try await Task.sleep(for: .seconds(slice))
            remaining -= slice
        }
    }

    private func setSignal(_ active: Bool, output: SignalOutput) throws {
        switch output {
        case .screen:
            isScreenLit = active
        case .torch:
            try torch.setActive(active)
        }
    }

    private func finishPlayback(error: String? = nil) {
        try? torch.setActive(false)
        isScreenLit = false
        isPlaying = false
        isPaused = false
        UIApplication.shared.isIdleTimerDisabled = false
        restoreScreenBrightness()
        if let error {
            errorMessage = error
        }
    }

    private func beginScreenOutput() {
        brightnessRestoreTask?.cancel()
        brightnessRestoreTask = nil
        if previousScreenBrightness == nil {
            previousScreenBrightness = UIScreen.main.brightness
        }
        UIScreen.main.brightness = 1
    }

    private func restoreScreenBrightness() {
        guard let previousScreenBrightness else { return }
        UIScreen.main.brightness = previousScreenBrightness
        brightnessRestoreTask?.cancel()
        brightnessRestoreTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, let self else { return }
            UIScreen.main.brightness = previousScreenBrightness
            self.previousScreenBrightness = nil
            self.brightnessRestoreTask = nil
        }
    }
}
