#if targetEnvironment(simulator)
import CoreImage
import SwiftUI

/// The iPhone simulator has no camera, so it shows a picture of paper. None of this is in the app people download.
@MainActor
@Observable
final class PretendPaper {
    private(set) var picture = ProcessInfo.processInfo.environment["DEMO_PAPER"].flatMap { PictureLoader.image(at: URL(filePath: $0)) }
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

    private static func frame(of picture: CGImage) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let wish = [kCVPixelBufferIOSurfacePropertiesKey: [String: String]()] as CFDictionary
        CVPixelBufferCreate(kCFAllocatorDefault, picture.width / 2 * 2, picture.height / 2 * 2, kCVPixelFormatType_32BGRA, wish, &buffer)
        if let buffer { CIContext().render(CIImage(cgImage: picture), to: buffer) }
        return buffer
    }
}
#endif
