import XCTest
@testable import OntoPaper

final class LineArtTests: XCTestCase {
    /// A dark disc on white.
    private func disc(_ size: Int = 300) -> LineArt {
        var gray = [Float](repeating: 1, count: size * size)
        for y in 0..<size { for x in 0..<size where hypot(Double(x - size / 2), Double(y - size / 2)) < Double(size) * 0.3 { gray[y * size + x] = 0.2 } }
        return LineArt(width: size, height: size, gray: gray, subject: [Float](repeating: 1, count: size * size))
    }

    func testLinesFollowTheEdgeAndLeaveTheRestEmpty() {
        let ink = disc().lines(detail: 0.5)
        XCTAssertEqual(ink.count, 300 * 300)
        XCTAssertGreaterThan(ink[(150 * 300 + 55)..<(150 * 300 + 66)].max() ?? 0, 120, "the left edge of the disc")
        XCTAssertLessThan(ink[10 * 300 + 10], 20, "empty paper")
        XCTAssertLessThan(ink[150 * 300 + 150], 60, "the flat middle")
    }

    /// Lines also get finer with more detail, so this looks at the faint marks only, not at the total ink.
    func testMoreDetailBringsOutFaintMarks() {
        let size = 300
        var gray = [Float](repeating: 0.8, count: size * size)
        for y in 0..<size { for x in 0..<size where x % 40 < 6 { gray[y * size + x] = 0.72 } }
        let art = LineArt(width: size, height: size, gray: gray, subject: [Float](repeating: 1, count: size * size))
        let ink = [0.0, 0.5, 1.0].map { art.lines(detail: $0).reduce(0) { $0 + Int($1) } }
        XCTAssertLessThan(ink[0], ink[2])
        XCTAssertLessThanOrEqual(ink[0], ink[1])
        XCTAssertLessThanOrEqual(ink[1], ink[2])
    }

    func testTinyAndBlankPicturesDoNotCrash() {
        for size in [1, 2, 7] {
            let art = LineArt(width: size, height: size, gray: [Float](repeating: 1, count: size * size), subject: [Float](repeating: 0, count: size * size))
            XCTAssertEqual(art.lines(detail: 0.5).count, size * size)
            XCTAssertEqual(art.shading(detail: 0.5).count, size * size)
        }
    }
}
