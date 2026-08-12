import AVFoundation

enum TorchError: LocalizedError {
    case unavailable

    var errorDescription: String? {
        "手電筒目前無法使用，請改用螢幕輸出。"
    }
}

final class TorchController {
    private let device = AVCaptureDevice.default(for: .video)

    func setActive(_ active: Bool) throws {
        guard let device, device.hasTorch, device.isTorchAvailable else {
            if active {
                throw TorchError.unavailable
            }
            return
        }

        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        device.torchMode = active ? .on : .off
    }
}
