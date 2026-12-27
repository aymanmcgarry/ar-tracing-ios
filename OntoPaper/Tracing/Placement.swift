import CoreGraphics
import Foundation

/// Where the picture sits on the screen. Positions are parts of the screen, so they hold on any iPhone.
struct Placement: Codable, Equatable {
    var x = 0.5
    var y = 0.4
    /// 1 means it fits comfortably on the page.
    var scale = 1.0
    /// Radians, clockwise.
    var angle = 0.0

    static let scales = 0.15...6.0

    func center(in screen: CGSize) -> CGPoint { CGPoint(x: x * screen.width, y: y * screen.height) }

    /// Size on screen of a picture with these proportions.
    func size(of picture: CGSize, in screen: CGSize) -> CGSize {
        guard picture.width > 0, picture.height > 0 else { return .zero }
        let fit = min(screen.width * 0.8 / picture.width, screen.height * 0.42 / picture.height) * scale
        return CGSize(width: picture.width * fit, height: picture.height * fit)
    }

    /// Follows the paper: moves, turns and resizes by the same amount the paper did.
    func moved(by change: Similarity, in screen: CGSize) -> Placement {
        let to = change.apply(center(in: screen))
        return Placement(x: to.x / screen.width, y: to.y / screen.height,
                         scale: min(max(scale * change.scale, Self.scales.lowerBound), Self.scales.upperBound), angle: angle + change.angle)
    }
}

/// A move, a turn and a resize, all in one. Point p goes to (a·x − b·y + tx, b·x + a·y + ty).
struct Similarity: Equatable {
    var a = 1.0, b = 0.0, tx = 0.0, ty = 0.0

    var scale: Double { (a * a + b * b).squareRoot() }
    var angle: Double { atan2(b, a) }

    func apply(_ p: CGPoint) -> CGPoint {
        CGPoint(x: a * p.x - b * p.y + tx, y: b * p.x + a * p.y + ty)
    }

    /// The best single move, turn and resize that takes `from` to `to`.
    static func fitting(_ from: [CGPoint], to: [CGPoint]) -> Similarity? {
        guard from.count == to.count, from.count > 1 else { return nil }
        let n = Double(from.count)
        let fx = from.reduce(0) { $0 + $1.x } / n, fy = from.reduce(0) { $0 + $1.y } / n
        let gx = to.reduce(0) { $0 + $1.x } / n, gy = to.reduce(0) { $0 + $1.y } / n
        var straight = 0.0, crossed = 0.0, spread = 0.0
        for (p, q) in zip(from, to) {
            let px = p.x - fx, py = p.y - fy, qx = q.x - gx, qy = q.y - gy
            straight += px * qx + py * qy
            crossed += px * qy - py * qx
            spread += px * px + py * py
        }
        guard spread > 1e-9 else { return nil }
        let a = straight / spread, b = crossed / spread
        return Similarity(a: a, b: b, tx: gx - a * fx + b * fy, ty: gy - b * fx - a * fy)
    }

    /// The same change, seen on a screen that shows the camera frame enlarged to fill it.
    func onScreen(_ screen: CGSize, frame: CGSize) -> Similarity {
        let zoom = max(screen.width / frame.width, screen.height / frame.height)
        let ox = (screen.width - frame.width * zoom) / 2, oy = (screen.height - frame.height * zoom) / 2
        return Similarity(a: a, b: b, tx: zoom * tx + ox - a * ox + b * oy, ty: zoom * ty + oy - b * ox - a * oy)
    }

    /// How far the middle of the picture moves, as a part of its width.
    func shift(in size: CGSize) -> Double {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2), to = apply(middle)
        return hypot(to.x - middle.x, to.y - middle.y) / size.width
    }

    /// Less than this is no more than the camera's own trembling. On a letter page it is about 2 millimeters.
    func isNoticeable(in size: CGSize) -> Bool { shift(in: size) > 0.008 || abs(angle) > 0.008 }
}
