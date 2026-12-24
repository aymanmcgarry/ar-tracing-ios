import AVFoundation

/// The back camera that looks at the paper, and the few things the app changes on it.
struct Lens: @unchecked Sendable {
    let device: AVCaptureDevice

    /// Combined cameras come first, because they switch to whichever lens is sharp up close.
    static func best() -> Lens? {
        for kind in [AVCaptureDevice.DeviceType.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera] {
            if let device = AVCaptureDevice.default(kind, for: .video, position: .back) { return Lens(device: device) }
        }
        return nil
    }

    /// On combined cameras zoom 1 is the wide view, so the usual view begins at the first switch.
    private var usualZoom: CGFloat { CGFloat(truncating: device.virtualDeviceSwitchOverVideoZoomFactors.first ?? 1) }
    var seesWider: Bool { usualZoom > 1 }
    var hasLamp: Bool { device.hasTorch }
    /// The sensor is working hard, so the paper is badly lit.
    var isStraining: Bool { device.iso > device.activeFormat.maxISO * 0.7 }

    func show(wide: Bool) { adjust { $0.videoZoomFactor = wide ? 1 : usualZoom } }

    func lamp(on: Bool) { adjust { if $0.hasTorch, $0.isTorchAvailable { $0.torchMode = on ? .on : .off } } }

    /// Keeps focus and lens as they are while someone draws. Otherwise the view jumps each time a hand comes in.
    func freeze(_ isFrozen: Bool) {
        adjust { device in
            if !isFrozen, device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
            let focus: AVCaptureDevice.FocusMode = isFrozen ? .locked : .continuousAutoFocus
            if device.isFocusModeSupported(focus) { device.focusMode = focus }
            if device.activePrimaryConstituentDeviceSwitchingBehavior != .unsupported {
                device.setPrimaryConstituentDeviceSwitchingBehavior(isFrozen ? .locked : .auto, restrictedSwitchingBehaviorConditions: [])
            }
        }
    }

    /// Fewer pictures a second keep the phone cooler and the battery fuller. The paper lies still, so 15 are enough.
    func rest(_ isResting: Bool) {
        adjust { device in
            let pace = CMTime(value: 1, timescale: 15)
            let isPossible = device.activeFormat.videoSupportedFrameRateRanges.contains { $0.minFrameRate <= 15 && $0.maxFrameRate >= 15 }
            device.activeVideoMinFrameDuration = isResting && isPossible ? pace : .invalid
            device.activeVideoMaxFrameDuration = isResting && isPossible ? pace : .invalid
        }
    }

    private func adjust(_ change: (AVCaptureDevice) -> Void) {
        do {
            try device.lockForConfiguration()
            change(device)
            device.unlockForConfiguration()
        } catch {} // Another app holds the camera. The view stays as it was.
    }
}
