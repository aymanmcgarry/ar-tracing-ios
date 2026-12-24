import CoreGraphics
import Foundation

/// Finds the move, turn and resize between two brightness pictures of the same page.
///
/// Starts with tiny copies and refines on larger ones. At each step it nudges the guess so that the two
/// pictures differ less, and pays little attention to spots that differ a lot, such as a hand or a new pencil line.
struct PageMatch {
    /// Brightness from 0 to 1, row by row from the top left.
    struct Picture {
        var width: Int, height: Int
        var light: [Float]
    }

    struct Result {
        var change: Similarity
        /// How alike the two are once lined up. 1 is identical.
        var likeness: Double
    }

    private let old: [Picture], new: [Picture]

    /// The pictures must be the same size. About 360 points wide is plenty.
    init?(old: Picture, new: Picture) {
        guard old.width == new.width, old.height == new.height, old.width >= 64, old.height >= 64 else { return nil }
        self.old = Self.levels(of: old)
        self.new = Self.levels(of: new)
    }

    func find(from start: Similarity = Similarity()) -> Result? {
        guard let full = old.last else { return nil }
        // Work around the middle, so a turn doesn't also look like a move.
        let mx = Double(full.width - 1) / 2, my = Double(full.height - 1) / 2
        var a = start.a, b = start.b
        var tx = start.a * mx - start.b * my + start.tx - mx, ty = start.b * mx + start.a * my + start.ty - my
        for level in old.indices {
            let shrink = Double(old[level].width) / Double(full.width)
            var guess = [a, b, tx * shrink, ty * shrink]
            for _ in 0..<(level == old.count - 1 ? 12 : 30) {
                guard let step = improve(guess, at: level) else { return nil }
                for i in 0..<4 { guess[i] += step[i] }
                let reach = Double(old[level].width) / 2
                if max(abs(step[0]) * reach, abs(step[1]) * reach, abs(step[2]), abs(step[3])) < 0.01 { break }
            }
            (a, b, tx, ty) = (guess[0], guess[1], guess[2] / shrink, guess[3] / shrink)
        }
        let change = Similarity(a: a, b: b, tx: tx + mx - a * mx + b * my, ty: ty + my - b * mx - a * my)
        let last = old.count - 1
        return Result(change: change, likeness: likeness([a, b, tx, ty], at: last))
    }

    // MARK: One step

    /// Solves for the change that best explains the remaining difference, including one of overall brightness.
    private func improve(_ guess: [Double], at level: Int) -> [Double]? {
        let o = old[level], n = new[level]
        let mx = Double(o.width - 1) / 2, my = Double(o.height - 1) / 2
        let stride = max(1, o.width / 180)
        var rows: [(jx: Float, jy: Float, x: Float, y: Float, miss: Float)] = []
        rows.reserveCapacity(o.width * o.height / (stride * stride))
        for py in Swift.stride(from: 1, to: o.height - 1, by: stride) {
            for px in Swift.stride(from: 1, to: o.width - 1, by: stride) {
                let x = Double(px) - mx, y = Double(py) - my
                let qx = guess[0] * x - guess[1] * y + guess[2] + mx, qy = guess[1] * x + guess[0] * y + guess[3] + my
                guard qx >= 1, qy >= 1, qx < Double(n.width - 2), qy < Double(n.height - 2) else { continue }
                let (value, gx, gy) = Self.sample(n, qx, qy)
                rows.append((gx, gy, Float(x), Float(y), o.light[py * o.width + px] - value))
            }
        }
        guard rows.count > o.width * o.height / (stride * stride * 4) else { return nil }
        var spread = rows.map { abs($0.miss) }
        let middle = spread.count * 7 / 10
        spread.sort()
        let limit = max(spread[middle] * 3, 0.012)
        var left = [Double](repeating: 0, count: 25), right = [Double](repeating: 0, count: 5)
        for row in rows {
            let part = row.miss / limit
            guard abs(part) < 1 else { continue }
            let weight = Double((1 - part * part) * (1 - part * part))
            let j = [Double(row.jx * row.x + row.jy * row.y), Double(row.jy * row.x - row.jx * row.y), Double(row.jx), Double(row.jy), 1]
            for i in 0..<5 {
                right[i] += weight * j[i] * Double(row.miss)
                for k in i..<5 { left[i * 5 + k] += weight * j[i] * j[k] }
            }
        }
        for i in 0..<5 { for k in 0..<i { left[i * 5 + k] = left[k * 5 + i] } }
        return Self.solve(left, right)
    }

    /// Correlation of the two pictures where they overlap, leaving out the tenth that differs most.
    private func likeness(_ guess: [Double], at level: Int) -> Double {
        let o = old[level], n = new[level]
        let mx = Double(o.width - 1) / 2, my = Double(o.height - 1) / 2
        var pairs: [(Float, Float)] = []
        for py in Swift.stride(from: 1, to: o.height - 1, by: 2) {
            for px in Swift.stride(from: 1, to: o.width - 1, by: 2) {
                let x = Double(px) - mx, y = Double(py) - my
                let qx = guess[0] * x - guess[1] * y + guess[2] + mx, qy = guess[1] * x + guess[0] * y + guess[3] + my
                guard qx >= 1, qy >= 1, qx < Double(n.width - 2), qy < Double(n.height - 2) else { continue }
                pairs.append((o.light[py * o.width + px], Self.sample(n, qx, qy).0))
            }
        }
        guard pairs.count > o.width * o.height / 16 else { return 0 }
        pairs.sort { abs($0.0 - $0.1) < abs($1.0 - $1.1) }
        pairs.removeLast(pairs.count / 10)
        let count = Double(pairs.count)
        let am = pairs.reduce(0) { $0 + Double($1.0) } / count, bm = pairs.reduce(0) { $0 + Double($1.1) } / count
        var ab = 0.0, aa = 0.0, bb = 0.0
        for (p, q) in pairs {
            let x = Double(p) - am, y = Double(q) - bm
            ab += x * y; aa += x * x; bb += y * y
        }
        // With almost nothing to see, a match means nothing.
        guard aa / count > 2e-5, bb / count > 2e-5 else { return 0 }
        return ab / (aa * bb).squareRoot()
    }

    // MARK: Helpers

    /// Brightness between four dots, and how fast it changes there.
    private static func sample(_ p: Picture, _ x: Double, _ y: Double) -> (Float, Float, Float) {
        let ix = Int(x), iy = Int(y), fx = Float(x - Double(ix)), fy = Float(y - Double(iy)), i = iy * p.width + ix
        let tl = p.light[i], tr = p.light[i + 1], bl = p.light[i + p.width], br = p.light[i + p.width + 1]
        let top = tl + (tr - tl) * fx, bottom = bl + (br - bl) * fx
        return (top + (bottom - top) * fy, (tr - tl) * (1 - fy) + (br - bl) * fy, (bl - tl) * (1 - fx) + (br - tr) * fx)
    }

    /// Small to large. Each is softened a little so that edges still overlap after a move.
    private static func levels(of picture: Picture) -> [Picture] {
        var all = [picture]
        while let last = all.last, min(last.width, last.height) >= 60 { all.append(half(of: soft(last))) }
        return all.reversed().map(soft)
    }

    private static func half(of p: Picture) -> Picture {
        let width = p.width / 2, height = p.height / 2
        var light = [Float](repeating: 0, count: width * height)
        for y in 0..<height { for x in 0..<width {
            let i = 2 * y * p.width + 2 * x
            light[y * width + x] = (p.light[i] + p.light[i + 1] + p.light[i + p.width] + p.light[i + p.width + 1]) / 4
        } }
        return Picture(width: width, height: height, light: light)
    }

    private static func soft(_ p: Picture) -> Picture {
        var across = p.light, out = p.light
        for y in 0..<p.height { for x in 0..<p.width {
            let i = y * p.width + x
            across[i] = (p.light[x > 0 ? i - 1 : i] + 2 * p.light[i] + p.light[x < p.width - 1 ? i + 1 : i]) / 4
        } }
        for y in 0..<p.height { for x in 0..<p.width {
            let i = y * p.width + x
            out[i] = (across[y > 0 ? i - p.width : i] + 2 * across[i] + across[y < p.height - 1 ? i + p.width : i]) / 4
        } }
        return Picture(width: p.width, height: p.height, light: out)
    }

    private static func solve(_ matrix: [Double], _ values: [Double]) -> [Double]? {
        let n = values.count
        var m = matrix, v = values
        for i in 0..<n {
            guard let best = (i..<n).max(by: { abs(m[$0 * n + i]) < abs(m[$1 * n + i]) }), abs(m[best * n + i]) > 1e-9 else { return nil }
            if best != i {
                for k in 0..<n { m.swapAt(i * n + k, best * n + k) }
                v.swapAt(i, best)
            }
            for r in (i + 1)..<n where m[r * n + i] != 0 {
                let part = m[r * n + i] / m[i * n + i]
                for k in i..<n { m[r * n + k] -= part * m[i * n + k] }
                v[r] -= part * v[i]
            }
        }
        for i in stride(from: n - 1, through: 0, by: -1) {
            for k in (i + 1)..<max(n, i + 1) { v[i] -= m[i * n + k] * v[k] }
            v[i] /= m[i * n + i]
        }
        return v
    }
}
