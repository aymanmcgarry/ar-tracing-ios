import AVFoundation
import SwiftUI

/// The live paper, filling whatever room it gets.
struct PaperView: View {
    let camera: PaperCamera

    var body: some View {
        #if targetEnvironment(simulator)
        if let picture = camera.pretend.picture {
            Color.clear.overlay { Image(decorative: picture, scale: 1).resizable().scaledToFill() }.clipped()
        }
        #else
        Window(feed: camera.feed)
        #endif
    }
}

private struct Window: UIViewRepresentable {
    let feed: AVCaptureSession

    final class Glass: UIView {
        let live = AVCaptureVideoPreviewLayer()
        override func layoutSubviews() {
            super.layoutSubviews()
            live.frame = bounds
        }
    }

    func makeUIView(context _: Context) -> Glass {
        let glass = Glass()
        glass.live.videoGravity = .resizeAspectFill
        glass.live.session = feed
        glass.layer.addSublayer(glass.live)
        return glass
    }

    func updateUIView(_: Glass, context _: Context) {}
}
