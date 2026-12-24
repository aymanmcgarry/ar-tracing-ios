import CoreGraphics
import simd
import Vision

/// Compares two camera frames of the same page and works out how the page moved between them.
enum Aligner {
    /// Below this the two frames were not really matched. Trials gave 0.93 and up when right, 0.76 and down when wrong.
    static let sureEnough = 0.88
    private static let width = 360

    /// In points of the frames given, counted from the top left. Nil when the match is not sure.
    static func change(from old: CGImage, to new: CGImage) async -> Similarity? {
        await Task.detached(priority: .userInitiated) {
            guard let before = light(of: old), let after = light(of: new), let match = PageMatch(old: before, new: after) else { return nil }
            var best = match.find()
            if (best?.likeness ?? 0) < sureEnough, let start = roughChange(from: old, to: new) {
                // A big move. Apple's own matching is rough, but good enough to start from.
                let second = match.find(from: start)
                if (second?.likeness ?? 0) > (best?.likeness ?? 0) { best = second }
            }
            guard let best, best.likeness >= sureEnough, (0.6...1.6).contains(best.change.scale), abs(best.change.angle) < 0.8,
                  best.change.shift(in: CGSize(width: before.width, height: before.height)) < 0.5 else { return nil }
            let zoom = Double(old.width) / Double(width)
            return Similarity(a: best.change.a, b: best.change.b, tx: best.change.tx * zoom, ty: best.change.ty * zoom)
        }.value
    }

    private static func light(of image: CGImage) -> PageMatch.Picture? {
        let height = Int((Double(image.height) * Double(width) / Double(image.width)).rounded())
        var bytes = [UInt8](repeating: 0, count: width * height)
        let drawn = bytes.withUnsafeMutableBytes { memory -> Bool in
            guard let canvas = CGContext(data: memory.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                         space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            canvas.interpolationQuality = .high
            canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? PageMatch.Picture(width: width, height: height, light: bytes.map { Float($0) / 255 }) : nil
    }

    private static func roughChange(from old: CGImage, to new: CGImage) -> Similarity? {
        let request = VNHomographicImageRegistrationRequest(targetedCGImage: old)
        guard (try? VNImageRequestHandler(cgImage: new).perform([request])) != nil, let warp = request.results?.first?.warpTransform else { return nil }
        let wide = Double(old.width), high = Double(old.height), shrink = Double(width) / wide
        // Vision counts from the bottom left.
        let from = [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)].map { CGPoint(x: $0.0 * wide, y: $0.1 * high) }
        let to = from.map { p -> CGPoint in
            let q = warp * simd_float3(Float(p.x), Float(high - p.y), 1)
            return CGPoint(x: Double(q.x / q.z), y: high - Double(q.y / q.z))
        }
        guard to.allSatisfy({ $0.x.isFinite && $0.y.isFinite }), var fit = Similarity.fitting(from, to: to) else { return nil }
        fit.tx *= shrink
        fit.ty *= shrink
        return fit
    }
}
