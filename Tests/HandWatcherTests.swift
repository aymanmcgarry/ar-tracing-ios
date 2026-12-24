import XCTest
@testable import OntoPaper

/// The guide may only fade when the hand has really left. These are made-up films of someone drawing.
final class HandWatcherTests: XCTestCase {
    /// A sheet of paper on a table, seen in the small squares the watcher works with.
    private struct Film {
        typealias Cell = HandWatcher.Cell
        private var watcher = HandWatcher(), dice: Dice, marks: [Int: Float] = [:], looks = 0
        private var tip = (x: 18.0, y: 20.0)
        var light: Float = 1, shadow: Float = 0, bumped = 0
        /// When the hand was said to have left.
        private(set) var left: [Int] = []

        init(_ seed: UInt64) { dice = Dice(state: seed) }

        private mutating func show(hand: Bool, side: Double = 1, tone: Float = 0.55) {
            var cells: [Cell] = []
            for y in 0..<HandWatcher.rows {
                for x in 0..<HandWatcher.columns {
                    let isPaper = (6..<43).contains(x + bumped) && (12..<44).contains(y)
                    var gray: Float = isPaper ? 0.93 - (marks[y * HandWatcher.columns + x] ?? 0) : 0.42 + 0.1 * Float(y) / 64
                    var warmth: Float = isPaper ? 0.02 : 0.1
                    if shadow > 0, y > 40 { gray *= 1 - shadow }
                    // The arm gets wider towards the edge and throws a small shadow.
                    let down = Double(y) - tip.y, middle = tip.x + side * (down * 0.5 + 2), width = min(1.5 + down * 0.6, 7)
                    if hand, down >= 0 {
                        if abs(Double(x) - middle) < width { (gray, warmth) = (tone, tone * 0.4) }
                        else if abs(Double(x) - middle - 2) < width + 1 { gray *= 0.85 }
                    }
                    cells.append(Cell(gray: min(max(gray * light + .random(in: -0.012...0.012, using: &dice), 0), 1),
                                      warmth: warmth * light + .random(in: -0.012...0.012, using: &dice)))
                }
            }
            if watcher.look(at: cells) == .left { left.append(looks) }
            looks += 1
        }

        mutating func nobody(_ count: Int) { for _ in 0..<count { show(hand: false) } }

        mutating func draw(_ count: Int, side: Double = 1, tone: Float = 0.55) {
            for _ in 0..<count {
                tip.x = min(max(tip.x + .random(in: -1.5...1.5, using: &dice), 10), 36)
                tip.y = min(max(tip.y + .random(in: -1...1.2, using: &dice), 14), 40)
                marks[Int(tip.y) * HandWatcher.columns + Int(tip.x), default: 0] += 0.1
                show(hand: true, side: side, tone: tone)
            }
        }

        /// The hand lies on the paper and does nothing.
        mutating func pause(_ count: Int) { for _ in 0..<count { show(hand: true) } }
    }

    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state ^ (state >> 29)
        }
    }

    private func film(_ story: (inout Film) -> Void) -> [[Int]] {
        (1...3).map { seed in
            var film = Film(UInt64(seed))
            story(&film)
            return film.left
        }
    }

    func testItSeesTheHandLeaveWhateverItLooksLike() {
        for tone in [Float(0.15), 0.35, 0.55, 0.8] {
            for side in [1.0, -1] {
                for left in film({ $0.nobody(10); $0.draw(30, side: side, tone: tone); $0.nobody(20) }) {
                    XCTAssertEqual(left.count, 1, "tone \(tone), side \(side)")
                    XCTAssertTrue((40...46).contains(left.first ?? 0), "about half a second after the hand left")
                }
            }
        }
        XCTAssertTrue(film { for _ in 0..<3 { $0.nobody(20); $0.draw(40) }; $0.nobody(20) }.allSatisfy { $0.count == 3 }, "every time")
    }

    func testTheGuideStaysWhileSomeoneDraws() {
        for tone in [Float(0.15), 0.45, 0.5, 0.55, 0.8] {
            XCTAssertEqual(film { $0.nobody(10); $0.draw(200, tone: tone) }, [[], [], []], "tone \(tone)")
        }
        XCTAssertEqual(film { $0.nobody(10); $0.draw(10); $0.pause(70); $0.draw(10) }, [[], [], []], "the hand rests")
        XCTAssertEqual(film { $0.nobody(10); $0.draw(10); $0.nobody(2); $0.draw(10) }, [[], [], []], "a quick lift")
    }

    func testShadowsLightAndKnocksDontHideIt() {
        XCTAssertEqual(film { $0.nobody(10); $0.shadow = 0.25; $0.nobody(60) }, [[], [], []], "a shadow falls and stays")
        XCTAssertEqual(film { $0.nobody(10); $0.draw(10); $0.shadow = 0.25; $0.draw(20); $0.shadow = 0; $0.draw(10) }, [[], [], []], "someone walks by")
        XCTAssertEqual(film { $0.nobody(10); $0.draw(10); $0.light = 1.6; $0.draw(10) }, [[], [], []], "the light goes on")
        XCTAssertEqual(film { $0.nobody(10); for _ in 0..<12 { $0.light -= 0.02; $0.draw(5) } }, [[], [], []], "it gets dark")
        XCTAssertEqual(film { $0.nobody(10); $0.draw(10); $0.bumped = 6; $0.draw(30) }, [[], [], []], "the phone is knocked")
    }

    func testAFrameBecomesSmallCells() throws {
        var frame: CVPixelBuffer?
        CVPixelBufferCreate(nil, 480, 640, kCVPixelFormatType_32BGRA, nil, &frame)
        let buffer = try XCTUnwrap(frame)
        CVPixelBufferLockBaseAddress(buffer, [])
        let start = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self), bytes = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<640 { for x in 0..<480 { for part in 0..<4 { start[y * bytes + x * 4 + part] = x < 240 ? 0 : (part == 2 ? 255 : 0) } } }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        let cells = try XCTUnwrap(HandWatcher.cells(of: buffer))
        XCTAssertEqual(cells.count, 48 * 64)
        XCTAssertEqual(cells[0].gray, 0)
        XCTAssertEqual(cells[47].warmth, 1, accuracy: 0.01)
        XCTAssertEqual(cells[47].gray, 0.3, accuracy: 0.01)
    }
}
