import Photos

/// Puts the finished page, and its time-lapse, into the Photos app in one go.
/// The app only has leave to add. It can't see what else is there.
struct DrawingSaver {
    enum Problem: Error { case notAllowed }

    let page: Data
    let film: URL?

    func save() async throws {
        let leave = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        if [.denied, .restricted].contains(leave) { throw Problem.notAllowed }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: page, options: nil)
            if let film { PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: film) }
        }
    }
}
