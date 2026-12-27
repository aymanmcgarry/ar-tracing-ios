@preconcurrency import AVFoundation
import SwiftUI

/// The live view of the paper, as the screens see it.
@MainActor
@Observable
final class PaperCamera {
    enum Status: Equatable { case off, live, forbidden, broken(String) }

    private(set) var status = Status.off
    private(set) var isWide = false
    private(set) var isLampOn = false
    private(set) var isDim = false
    private(set) var hasLamp = true
    private(set) var seesWider = false

    /// Focus and light are held, so the paper looks the same for the whole drawing.
    @ObservationIgnored private(set) var isFrozen = false
    @ObservationIgnored private(set) var isWatchingHand = false
    @ObservationIgnored let feed = AVCaptureSession()
    @ObservationIgnored private let stills = AVCapturePhotoOutput()
    @ObservationIgnored private let tap = FrameTap()
    @ObservationIgnored private var lens: Lens?
    @ObservationIgnored private var trouble: NSObjectProtocol?
    @ObservationIgnored private var strain: [NSObjectProtocol] = []
    #if targetEnvironment(simulator)
    let pretend = PretendPaper()
    #endif

    init() {
        tap.onGlance = { [weak self] dim in Task { @MainActor in if self?.isDim != dim { self?.isDim = dim } } }
        trouble = NotificationCenter.default.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: feed, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.status = .broken(String(localized: "Something interrupted the camera.")) }
        }
        strain = [ProcessInfo.thermalStateDidChangeNotification, .NSProcessInfoPowerStateDidChange].map { news in
            NotificationCenter.default.addObserver(forName: news, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.savePower() } }
        }
    }

    /// Someone may draw for an hour, on a warm phone or in Low Power Mode.
    nonisolated static func shouldRest(heat: ProcessInfo.ThermalState, isLowOnPower: Bool) -> Bool { isLowOnPower || heat == .serious || heat == .critical }

    private func savePower() {
        let now = ProcessInfo.processInfo, isResting = Self.shouldRest(heat: now.thermalState, isLowOnPower: now.isLowPowerModeEnabled)
        tap.line.async { [lens] in lens?.rest(isResting) }
    }

    /// Asks the first time. Later it only looks up the answer.
    static func mayLook() async -> Bool {
        #if targetEnvironment(simulator)
        !Facts.isTest("-cameraRefused")
        #else
        await AVCaptureDevice.requestAccess(for: .video)
        #endif
    }

    func turnOn() async {
        #if targetEnvironment(simulator)
        status = pretend.begin(into: tap)
        #else
        guard await Self.mayLook() else { status = .forbidden; return }
        if lens == nil {
            guard let found = Lens.best(), connect(found) else {
                status = .broken(String(localized: "The camera can’t be used right now. Another app may be using it."))
                return
            }
            lens = found
            tap.lens = found
            (hasLamp, seesWider) = (found.hasLamp, found.seesWider)
            found.show(wide: false)
        }
        // Starting takes a moment, so it must not hold up the screen.
        await onLine { [feed] in feed.startRunning() }
        savePower()
        status = feed.isRunning ? .live : .broken(String(localized: "The camera didn’t start. Close other camera apps and try again."))
        #endif
    }

    func turnOff() {
        #if targetEnvironment(simulator)
        pretend.end()
        #endif
        tap.dryUp()
        tap.line.async { [feed] in feed.stopRunning() }
        (isLampOn, isDim) = (false, false)
        if status == .live { status = .off }
    }

    private func connect(_ lens: Lens) -> Bool {
        guard let input = try? AVCaptureDeviceInput(device: lens.device) else { return false }
        let live = AVCaptureVideoDataOutput()
        live.videoSettings = [String(kCVPixelBufferPixelFormatTypeKey): kCVPixelFormatType_32BGRA]
        live.setSampleBufferDelegate(tap, queue: tap.line)
        feed.beginConfiguration()
        defer { feed.commitConfiguration() }
        feed.sessionPreset = .photo
        guard feed.canAddInput(input) else { return false }
        feed.addInput(input)
        for output in [stills, live] as [AVCaptureOutput] {
            guard feed.canAddOutput(output) else { feed.removeInput(input); return false }
            feed.addOutput(output)
            // Upright, like the screen.
            if let link = output.connection(with: .video), link.isVideoRotationAngleSupported(90) { link.videoRotationAngle = 90 }
        }
        return true
    }

    private func onLine(_ work: @escaping @Sendable () -> Void) async {
        await withCheckedContinuation { done in tap.line.async { work(); done.resume() } }
    }

    // MARK: While tracing

    func freeze(_ isFrozen: Bool) {
        self.isFrozen = isFrozen
        tap.line.async { [lens] in lens?.freeze(isFrozen) }
    }

    func switchView() {
        isWide.toggle()
        lens?.show(wide: isWide)
    }

    func switchLamp() {
        isLampOn.toggle()
        lens?.lamp(on: isLampOn)
    }

    /// A small copy of what the camera sees now. Nil while it is off.
    func glimpse() async -> CGImage? { status == .live ? await tap.next() : nil }

    /// Tells when the drawing hand leaves the paper and when it is back.
    func watchHand(_ news: (@MainActor @Sendable (HandWatcher.News) -> Void)?) {
        isWatchingHand = news != nil
        guard let news else { return tap.watchHand(nil) }
        tap.watchHand { what in Task { @MainActor in news(what) } }
    }

    func film(with film: TimeLapse) { tap.roll(film) }

    /// Ends this stretch of the time-lapse and waits until the file is complete.
    func stopFilming() async -> URL? { await tap.cut() }

    /// The whole page, as sharp as the camera can.
    func photographPage() async -> CGImage? {
        #if targetEnvironment(simulator)
        return pretend.drawn
        #else
        return status == .live ? await Snapshot.take(with: stills) : nil
        #endif
    }
}
