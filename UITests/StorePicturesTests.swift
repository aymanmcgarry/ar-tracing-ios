import XCTest

/// The screens for the App Store page. Only runs when it is named.
final class StorePicturesTests: HandsOnTests {
    func testScreensForTheStore() {
        open()
        app.buttons["myPhoto"].tap()
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 15))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.39)).press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.39)))
        shoot("store-4-lines")
        tap("Back to pictures")
        putOnPaper("Amaryllis")
        tap("Lock it here")
        tap("Part by part")
        XCTAssertTrue(app.buttons["Right hand"].waitForExistence(timeout: 5))
        tap("Right hand")
        tap("Next part")
        shoot("store-3-parts")
        tap("Back")
        see("Pictures")
        buttons(starting: "New pictures: Hummingbirds").tap()
        shoot("store-6-new")
    }

    func testTracingForTheStore() {
        open()
        putOnPaper("Amaryllis")
        tap("Lock it here")
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 5))
        sleep(1)
        shoot("store-2-tracing")
    }

    /// Only for the layout. The real one is taken on an iPhone above real paper.
    func testHandAwayForTheStore() throws {
        paper = try XCTUnwrap(ProcessInfo.processInfo.environment["DEMO_HALF"])
        switches.append("-hand")
        open()
        putOnPaper("Amaryllis")
        tap("Lock it here")
        XCTAssertTrue(app.staticTexts["Guide hidden"].waitForExistence(timeout: 30))
        shoot("store-1-lift")
    }

    func testBumpForTheStore() {
        switches.append("-bump")
        open()
        putOnPaper("Amaryllis")
        tap("Lock it here")
        see("Your phone moved a little", patience: 40)
        shoot("store-5-bump")
    }
}
