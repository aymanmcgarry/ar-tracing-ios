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

    func testFittingNeedsDifferentPoints() {
        XCTAssertNil(Similarity.fitting([], to: []))
        XCTAssertNil(Similarity.fitting([.zero, .zero], to: [.zero, .zero]))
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
