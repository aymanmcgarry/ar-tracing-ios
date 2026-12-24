import XCTest
@testable import OntoPaper

final class BumpDetectorTests: XCTestCase {
    /// Feeds 25 readings a second and collects what comes out.
    private func run(_ seconds: Double, _ reading: (Double) -> (shake: Double, turned: Double)) -> [BumpDetector.Event] {
        var detector = BumpDetector()
        return stride(from: 0, to: seconds, by: 0.04).map { time in
            let now = reading(time)
            return detector.feed(time: time, shake: now.shake, turned: now.turned)
        }
    }

    private func rests(_ events: [BumpDetector.Event]) -> Int { events.filter { if case .cameToRest = $0 { true } else { false } }.count }

    func testDrawingAndTappingStayQuiet() {
        let events = run(30) { time in (time.truncatingRemainder(dividingBy: 2) < 0.08 ? 0.05 : 0.004, 0.1) }
        XCTAssertEqual(Set(events.map { "\($0)" }), ["quiet"])
    }

    func testAKnockIsReportedOnceItIsStill() throws {
        let events = run(6) { time in time > 2 && time < 2.4 ? (0.4, 2) : (0.004, time > 2 ? 1.8 : 0) }
        XCTAssertEqual(rests(events), 1)
        let at = try XCTUnwrap(events.firstIndex { if case .cameToRest = $0 { true } else { false } })
        XCTAssertEqual(Double(at) * 0.04, 3, accuracy: 0.2)
    }

    func testASlowSlideIsAlsoReported() {
        XCTAssertEqual(rests(run(8) { time in (0.01, min(time * 0.4, 1.5)) }), 1)
    }

    func testNothingWhileItKeepsMoving() {
        XCTAssertEqual(rests(run(5) { _ in (0.3, 5) }), 0)
    }
}
