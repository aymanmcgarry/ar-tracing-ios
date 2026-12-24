import XCTest
@testable import OntoPaper

/// Drawing part by part: nothing is left out, and the hand stays off what is drawn.
@MainActor
final class PartsTests: XCTestCase {
    /// Points spread evenly over the picture.
    private let even = (0..<40).flatMap { y in (0..<40).map { x in CGPoint(x: (Double(x) + 0.5) / 40, y: (Double(y) + 0.5) / 40) } }

    func testEveryLineIsInAPartAndThePartsAreAboutEqual() throws {
        // A picture with most of its lines in one corner.
        let crowded = even + even.map { CGPoint(x: $0.x * 0.3, y: $0.y * 0.3) }
        for marks in [even, crowded] {
            for isTall in [true, false] {
                let parts = try XCTUnwrap(Parts(marks: marks, isTall: isTall, hand: .right))
                XCTAssertEqual(parts.count, 6)
                XCTAssertTrue(marks.allSatisfy { mark in parts.windows.contains { $0.insetBy(dx: -1e-9, dy: -1e-9).contains(mark) } })
                XCTAssertEqual(parts.windows.reduce(0) { $0 + $1.width * $1.height }, 1, accuracy: 1e-9, "no gap and no overlap")
            }
        }
        let shares = try XCTUnwrap(Parts(marks: even, isTall: true, hand: .right)).windows.map { window in even.filter(window.contains).count }
        XCTAssertLessThan(Double(try XCTUnwrap(shares.max())) / Double(try XCTUnwrap(shares.min())), 1.6, "\(shares)")
    }

    /// A right hand rests to the right of the pencil and below it. A left hand is the mirror image.
    func testTheHandNeverRestsOnAPartThatIsDrawn() throws {
        for isTall in [true, false] {
            for hand in [Parts.Hand.right, .left] {
                let windows = try XCTUnwrap(Parts(marks: even, isTall: isTall, hand: hand)).windows
                for now in windows.indices {
                    for done in windows[..<now] {
                        let isAbove = done.maxY <= windows[now].minY + 1e-9
                        let isBehind = hand == .right ? done.maxX <= windows[now].minX + 1e-9 : done.minX >= windows[now].maxX - 1e-9
                        XCTAssertTrue(isAbove || isBehind, "\(hand), part \(now + 1)")
                    }
                }
            }
        }
    }

    func testStepsStopAtBothEnds() throws {
        var parts = try XCTUnwrap(Parts(marks: even, isTall: true, hand: .right))
        parts.back()
        XCTAssertEqual(parts.number, 1)
        for _ in 0..<9 { parts.next() }
        XCTAssertEqual(parts.number, 6)
        XCTAssertTrue(parts.isLast)
        XCTAssertNil(Parts(marks: [], isTall: true, hand: .right))
    }

    /// The window has to sit on the picture, also when it was turned, mirrored and moved.
    func testTheWindowsLieOnThePicture() throws {
        let screen = CGSize(width: 393, height: 852), size = CGSize(width: 300, height: 200)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        // One dark block, top left.
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in UIBezierPath(rect: CGRect(x: 0, y: 0, width: 30, height: 20)).fill() }
        let guide = Guide(image: image, isStencil: true)
        for (angle, isFlipped) in [(0.0, false), (0.0, true), (.pi / 2, false), (.pi, true)] {
            let placement = Placement(x: 0.4, y: 0.3, scale: 0.8, angle: angle)
            let parts = try XCTUnwrap(Parts(guide: guide, isFlipped: isFlipped, placement: placement, hand: .right))
            let shown = placement.size(of: size, in: screen), middle = placement.center(in: screen)
            let across = -0.45 * shown.width * (isFlipped ? -1 : 1), down = -0.45 * shown.height
            let block = CGPoint(x: middle.x + across * cos(angle) - down * sin(angle), y: middle.y + across * sin(angle) + down * cos(angle))
            var step = parts, covered = false
            for _ in 0..<6 {
                covered = covered || step.frame(for: placement, picture: size, in: screen).insetBy(dx: -1, dy: -1).contains(block)
                step.next()
            }
            XCTAssertTrue(covered, "turned \(angle), mirrored \(isFlipped)")
        }
    }
}
