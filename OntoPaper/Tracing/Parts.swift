import CoreGraphics
import Foundation

/// The guide in six parts with about as much to draw in each. They come from top to bottom, and in every row from
/// the side away from the drawing hand, so the hand rests on paper that is still empty.
struct Parts: Equatable {
    enum Hand { case left, right }

    /// Parts of the upright box around the picture on screen, from 0 to 1. Together they cover all of it.
    let windows: [CGRect]
    private(set) var index = 0

    var count: Int { windows.count }
    var number: Int { index + 1 }
    var window: CGRect { windows[index] }
    var isFirst: Bool { index == 0 }
    var isLast: Bool { index == count - 1 }

    /// `marks` are the points with something to draw, inside that same box. Nil when there is nothing to draw.
    init?(marks: [CGPoint], isTall: Bool, hand: Hand) {
        guard !marks.isEmpty else { return nil }
        let rows = isTall ? 3 : 2, columns = 6 / rows
        var made: [CGRect] = []
        let tops = Self.cuts(marks.map { Double($0.y) }, into: rows)
        for row in 0..<rows {
            let inRow = marks.filter { $0.y >= tops[row] && $0.y <= tops[row + 1] }
            let sides = Self.cuts(inRow.map { Double($0.x) }, into: columns)
            for column in hand == .right ? Array(0..<columns) : (0..<columns).reversed() {
                made.append(CGRect(x: sides[column], y: tops[row], width: sides[column + 1] - sides[column], height: tops[row + 1] - tops[row]))
            }
        }
        windows = made
    }

    mutating func next() { index = min(index + 1, count - 1) }
    mutating func back() { index = max(index - 1, 0) }

    /// Where the window is on screen now, also after the picture was lined up again.
    func frame(for placement: Placement, picture: CGSize, in screen: CGSize) -> CGRect {
        let box = Self.box(around: placement.size(of: picture, in: screen), turned: placement.angle), middle = placement.center(in: screen)
        return CGRect(x: middle.x + (window.minX - 0.5) * box.width, y: middle.y + (window.minY - 0.5) * box.height,
                      width: window.width * box.width, height: window.height * box.height)
    }

    /// The upright box around a picture that may be turned.
    static func box(around size: CGSize, turned angle: Double) -> CGSize {
        let c = abs(cos(angle)), s = abs(sin(angle))
        return CGSize(width: size.width * c + size.height * s, height: size.width * s + size.height * c)
    }

    /// Cuts 0 to 1 into pieces that hold about as many values each. No piece gets too thin to draw in.
    private static func cuts(_ values: [Double], into count: Int) -> [Double] {
        let sorted = values.sorted(), least = 0.12
        var cuts = [0.0]
        for i in 1..<count {
            let wanted = sorted.isEmpty ? Double(i) / Double(count) : sorted[sorted.count * i / count]
            cuts.append(min(max(wanted, cuts[i - 1] + least), 1 - least * Double(count - i)))
        }
        return cuts + [1]
    }
}

extension Parts {
    /// Reads the guide in small, which is plenty to see where the lines are.
    init?(guide: Guide, isFlipped: Bool, placement: Placement, hand: Hand) {
        guard let image = guide.image.cgImage, guide.size.width > 0, guide.size.height > 0 else { return nil }
        let shrink = 120 / max(guide.size.width, guide.size.height)
        let width = max(1, Int(guide.size.width * shrink)), height = max(1, Int(guide.size.height * shrink))
        var ink = [UInt8](repeating: 0, count: width * height)
        let drawn = ink.withUnsafeMutableBytes { memory -> Bool in
            guard let canvas = CGContext(data: memory.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                         space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            canvas.interpolationQuality = .medium
            canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        let size = CGSize(width: width, height: height), box = Self.box(around: size, turned: placement.angle)
        let c = cos(placement.angle), s = sin(placement.angle)
        var marks: [CGPoint] = []
        for i in ink.indices where ink[i] > 40 {
            let across = Double(i % width) + 0.5 - size.width / 2, x = isFlipped ? -across : across
            let y = Double(i / width) + 0.5 - size.height / 2
            marks.append(CGPoint(x: (x * c - y * s) / box.width + 0.5, y: (x * s + y * c) / box.height + 0.5))
        }
        self.init(marks: marks, isTall: box.height >= box.width, hand: hand)
    }
}
