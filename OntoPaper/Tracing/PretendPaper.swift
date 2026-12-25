#if targetEnvironment(simulator)
import CoreImage
import SwiftUI

/// The iPhone simulator has no camera, so it shows a picture of paper. None of this is in the app people download.
@MainActor
@Observable
final class PretendPaper {
    private(set) var picture = ProcessInfo.processInfo.environment["DEMO_PAPER"].flatMap { PictureLoader.image(at: URL(filePath: $0)) }
    /// The same sheet with a drawing on it, for the photo at the end.
    var drawn: CGImage? { ProcessInfo.processInfo.environment["DEMO_DRAWN"].flatMap { PictureLoader.image(at: URL(filePath: $0)) } ?? picture }
    @ObservationIgnored private var beat: Task<Void, Never>?

    func begin(into tap: FrameTap) -> PaperCamera.Status {
        if Facts.isTest("-cameraRefused") { return .forbidden }
        guard picture != nil else { return .broken("No sample paper was given.") }
        beat?.cancel()
        beat = Task { [weak self] in
            var shown: CGImage?, frame: CVPixelBuffer?
            while !Task.isCancelled, let picture = self?.picture {
                if shown !== picture { (shown, frame) = (picture, Self.frame(of: picture)) }
                if let frame { tap.line.async { tap.take(frame) } }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        return .live
    }

    func end() { beat?.cancel() }

    /// Moves the paper, as if someone had knocked the phone.
    func nudge() {
        guard let picture else { return }
        let whole = CIImage(cgImage: picture), middle = CGPoint(x: whole.extent.midX, y: whole.extent.midY)
        let knock = CGAffineTransform(translationX: middle.x + 34, y: middle.y - 22).rotated(by: -0.03).scaledBy(x: 1.22, y: 1.22)
            .translatedBy(x: -middle.x, y: -middle.y)
        self.picture = CIContext().createCGImage(whole.transformed(by: knock), from: whole.extent)
    }

    /// A hand comes in from the lower right, draws for a while and leaves again, over and over.
    func draw() {
        Task { [weak self] in
            guard let empty = self?.picture else { return }
            try? await Task.sleep(for: .seconds(3))
            while self?.beat?.isCancelled == false {
                for step in 0..<30 {
                    self?.picture = Self.hand(over: empty, at: step)
                    try? await Task.sleep(for: .milliseconds(200))
                }
                self?.picture = empty
                try? await Task.sleep(for: .seconds(6))
            }
        }
    }

    private static func hand(over paper: CGImage, at step: Int) -> CGImage {
        let size = CGSize(width: paper.width, height: paper.height), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { canvas in
            UIImage(cgImage: paper).draw(at: .zero)
            let tip = CGPoint(x: size.width * (0.45 + 0.03 * sin(Double(step))), y: size.height * (0.4 + 0.02 * cos(Double(step) * 1.7)))
            let arm = UIBezierPath()
            arm.move(to: tip)
            arm.addLine(to: CGPoint(x: size.width * 0.75, y: size.height * 0.5))
            arm.addLine(to: CGPoint(x: size.width * 1.1, y: size.height * 0.85))
            (arm.lineWidth, arm.lineCapStyle, arm.lineJoinStyle) = (size.width * 0.16, .round, .round)
            UIColor(red: 0.8, green: 0.6, blue: 0.48, alpha: 1).setStroke()
            arm.stroke()
        }.cgImage ?? paper
    }

    private static func frame(of picture: CGImage) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let wish = [kCVPixelBufferIOSurfacePropertiesKey: [String: String]()] as CFDictionary
        CVPixelBufferCreate(kCFAllocatorDefault, picture.width / 2 * 2, picture.height / 2 * 2, kCVPixelFormatType_32BGRA, wish, &buffer)
        if let buffer { CIContext().render(CIImage(cgImage: picture), to: buffer) }
        return buffer
    }
}
#endif
