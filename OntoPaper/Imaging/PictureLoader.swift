import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import UIKit

/// Reads pictures from files or photo data, upright and no larger than needed.
enum PictureLoader {
    static let workingEdge = 1600

    static func image(at file: URL, edge: Int = workingEdge) -> CGImage? {
        CGImageSourceCreateWithURL(file as CFURL, nil).flatMap { image(from: $0, edge: edge) }
    }

    static func image(from data: Data, edge: Int = workingEdge) -> CGImage? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap { image(from: $0, edge: edge) }
    }

    private static func image(from source: CGImageSource, edge: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: edge,
        ] as CFDictionary)
    }

    /// The same photo always gives the same mark. The photo itself can't be read back from it.
    static func fingerprint(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: Small pictures for the grid

    private static let shelf = NSCache<NSString, UIImage>()

    static func thumbnail(of picture: Picture) async -> UIImage? {
        if let ready = shelf.object(forKey: picture.id as NSString) { return ready }
        let file = picture.file
        let made = await Task.detached(priority: .userInitiated) { image(at: file, edge: 520).map { UIImage(cgImage: $0) } }.value
        if let made { shelf.setObject(made, forKey: picture.id as NSString) }
        return made
    }
}
