import CoreGraphics
import simd
import Vision

/// Compares two camera pictures of the same page and works out how the page moved between them.
enum Aligner {
    /// Points are in picture pixels, counted from the top left. Nil when the two don't clearly match.
    static func change(from old: CGImage, to new: CGImage) async -> Similarity? {
        await Task.detached(priority: .userInitiated) {
            let request = VNHomographicImageRegistrationRequest(targetedCGImage: old)
            guard (try? VNImageRequestHandler(cgImage: new).perform([request])) != nil,
                  let result = request.results?.first else { return nil }
            return similarity(from: result.warpTransform, width: Double(new.width), height: Double(new.height))
        }.value
    }

    static func similarity(from warp: simd_float3x3, width: Double, height: Double) -> Similarity? {
        // Vision counts from the bottom left.
        func move(_ p: CGPoint) -> CGPoint? {
            let to = warp * simd_float3(Float(p.x), Float(height - p.y), 1)
            guard abs(to.z) > 1e-6 else { return nil }
            return CGPoint(x: Double(to.x / to.z), y: height - Double(to.y / to.z))
        }
        let from = [(0.2, 0.2), (0.8, 0.2), (0.2, 0.8), (0.8, 0.8), (0.5, 0.5)].map { CGPoint(x: $0.0 * width, y: $0.1 * height) }
        let to = from.compactMap(move)
        guard let fit = Similarity.fitting(from, to: to) else { return nil }
        // If the points don't agree with one simple move, the match is a guess.
        let error = zip(from, to).map { p, q in
            let r = fit.apply(p)
            return hypot(r.x - q.x, r.y - q.y)
        }.max() ?? 0
        guard error < width * 0.04, (0.6...1.6).contains(fit.scale), abs(fit.angle) < 0.8,
              fit.shift(in: CGSize(width: width, height: height)) < 0.5 else { return nil }
        return fit
    }
}
