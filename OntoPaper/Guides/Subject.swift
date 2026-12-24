import CoreImage
import Vision

/// Finds the person, pet or thing in a photo and lifts it out. Runs on the phone.
enum Subject {
    static func cutOut(of photo: CGImage) async -> CGImage? {
        await Task.detached(priority: .userInitiated) {
            let request = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(cgImage: photo)
            guard (try? handler.perform([request])) != nil, let found = request.results?.first, !found.allInstances.isEmpty,
                  let pixels = try? found.generateMaskedImage(ofInstances: found.allInstances, from: handler, croppedToInstancesExtent: true)
            else { return nil }
            let picture = CIImage(cvPixelBuffer: pixels)
            // A sliver of the photo is more likely a mistake than a subject.
            let share = picture.extent.width * picture.extent.height / CGFloat(photo.width * photo.height)
            guard share > 0.02 else { return nil }
            return CIContext().createCGImage(picture, from: picture.extent)
        }.value
    }

    /// Finds the sheet of paper and shows it straight on. Gives back the photo as it is when it can't.
    static func page(in photo: CGImage) async -> CGImage {
        await Task.detached(priority: .userInitiated) {
            let document = VNDetectDocumentSegmentationRequest(), shape = VNDetectRectanglesRequest()
            shape.minimumSize = 0.4
            shape.minimumAspectRatio = 0.5
            let handler = VNImageRequestHandler(cgImage: photo)
            try? handler.perform([document])
            try? handler.perform([shape])
            guard let page = [document.results?.first { $0.confidence > 0.85 }, shape.results?.first].lazy.compactMap({ $0 }).first else { return photo }
            let size = CGSize(width: photo.width, height: photo.height)
            func point(_ p: CGPoint) -> CIVector { CIVector(x: p.x * size.width, y: p.y * size.height) }
            let box = page.boundingBox
            guard box.width * box.height > 0.3 else { return photo }
            let flat = CIImage(cgImage: photo).applyingFilter("CIPerspectiveCorrection", parameters: [
                "inputTopLeft": point(page.topLeft), "inputTopRight": point(page.topRight),
                "inputBottomLeft": point(page.bottomLeft), "inputBottomRight": point(page.bottomRight),
            ])
            return CIContext().createCGImage(flat, from: flat.extent) ?? photo
        }.value
    }
}
