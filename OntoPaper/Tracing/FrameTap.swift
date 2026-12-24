import AVFoundation
import CoreImage

/// Receives every live frame. Hands one out when asked, feeds the time-lapse, and keeps an eye on the light.
/// Its values are only touched on `line`.
final class FrameTap: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    static let handoutWidth = 720.0

    let line = DispatchQueue(label: "paper.frames", qos: .userInitiated)
    var lens: Lens?
    /// Called about once a second with whether the paper is badly lit.
    var onGlance: (@Sendable (Bool) -> Void)?
    private var film: TimeLapse?
    private var hand: HandWatcher?
    private var onHand: (@Sendable (HandWatcher.News) -> Void)?
    private var untilLook = 0
    private var requests: [(CGImage?) -> Void] = []
    private var untilGlance = 0
    private let painter = CIContext(options: [.cacheIntermediates: false])

    func captureOutput(_: AVCaptureOutput, didOutput sample: CMSampleBuffer, from _: AVCaptureConnection) {
        if let frame = sample.imageBuffer { take(frame) }
    }

    func take(_ frame: CVPixelBuffer) {
        film?.add(frame)
        answer(with: frame)
        lookForHand(in: frame)
        untilGlance -= 1
        guard untilGlance < 0 else { return }
        untilGlance = 30
        onGlance?(lens?.isStraining ?? false)
    }

    private func lookForHand(in frame: CVPixelBuffer) {
        guard hand != nil else { return }
        untilLook -= 1
        guard untilLook < 0, let cells = HandWatcher.cells(of: frame) else { return }
        untilLook = HandWatcher.every - 1
        if let news = hand?.look(at: cells) { onHand?(news) }
    }

    private func answer(with frame: CVPixelBuffer?) {
        guard !requests.isEmpty else { return }
        let picture = frame.flatMap { frame -> CGImage? in
            let whole = CIImage(cvPixelBuffer: frame), zoom = Self.handoutWidth / whole.extent.width
            let small = whole.transformed(by: .init(scaleX: zoom, y: zoom))
            return painter.createCGImage(small, from: small.extent.integral)
        }
        let waiting = requests
        requests = []
        for reply in waiting { reply(picture) }
    }

    // MARK: Called from anywhere

    func next() async -> CGImage? {
        await withCheckedContinuation { reply in line.async { self.requests.append { reply.resume(returning: $0) } } }
    }

    /// No more frames will come. Whoever still waits gets nothing.
    func dryUp() { line.async { self.answer(with: nil) } }

    func roll(_ film: TimeLapse) { line.async { self.film = film } }

    /// Starts from an empty paper every time. Nil stops it.
    func watchHand(_ news: (@Sendable (HandWatcher.News) -> Void)?) {
        line.async { (self.onHand, self.hand, self.untilLook) = (news, news == nil ? nil : HandWatcher(), 0) }
    }

    func cut() async -> URL? {
        let done: TimeLapse? = await withCheckedContinuation { reply in
            line.async { reply.resume(returning: self.film); self.film = nil }
        }
        return await done?.finish()
    }
}

/// Takes one full photo, then goes away.
final class Snapshot: NSObject, AVCapturePhotoCaptureDelegate {
    private let reply: CheckedContinuation<CGImage?, Never>
    private var isAnswered = false
    /// The camera doesn't hold on to this, so it holds on to itself until the photo is done.
    private var myself: Snapshot?

    private init(_ reply: CheckedContinuation<CGImage?, Never>) {
        self.reply = reply
        super.init()
        myself = self
    }

    static func take(with output: AVCapturePhotoOutput) async -> CGImage? {
        await withCheckedContinuation { reply in
            let wish = AVCapturePhotoSettings()
            wish.photoQualityPrioritization = .balanced
            output.capturePhoto(with: wish, delegate: Snapshot(reply))
        }
    }

    func photoOutput(_: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard !isAnswered, error == nil, let data = photo.fileDataRepresentation() else { return }
        isAnswered = true
        reply.resume(returning: PictureLoader.image(from: data, edge: 4032))
    }

    func photoOutput(_: AVCapturePhotoOutput, didFinishCaptureFor _: AVCaptureResolvedPhotoSettings, error _: Error?) {
        if !isAnswered { reply.resume(returning: nil) }
        myself = nil
    }
}
