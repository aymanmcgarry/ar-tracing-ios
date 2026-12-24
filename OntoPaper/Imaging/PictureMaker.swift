import CoreGraphics
import UIKit

/// What is laid over the paper. Lines and shading are see-through stencils that take the guide color.
struct Guide: Equatable {
    let image: UIImage
    let isStencil: Bool
    var size: CGSize { image.size }
}

/// Makes guides one at a time, away from the screen, so sliders stay smooth.
actor PictureMaker {
    static let shared = PictureMaker()
    static let edge = 1200

    private var prepared: (image: CGImage, art: LineArt)?

    func guide(from image: CGImage, look: Look) -> Guide? {
        if Task.isCancelled { return nil }
        if look.style == .photo { return Guide(image: UIImage(cgImage: image), isStencil: false) }
        guard let art = art(for: image) else { return nil }
        let ink = look.style == .lines ? art.lines(detail: look.detail) : art.shading(detail: look.detail)
        return Self.stencil(ink, width: art.width, height: art.height).map { Guide(image: $0, isStencil: true) }
    }

    private func art(for image: CGImage) -> LineArt? {
        if let prepared, prepared.image === image { return prepared.art }
        guard let made = Self.read(image) else { return nil }
        prepared = (image, made)
        return made
    }

    /// Reads brightness and see-through parts out of a picture.
    static func read(_ image: CGImage) -> LineArt? {
        let shrink = min(1, Double(edge) / Double(max(image.width, image.height)))
        let width = max(1, Int(Double(image.width) * shrink)), height = max(1, Int(Double(image.height) * shrink))
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { memory -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let canvas = CGContext(data: memory.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                         space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            canvas.interpolationQuality = .high
            canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        var gray = [Float](repeating: 1, count: width * height), subject = gray
        for i in gray.indices {
            let red = Float(bytes[i * 4]), green = Float(bytes[i * 4 + 1]), blue = Float(bytes[i * 4 + 2]), clear = Float(bytes[i * 4 + 3])
            subject[i] = clear / 255
            gray[i] = clear > 0 ? min((0.299 * red + 0.587 * green + 0.114 * blue) / clear, 1) : 1
        }
        return LineArt(width: width, height: height, gray: gray, subject: subject)
    }

    static func stencil(_ ink: [UInt8], width: Int, height: Int) -> UIImage? {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for i in ink.indices { bytes[i * 4 + 3] = ink[i] }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let data = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data,
                                  decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: image).withRenderingMode(.alwaysTemplate)
    }
}
