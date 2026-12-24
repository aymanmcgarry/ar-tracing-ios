import AVFoundation
import SwiftUI

/// The live camera picture, filling the screen.
struct CameraPicture: View {
    let camera: CameraController

    var body: some View {
        #if targetEnvironment(simulator)
        GeometryReader { space in
            if let picture = camera.demoPicture {
                Image(uiImage: UIImage(cgImage: picture)).resizable().scaledToFill().frame(width: space.size.width, height: space.size.height).clipped()
            }
        }
        #else
        Preview(session: camera.session)
        #endif
    }

    private struct Preview: UIViewRepresentable {
        let session: AVCaptureSession

        final class Screen: UIView {
            override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
            var preview: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
        }

        func makeUIView(context: Context) -> Screen {
            let screen = Screen()
            screen.preview?.session = session
            screen.preview?.videoGravity = .resizeAspectFill
            return screen
        }

        func updateUIView(_ screen: Screen, context: Context) {}
    }
}
