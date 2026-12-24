import AVFoundation
import CoreImage
import Observation
import UIKit

/// Runs the phone's camera: the live picture, single frames, the time-lapse and the light.
/// Everything that touches the capture session happens on `queue`.
@Observable
final class CameraController: NSObject, @unchecked Sendable {
    enum State: Equatable { case idle, running, refused, failed(String) }

    struct NotReady: LocalizedError {
        var errorDescription: String? { "The camera isn’t ready yet. Try again in a moment." }
    }

    private(set) var state: State = .idle
    private(set) var hasLight = true
    private(set) var isLightOn = false
    /// True on iPhones that can also show a wider view.
    private(set) var canGoWider = false
    private(set) var isWide = false
    private(set) var isDark = false
    /// Size of one camera frame, needed to match frames to the screen.
    private(set) var frameSize = CGSize(width: 1080, height: 1440)

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let queue = DispatchQueue(label: "camera")
    @ObservationIgnored private let photoOutput = AVCapturePhotoOutput()
    @ObservationIgnored private let videoOutput = AVCaptureVideoDataOutput()
    @ObservationIgnored private var device: AVCaptureDevice?
    @ObservationIgnored private var isBuilt = false

    // Used on `queue` only.
    @ObservationIgnored private var recorder: TimeLapse?
    @ObservationIgnored private var frameCount = 0
    @ObservationIgnored private var waitingForFrame: [CheckedContinuation<CGImage?, Never>] = []
    @ObservationIgnored private var waitingForPhoto: CheckedContinuation<CGImage, Error>?
    @ObservationIgnored private let painter = CIContext(options: [.cacheIntermediates: false])

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(sessionFailed), name: AVCaptureSession.runtimeErrorNotification, object: session)
    }

    // MARK: Start and stop

    @MainActor
    func start() async {
        #if targetEnvironment(simulator)
        startDemo()
        #else
        guard await Self.isAllowed() else { state = .refused; return }
        let failure: Error? = await withCheckedContinuation { done in
            queue.async {
                do {
                    if !self.isBuilt { try self.build() }
                    if !self.session.isRunning { self.session.startRunning() }
                    done.resume(returning: nil)
                } catch { done.resume(returning: error) }
            }
        }
        state = failure == nil ? .running : .failed("The camera couldn’t start. Close other camera apps and try again.")
        #endif
    }

    @MainActor
    func stop() {
        #if targetEnvironment(simulator)
        demoTimer?.invalidate()
        demoTimer = nil
        #endif
        queue.async {
            self.waitingForFrame.forEach { $0.resume(returning: nil) }
            self.waitingForFrame = []
            if self.session.isRunning { self.session.stopRunning() }
        }
        isLightOn = false
        isDark = false
        if state == .running { state = .idle }
    }

    /// Asks once. After that it only reads the answer.
    static func isAllowed() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }

    private func build() throws {
        // The combined cameras can switch to the one that focuses up close.
        let kinds: [AVCaptureDevice.DeviceType] = [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera]
        guard let device = kinds.lazy.compactMap({ AVCaptureDevice.default($0, for: .video, position: .back) }).first else { throw NotReady() }
        let input = try AVCaptureDeviceInput(device: device)
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        guard session.canAddInput(input), session.canAddOutput(photoOutput), session.canAddOutput(videoOutput) else { throw NotReady() }
        session.addInput(input)
        session.addOutput(photoOutput)
        photoOutput.maxPhotoQualityPrioritization = .quality
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        videoOutput.setSampleBufferDelegate(self, queue: queue)
        session.addOutput(videoOutput)
        for connection in [videoOutput.connection(with: .video), photoOutput.connection(with: .video)] {
            if let connection, connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
        }
        self.device = device
        isBuilt = true
        let light = device.hasTorch, wider = Self.normalZoom(of: device) > 1
        change { device in device.videoZoomFactor = Self.normalZoom(of: device) }
        DispatchQueue.main.async { (self.hasLight, self.canGoWider) = (light, wider) }
    }

    /// On combined cameras, 1 is the wide view, so the usual view starts at the first switch.
    private static func normalZoom(of device: AVCaptureDevice) -> CGFloat {
        CGFloat(truncating: device.virtualDeviceSwitchOverVideoZoomFactors.first ?? 1)
    }

    private func change(_ edit: (AVCaptureDevice) -> Void) {
        guard let device, (try? device.lockForConfiguration()) != nil else { return }
        edit(device)
        device.unlockForConfiguration()
    }

    // MARK: Controls

    /// Holds focus and lens while tracing. Otherwise the picture would jump each time the hand comes in.
    func hold(_ isHeld: Bool) {
        queue.async {
            self.change { device in
                if isHeld {
                    if device.isFocusModeSupported(.locked) { device.focusMode = .locked }
                } else {
                    if device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
                    if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
                }
                if device.activePrimaryConstituentDeviceSwitchingBehavior != .unsupported {
                    device.setPrimaryConstituentDeviceSwitchingBehavior(isHeld ? .locked : .auto, restrictedSwitchingBehaviorConditions: [])
                }
            }
        }
    }

    @MainActor
    func toggleWide() {
        isWide.toggle()
        let wide = isWide
        queue.async { self.change { $0.videoZoomFactor = wide ? 1 : Self.normalZoom(of: $0) } }
    }

    @MainActor
    func toggleLight() {
        isLightOn.toggle()
        let on = isLightOn
        queue.async { self.change { if $0.hasTorch, $0.isTorchAvailable { $0.torchMode = on ? .on : .off } } }
    }

    // MARK: Pictures

    /// The next live frame, as a small picture for comparing.
    func frame() async -> CGImage? {
        await withCheckedContinuation { done in
            queue.async {
                #if !targetEnvironment(simulator)
                guard self.session.isRunning else { done.resume(returning: nil); return }
                #endif
                self.waitingForFrame.append(done)
            }
        }
    }

    /// A full-size photo of the page.
    func photo() async throws -> CGImage {
        #if targetEnvironment(simulator)
        guard let demoPicture else { throw NotReady() }
        return demoPicture
        #else
        return try await withCheckedThrowingContinuation { done in
            queue.async {
                guard self.session.isRunning, self.waitingForPhoto == nil else { done.resume(throwing: NotReady()); return }
                self.waitingForPhoto = done
                let settings = AVCapturePhotoSettings()
                settings.flashMode = .off
                settings.photoQualityPrioritization = .balanced
                self.photoOutput.capturePhoto(with: settings, delegate: self)
            }
        }
        #endif
    }

    func record(with recorder: TimeLapse?) {
        queue.async { self.recorder = recorder }
    }

    /// Ends the current stretch of time-lapse and waits until its file is complete.
    func finishRecording() async -> URL? {
        let last: TimeLapse? = await withCheckedContinuation { done in
            queue.async {
                done.resume(returning: self.recorder)
                self.recorder = nil
            }
        }
        return await last?.finish()
    }

    private func handle(_ pixels: CVPixelBuffer) {
        frameCount &+= 1
        recorder?.add(pixels)
        if !waitingForFrame.isEmpty {
            let picture = CIImage(cvPixelBuffer: pixels), shrink = 720 / picture.extent.width
            let small = picture.transformed(by: CGAffineTransform(scaleX: shrink, y: shrink))
            let made = painter.createCGImage(small, from: small.extent.integral)
            waitingForFrame.forEach { $0.resume(returning: made) }
            waitingForFrame = []
        }
        if frameCount % 30 == 1 {
            let size = CGSize(width: CVPixelBufferGetWidth(pixels), height: CVPixelBufferGetHeight(pixels))
            let dark = device.map { $0.iso > $0.activeFormat.maxISO * 0.7 } ?? false
            DispatchQueue.main.async {
                if self.frameSize != size { self.frameSize = size }
                if self.isDark != dark { self.isDark = dark }
            }
        }
    }

    @objc private func sessionFailed() {
        DispatchQueue.main.async { self.state = .failed("The camera stopped. Tap to start it again.") }
    }

    // MARK: Simulator

    #if targetEnvironment(simulator)
    /// The iPhone simulator has no camera, so it shows a picture of paper instead.
    /// None of this is in the real app.
    @ObservationIgnored private var demoTimer: Timer?
    private(set) var demoPicture: CGImage? =
        ProcessInfo.processInfo.environment["DEMO_PAPER"].flatMap { PictureLoader.image(at: URL(filePath: $0)) }

    @MainActor
    private func startDemo() {
        if ProcessInfo.processInfo.arguments.contains("-cameraRefused") { state = .refused; return }
        guard let picture = demoPicture, let pixels = Self.pixels(from: picture) else {
            state = .failed("No sample picture was given.")
            return
        }
        state = .running
        demoTimer?.invalidate()
        demoTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.queue.async { self.handle(pixels) }
        }
    }

    /// Moves the sample paper, as if someone had knocked the phone.
    @MainActor
    func nudgeDemo() {
        guard let old = demoPicture else { return }
        let size = CGSize(width: old.width, height: old.height), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        demoPicture = UIGraphicsImageRenderer(size: size, format: format).image { canvas in
            canvas.cgContext.translateBy(x: size.width / 2 + 34, y: size.height / 2 + 22)
            canvas.cgContext.rotate(by: 0.03)
            UIImage(cgImage: old).draw(in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height).insetBy(dx: -90, dy: -90 * size.height / size.width))
        }.cgImage
        startDemo()
    }

    private static func pixels(from picture: CGImage) -> CVPixelBuffer? {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, picture.width & ~1, picture.height & ~1, kCVPixelFormatType_32BGRA,
                            [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &made)
        if let made { CIContext().render(CIImage(cgImage: picture), to: made) }
        return made
    }
    #endif
}

extension CameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if let pixels = CMSampleBufferGetImageBuffer(buffer) { handle(pixels) }
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let picture = error == nil ? photo.fileDataRepresentation().flatMap { PictureLoader.image(from: $0, edge: 4032) } : nil
        queue.async {
            let waiting = self.waitingForPhoto
            self.waitingForPhoto = nil
            if let picture { waiting?.resume(returning: picture) } else { waiting?.resume(throwing: error ?? NotReady()) }
        }
    }
}
