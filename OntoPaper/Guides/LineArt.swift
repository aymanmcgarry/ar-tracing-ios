import Foundation

/// Turns a picture into something you can draw over. Plain math on brightness values, so it runs
/// the same on every iPhone and can be tested without a screen.
struct LineArt {
    let width: Int
    let height: Int
    /// Brightness, 0 (black) to 1 (white).
    let gray: [Float]
    /// 1 where the subject is, 0 where the background was removed.
    let subject: [Float]

    /// Strength of the ink at each point, 0 to 255. More detail means finer and more lines.
    func lines(detail: Double) -> [UInt8] {
        let detail = Float(min(max(detail, 0), 1))
        let size = Float(max(width, height)) / 1200
        let fine = max(0.7, (3.3 - 2.0 * detail) * size)
        let threshold: Float = 0.33 - 0.2 * detail
        let gain: Float = 32 + 12 * detail
        let speck = Int((420 - 330 * detail) * size * size)

        let inside = subject.map { $0 > 0.5 ? Float(1) : 0 }
        var tone = [Float](repeating: 1, count: gray.count)
        let gray = evened()
        for i in gray.indices where inside[i] > 0 { tone[i] = gray[i] }
        for _ in 0..<2 { tone = Self.smoothKeepingEdges(tone, width, height, radius: max(2, Int(5 * size)), softness: 0.0032 - 0.0027 * detail) }

        // Even out light and shadow, so a dark corner doesn't turn solid black.
        for i in tone.indices { tone[i] += 0.1 }
        let around = Self.blur(tone, width, height, sigma: 32 * size)
        for i in tone.indices { tone[i] = min(tone[i] / max(around[i], 0.01), 1.4) }

        let near = Self.blur(tone, width, height, sigma: fine)
        let far = Self.blur(tone, width, height, sigma: fine * 1.6)
        // Pale petals and smooth shells have little contrast, so their edges count for more.
        let contrast = Self.blur(tone.indices.map { abs(tone[$0] - far[$0]) + abs(tone[$0] - 1) * 0.12 }, width, height, sigma: 26 * size)
        let boost = 0.6 + 1.9 * detail
        var ink = [Float](repeating: 0, count: tone.count)
        for i in ink.indices {
            let lift = 1 + boost * max(0, 1 - contrast[i] / 0.045)
            ink[i] = min(max((far[i] - near[i]) * gain * lift - threshold, 0), 1)
        }

        // The outline of the subject is always there, even where it is pale.
        let reach = max(1, Int((1.6 * size).rounded()))
        let grown = Self.spread(inside, width, height, reach: reach, largest: true)
        let shrunk = Self.spread(inside, width, height, reach: reach, largest: false)
        var edge = [Float](repeating: 0, count: ink.count)
        for i in edge.indices { edge[i] = grown[i] - shrunk[i] }
        edge = Self.blur(edge, width, height, sigma: max(0.7, size))
        let hasCutOut = inside.contains(0)
        for i in ink.indices {
            if hasCutOut { ink[i] = max(ink[i], min(edge[i] * 1.2, 1)) }
            ink[i] *= grown[i]
        }

        Self.removeSpecks(&ink, width, height, smallerThan: speck)
        return ink.map { UInt8(min($0 * 1.4, 1) * 255) }
    }

    /// Soft tones for shading, with the main lines on top. More detail keeps more of the light tones.
    func shading(detail: Double) -> [UInt8] {
        let lines = lines(detail: detail * 0.6)
        let size = Float(max(width, height)) / 1200
        let (low, high) = Self.range(of: gray, where: subject)
        let soft = Self.smoothKeepingEdges(gray, width, height, radius: max(2, Int(7 * size)), softness: 0.006)
        let cut = Float(0.32 - 0.26 * min(max(detail, 0), 1))
        return soft.indices.map { i in
            let dark = 1 - min(max((soft[i] - low) / max(high - low, 0.05), 0), 1)
            let tone = max(0, (dark - cut) / (1 - cut)) * 0.72 * min(max(subject[i], 0), 1)
            return max(UInt8(tone * 255), UInt8(Float(lines[i]) * 0.9))
        }
    }

    /// A washed-out or nearly black photo has all its tones close together. Spreads them out, so the edges can be found.
    private func evened() -> [Float] {
        let (low, high) = Self.range(of: gray, where: subject)
        let gain = min(0.4 / max(high - low, 0.01), 4)
        guard gain > 1 else { return gray }
        let top = max(high, 0.9)
        return gray.map { min(max(top - (high - $0) * gain, 0), 1) }
    }

    // MARK: Building blocks

    /// The darkest and lightest tones that matter, leaving out the extreme 2% at each end.
    static func range(of values: [Float], where subject: [Float]) -> (Float, Float) {
        var bins = [Int](repeating: 0, count: 256), total = 0
        for i in values.indices where subject[i] > 0.5 {
            bins[Int(min(max(values[i], 0), 1) * 255)] += 1
            total += 1
        }
        guard total > 0 else { return (0, 1) }
        var low = 0, high = 255, count = 0
        while low < 255, count + bins[low] < total / 50 { count += bins[low]; low += 1 }
        count = 0
        while high > 0, count + bins[high] < total / 50 { count += bins[high]; high -= 1 }
        return (Float(low) / 255, Float(max(high, low + 1)) / 255)
    }

    static func blur(_ values: [Float], _ w: Int, _ h: Int, sigma: Float) -> [Float] {
        if sigma > 5 {
            // Three passes of a plain average are close to a true blur and take the same time at any size.
            let radius = max(1, Int(((12 * sigma * sigma / 3 + 1).squareRoot() - 1) / 2))
            var out = values
            for _ in 0..<3 { out = average(out, w, h, radius: radius) }
            return out
        }
        let reach = max(1, Int((sigma * 2.6).rounded(.up)))
        var weights = (-reach...reach).map { exp(-Float($0 * $0) / (2 * sigma * sigma)) }
        let sum = weights.reduce(0, +)
        weights = weights.map { $0 / sum }
        var middle = [Float](repeating: 0, count: values.count), out = middle
        values.withUnsafeBufferPointer { src in middle.withUnsafeMutableBufferPointer { dst in
            for y in 0..<h {
                let row = y * w
                for x in 0..<w {
                    var total: Float = 0
                    if x >= reach, x < w - reach {
                        for k in 0...(2 * reach) { total += src[row + x - reach + k] * weights[k] }
                    } else {
                        for k in 0...(2 * reach) { total += src[row + min(max(x - reach + k, 0), w - 1)] * weights[k] }
                    }
                    dst[row + x] = total
                }
            }
        } }
        middle.withUnsafeBufferPointer { src in out.withUnsafeMutableBufferPointer { dst in
            for y in 0..<h {
                for k in 0...(2 * reach) {
                    let from = min(max(y - reach + k, 0), h - 1) * w, weight = weights[k]
                    for x in 0..<w { dst[y * w + x] += src[from + x] * weight }
                }
            }
        } }
        return out
    }

    static func average(_ values: [Float], _ w: Int, _ h: Int, radius: Int) -> [Float] {
        var middle = [Float](repeating: 0, count: values.count), out = middle
        let share = 1 / Float(2 * radius + 1)
        values.withUnsafeBufferPointer { src in middle.withUnsafeMutableBufferPointer { dst in
            for y in 0..<h {
                let row = y * w
                var total: Float = 0
                for k in -radius...radius { total += src[row + min(max(k, 0), w - 1)] }
                for x in 0..<w {
                    dst[row + x] = total * share
                    total += src[row + min(x + radius + 1, w - 1)] - src[row + max(x - radius, 0)]
                }
            }
        } }
        middle.withUnsafeBufferPointer { src in out.withUnsafeMutableBufferPointer { dst in
            var totals = [Float](repeating: 0, count: w)
            for k in -radius...radius {
                let from = min(max(k, 0), h - 1) * w
                for x in 0..<w { totals[x] += src[from + x] }
            }
            for y in 0..<h {
                let next = min(y + radius + 1, h - 1) * w, gone = max(y - radius, 0) * w
                for x in 0..<w {
                    dst[y * w + x] = totals[x] * share
                    totals[x] += src[next + x] - src[gone + x]
                }
            }
        } }
        return out
    }

    /// Removes grain and fur texture but keeps real edges sharp (a guided filter).
    static func smoothKeepingEdges(_ values: [Float], _ w: Int, _ h: Int, radius: Int, softness: Float) -> [Float] {
        let mean = average(values, w, h, radius: radius)
        let squares = average(values.map { $0 * $0 }, w, h, radius: radius)
        var slope = [Float](repeating: 0, count: values.count), base = slope
        for i in values.indices {
            let spread = max(squares[i] - mean[i] * mean[i], 0)
            slope[i] = spread / (spread + softness)
            base[i] = mean[i] * (1 - slope[i])
        }
        slope = average(slope, w, h, radius: radius)
        base = average(base, w, h, radius: radius)
        return values.indices.map { slope[$0] * values[$0] + base[$0] }
    }

    /// Grows (largest) or shrinks the bright area by a few points.
    static func spread(_ values: [Float], _ w: Int, _ h: Int, reach: Int, largest: Bool) -> [Float] {
        func pick(_ a: Float, _ b: Float) -> Float { largest ? max(a, b) : min(a, b) }
        var middle = values
        for y in 0..<h {
            for x in 0..<w {
                var best = values[y * w + x]
                for k in max(x - reach, 0)...min(x + reach, w - 1) { best = pick(best, values[y * w + k]) }
                middle[y * w + x] = best
            }
        }
        var out = middle
        for y in 0..<h {
            for k in max(y - reach, 0)...min(y + reach, h - 1) {
                for x in 0..<w { out[y * w + x] = pick(out[y * w + x], middle[k * w + x]) }
            }
        }
        return out
    }

    /// Wipes out tiny loose marks that nobody would draw.
    static func removeSpecks(_ ink: inout [Float], _ w: Int, _ h: Int, smallerThan limit: Int) {
        guard limit > 1 else { return }
        var seen = [Bool](repeating: false, count: ink.count)
        var group: [Int] = []
        for start in ink.indices where !seen[start] && ink[start] > 0.2 {
            group.removeAll(keepingCapacity: true)
            group.append(start)
            seen[start] = true
            var next = 0
            while next < group.count {
                let x = group[next] % w, y = group[next] / w
                next += 1
                for ny in max(y - 1, 0)...min(y + 1, h - 1) {
                    for nx in max(x - 1, 0)...min(x + 1, w - 1) {
                        let i = ny * w + nx
                        if !seen[i], ink[i] > 0.2 { seen[i] = true; group.append(i) }
                    }
                }
            }
            if group.count < limit { for i in group { ink[i] = 0 } }
        }
        // Faint haze that belongs to no line.
        for i in ink.indices where ink[i] <= 0.2 && !hasNeighbor(ink, w, h, i) { ink[i] = 0 }
    }

    private static func hasNeighbor(_ ink: [Float], _ w: Int, _ h: Int, _ i: Int) -> Bool {
        guard ink[i] > 0 else { return false }
        let x = i % w, y = i / w
        for ny in max(y - 1, 0)...min(y + 1, h - 1) {
            for nx in max(x - 1, 0)...min(x + 1, w - 1) where ink[ny * w + nx] > 0.2 { return true }
        }
        return false
    }
}
