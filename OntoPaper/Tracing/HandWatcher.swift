import CoreVideo

/// Notices when the drawing hand leaves the paper, by comparing very small copies of the camera frames.
/// It doesn't look for a person, and nothing it sees is kept. When it isn't sure it stays quiet, so the guide stays.
struct HandWatcher {
    enum News { case left, cameBack }
    /// One of the small squares a frame is divided into: how bright it is, and how red compared with blue, from 0 to 1.
    struct Cell { var gray: Float, warmth: Float }

    static let columns = 48, rows = 64
    /// This many frames go by between two looks. A resting camera sends half as many frames, so it looks half as often.
    static let every = 6

    /// Shares of the frame. A hand with its sleeve covers far more in one piece than new pencil lines do.
    private static let hand = 0.025, nothing = 0.008, calm = 0.002, everything = 0.6
    private static let looksToArrive = 2, looksToLeave = 3, looksToSettle = 40

    /// The paper without a hand.
    private var empty: [Cell]?
    private var last: [Cell]?
    private var isHere = false
    private var here = 0, gone = 0, still = 0

    /// `now` holds the cells of a frame, row by row.
    mutating func look(at now: [Cell]) -> News? {
        defer { last = now }
        guard let last, let paper = empty else { empty = empty ?? now; return nil }
        // The room can get lighter or darker as a whole.
        let light = Self.light(from: paper, to: now)
        guard (0.7...1.4).contains(light) else { return startOver(with: now) }
        let differs = zip(now, paper).map { abs($0.gray / light - $1.gray) > 0.09 || abs($0.warmth / light - $1.warmth) > 0.07 }
        let moves = zip(now, last).filter { abs($0.gray - $1.gray) > 0.04 || abs($0.warmth - $1.warmth) > 0.04 }.count
        let isCalm = Double(moves) < Self.calm * Double(now.count)
        // A bumped phone or a new sheet of paper changes the whole view.
        if Double(differs.filter { $0 }.count) > Self.everything * Double(now.count) { return startOver(with: now) }

        let (piece, reachingIn) = Self.pieces(of: differs)
        still = isCalm ? still + 1 : 0
        if piece > Self.hand {
            gone = 0
            here += 1
            // Not a hand: nothing alive lies this still. It is a shadow, or the paper was moved.
            if still >= Self.looksToSettle { return startOver(with: now) }
            guard !isHere, here >= Self.looksToArrive else { return nil }
            isHere = true
            return .cameBack
        }
        here = 0
        guard isHere else {
            // Keeps up with slow changes, such as daylight and finished lines.
            if piece < Self.nothing, isCalm { empty = now }
            return nil
        }
        // What stays may be new shading, but nothing may reach in from the edge.
        gone = reachingIn < Self.nothing && isCalm ? gone + 1 : 0
        guard gone >= Self.looksToLeave else { return nil }
        (isHere, gone, empty) = (false, 0, now)
        return .left
    }

    /// Says that the hand is back if it was away, so that nothing stays hidden.
    private mutating func startOver(with now: [Cell]) -> News? {
        (empty, isHere, here, gone, still) = (now, false, 0, 0, 0)
        return .cameBack
    }

    /// The middle one of all changes in brightness, which a hand or a drawing can't move much.
    private static func light(from old: [Cell], to new: [Cell]) -> Float {
        let changes = zip(new, old).map { $0.gray / max($1.gray, 0.02) }.sorted()
        return changes[changes.count / 2]
    }

    /// The largest connected piece, and the largest one that touches the edge, as shares of the frame.
    private static func pieces(of differs: [Bool]) -> (piece: Double, reachingIn: Double) {
        var open = differs, piece = 0, reachingIn = 0
        for start in differs.indices where open[start] {
            var around = [start], size = 0, touchesEdge = false
            open[start] = false
            while let cell = around.popLast() {
                size += 1
                let column = cell % columns, row = cell / columns
                touchesEdge = touchesEdge || column == 0 || column == columns - 1 || row == 0 || row == rows - 1
                for next in [column > 0 ? cell - 1 : -1, column < columns - 1 ? cell + 1 : -1, cell - columns, cell + columns]
                where open.indices.contains(next) && open[next] {
                    open[next] = false
                    around.append(next)
                }
            }
            piece = max(piece, size)
            if touchesEdge { reachingIn = max(reachingIn, size) }
        }
        return (Double(piece) / Double(differs.count), Double(reachingIn) / Double(differs.count))
    }
}

extension HandWatcher {
    /// A very small copy of a camera frame. Reads 16 spots for every cell, so it costs next to nothing.
    static func cells(of frame: CVPixelBuffer) -> [Cell]? {
        guard CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_32BGRA, CVPixelBufferLockBaseAddress(frame, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        let width = CVPixelBufferGetWidth(frame), height = CVPixelBufferGetHeight(frame), bytes = CVPixelBufferGetBytesPerRow(frame)
        guard let start = CVPixelBufferGetBaseAddress(frame)?.assumingMemoryBound(to: UInt8.self), width >= columns * 4, height >= rows * 4 else { return nil }
        var cells = [Cell](repeating: Cell(gray: 0, warmth: 0), count: columns * rows)
        for y in 0..<rows * 4 {
            let line = start + (y * height / (rows * 4)) * bytes
            for x in 0..<columns * 4 {
                let spot = line + (x * width / (columns * 4)) * 4
                let blue = Float(spot[0]), green = Float(spot[1]), red = Float(spot[2]), cell = y / 4 * columns + x / 4
                cells[cell].gray += (0.11 * blue + 0.59 * green + 0.3 * red) / (16 * 255)
                cells[cell].warmth += (red - blue) / (16 * 255)
            }
        }
        return cells
    }
}
