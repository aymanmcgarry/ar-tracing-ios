import XCTest
@testable import OntoPaper

final class PlacementTests: XCTestCase {
    private let screen = CGSize(width: 390, height: 844)

    func testFittingFindsAMoveTurnAndResize() throws {
        let real = Similarity(a: 1.1 * cos(0.2), b: 1.1 * sin(0.2), tx: 30, ty: -12)
        let from = [CGPoint(x: 0, y: 0), CGPoint(x: 300, y: 10), CGPoint(x: 40, y: 500), CGPoint(x: 280, y: 460)]
        let found = try XCTUnwrap(Similarity.fitting(from, to: from.map(real.apply)))
        XCTAssertEqual(found.scale, 1.1, accuracy: 1e-9)
        XCTAssertEqual(found.angle, 0.2, accuracy: 1e-9)
        XCTAssertEqual(found.tx, 30, accuracy: 1e-6)
        XCTAssertEqual(found.ty, -12, accuracy: 1e-6)
    }

    func testNoChangeLeavesEverythingInPlace() {
        XCTAssertEqual(Similarity().apply(CGPoint(x: 12, y: 34)), CGPoint(x: 12, y: 34))
    }

    func testFittingNeedsDifferentPoints() {
        XCTAssertNil(Similarity.fitting([], to: []))
        XCTAssertNil(Similarity.fitting([.zero, .zero], to: [.zero, .zero]))
    }

    /// Trembling isn't a knock. A slip or a turn that shows next to a pencil line is.
    func testWhatCountsAsMoved() {
        let page = CGSize(width: 720, height: 960)
        func slip(_ x: Double, _ y: Double) -> Bool { Similarity(a: 1, b: 0, tx: x, ty: y).isNoticeable(in: page) }
        XCTAssertFalse(slip(0, 0))
        XCTAssertFalse(slip(5, 0))
        XCTAssertTrue(slip(7, 0))
        XCTAssertTrue(slip(0, -7))
        func turn(_ angle: Double) -> Bool {
            let (a, b) = (cos(angle), sin(angle))
            return Similarity(a: a, b: b, tx: 360 - a * 360 + b * 480, ty: 480 - b * 360 - a * 480).isNoticeable(in: page)
        }
        XCTAssertFalse(turn(0.007))
        XCTAssertTrue(turn(0.01))
        XCTAssertTrue(turn(-0.01))
    }

    /// A spot on the paper must stay under the same spot of the guide.
    func testGuideFollowsThePaper() {
        let frame = CGSize(width: 720, height: 960), zoom = max(screen.width / 720, screen.height / 960)
        let offset = CGPoint(x: (screen.width - 720 * zoom) / 2, y: (screen.height - 960 * zoom) / 2)
        let change = Similarity(a: cos(0.1), b: sin(0.1), tx: 25, ty: 14)
        let spot = CGPoint(x: 300, y: 410), moved = change.apply(spot)
        let seen = change.onScreen(screen, frame: frame).apply(CGPoint(x: spot.x * zoom + offset.x, y: spot.y * zoom + offset.y))
        XCTAssertEqual(seen.x, moved.x * zoom + offset.x, accuracy: 1e-6)
        XCTAssertEqual(seen.y, moved.y * zoom + offset.y, accuracy: 1e-6)
    }

    /// The part of the frame that hangs over the top and bottom counts too.
    func testGuideFollowsThePaperOnAWideScreen() {
        let wide = CGSize(width: 900, height: 700), frame = CGSize(width: 720, height: 960), zoom = 900.0 / 720
        let change = Similarity(a: cos(0.1), b: sin(0.1), tx: 25, ty: 14), spot = CGPoint(x: 300, y: 410), moved = change.apply(spot)
        let top = (700 - 960 * zoom) / 2
        let seen = change.onScreen(wide, frame: frame).apply(CGPoint(x: spot.x * zoom, y: spot.y * zoom + top))
        XCTAssertEqual(seen.x, moved.x * zoom, accuracy: 1e-6)
        XCTAssertEqual(seen.y, moved.y * zoom + top, accuracy: 1e-6)
    }

    /// A turn around the middle of the page moves nothing there.
    func testShiftIsMeasuredInTheMiddle() {
        let (a, b) = (cos(0.3), sin(0.3))
        let turn = Similarity(a: a, b: b, tx: 360 - a * 360 + b * 480, ty: 480 - b * 360 - a * 480)
        XCTAssertEqual(turn.shift(in: CGSize(width: 720, height: 960)), 0, accuracy: 1e-9)
    }

    /// A new picture starts in the middle and a little above it, where the hand doesn't cover it.
    func testANewPictureStartsInTheMiddle() {
        XCTAssertEqual(Placement().center(in: CGSize(width: 400, height: 800)), CGPoint(x: 200, y: 320))
        XCTAssertEqual(Placement().angle, 0)
    }

    func testNothingShrinksOrGrowsOutOfReach() {
        func scale(after change: Double) -> Double { Placement().moved(by: Similarity(a: change), in: screen).scale }
        XCTAssertEqual(scale(after: 1), 1, accuracy: 1e-9)
        XCTAssertEqual(scale(after: 0.01), 0.15, accuracy: 1e-9)
        XCTAssertEqual(scale(after: 50), 6, accuracy: 1e-9)
    }

    func testPictureKeepsItsShapeAndFits() {
        for picture in [CGSize(width: 1200, height: 300), CGSize(width: 300, height: 1200)] {
            let size = Placement().size(of: picture, in: screen)
            XCTAssertEqual(size.width / size.height, picture.width / picture.height, accuracy: 1e-6)
            XCTAssertLessThanOrEqual(size.width, screen.width)
            XCTAssertLessThanOrEqual(size.height, screen.height / 2)
        }
        XCTAssertEqual(Placement().size(of: .zero, in: screen), .zero)
    }
}
