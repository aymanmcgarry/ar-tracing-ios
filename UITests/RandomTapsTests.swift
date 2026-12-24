import XCTest

/// Five minutes of tapping anywhere, three times. Takes long, so it only runs when it is asked for by name.
final class RandomTapsTests: HandsOnTests {
    func testRandomTaps1() { tapAround(seed: 11) }
    func testRandomTaps2() { tapAround(seed: 22) }
    func testRandomTaps3() { tapAround(seed: 33) }

    private func tapAround(seed: UInt64) {
        open()
        var state = seed
        func random() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(state >> 40) / Double(1 << 24)
        }
        let end = Date.now + 300
        var taps = 0
        while Date.now < end {
            let spot = app.coordinate(withNormalizedOffset: CGVector(dx: random(), dy: random()))
            switch random() {
            case ..<0.8: spot.tap()
            case ..<0.9: spot.doubleTap()
            default: spot.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: random(), dy: random())))
            }
            taps += 1
            XCTAssertNotEqual(app.state, .notRunning, "crashed after \(taps) taps, seed \(seed)")
            // A link or Apple's settings took over.
            if app.state != .runningForeground { app.activate() }
        }
        shoot("random-\(seed)")
        app.terminate()
        launch(again: true)
        XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 12), "it still opens")
    }
}
