import AVFoundation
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
    var soundEnabled = true {
        didSet {
            if !soundEnabled {
                tone.stop()
            }
        }
    }

    private let torch = TorchController()
    private let tone = CWToneGenerator()
    private var playbackTask: Task<Void, Never>?
    private var previousScreenBrightness: CGFloat?
    private var brightnessRestoreTask: Task<Void, Never>?
    private var manualSignalStartedAt: Date?
    private var manualEndTask: Task<Void, Never>?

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
            manualSignalStartedAt = Date()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func endManualSignal(output: SignalOutput) {
        guard let manualSignalStartedAt else { return }
        self.manualSignalStartedAt = nil
        let remaining = max(0, 0.1 - Date().timeIntervalSince(manualSignalStartedAt))
        if output == .torch {
            try? torch.setActive(false)
        }
        guard remaining > 0, output == .screen || soundEnabled else {
            finishManualSignal(output: output)
            return
        }

        manualEndTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled, let self else { return }
            finishManualSignal(output: output)
            manualEndTask = nil
        }
    }

    func stop() {
        playbackTask?.cancel()
        playbackTask = nil
        manualEndTask?.cancel()
        manualEndTask = nil
        manualSignalStartedAt = nil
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
        if !active {
            tone.stop()
        }

        switch output {
        case .screen:
            isScreenLit = active
        case .torch:
            try torch.setActive(active)
        }

        if active, soundEnabled {
            do {
                try tone.setActive(true)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func finishPlayback(error: String? = nil) {
        try? torch.setActive(false)
        tone.stop()
        isScreenLit = false
        isPlaying = false
        isPaused = false
        UIApplication.shared.isIdleTimerDisabled = false
        restoreScreenBrightness()
        if let error {
            errorMessage = error
        }
    }

    private func finishManualSignal(output: SignalOutput) {
        try? setSignal(false, output: output)
        restoreScreenBrightness()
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

@MainActor
private final class CWToneGenerator {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let buffer: AVAudioPCMBuffer
    private var shutdownTask: Task<Void, Never>?

    init() {
        let sampleRate = 44_100.0
        let frameCount = AVAudioFrameCount(sampleRate / 10)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount

        let samples = buffer.floatChannelData![0]
        for frame in 0..<Int(frameCount) {
            let angle = 2 * Double.pi * 700 * Double(frame) / sampleRate
            samples[frame] = Float(sin(angle)) * 0.22
        }

        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    func setActive(_ active: Bool) throws {
        guard active else {
            stop()
            return
        }

        shutdownTask?.cancel()
        shutdownTask = nil
        if !engine.isRunning {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient)
            try session.setActive(true)
            engine.prepare()
            try engine.start()
        }
        guard !player.isPlaying else { return }
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        player.play()
    }

    func stop() {
        player.stop()
        shutdownTask?.cancel()
        shutdownTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self else { return }
            engine.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            shutdownTask = nil
        }
    }
}
