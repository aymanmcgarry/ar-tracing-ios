import StoreKitTest
import XCTest

/// Uses the app from start to end, the way someone at a kitchen table would, and photographs each step.
final class TracingStoryTests: XCTestCase {
    private lazy var app = XCUIApplication()
    private var switches = ["-freshStart"]

    override func setUpWithError() throws { continueAfterFailure = false }

    private func launch() {
        app.launchArguments = switches
        let given = ProcessInfo.processInfo.environment
        app.launchEnvironment = given.filter { $0.key.hasPrefix("DEMO_") }
        app.launch()
    }

    private func shoot(_ step: String) {
        sleep(1)
        let picture = XCTAttachment(screenshot: app.windows.firstMatch.screenshot(), quality: .original)
        picture.name = "step-" + step
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 12), "no button called \(name)", file: file, line: line)
        // A page on top of another can have the same button, such as Close.
        let button = app.buttons.matching(identifier: name).allElementsBoundByIndex.last { $0.isHittable }
        (button ?? app.buttons[name].firstMatch).tap()
    }

    private func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[text].firstMatch.waitForExistence(timeout: 12), "can't see \(text)", file: file, line: line)
    }

    /// iOS asks by itself, outside the app.
    private func allowSaving() {
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }

    private func open() {
        launch()
        tap("Choose a picture")
        see("Pictures")
    }

    /// A built-in picture from the first open to a saved drawing, stopping halfway to come back later.
    func testFirstDrawing() {
        launch()
        XCTAssertTrue(app.buttons["Choose a picture"].waitForExistence(timeout: 12))
        shoot("01-welcome")
        app.buttons["Choose a picture"].tap()
        see("Pictures")
        shoot("02-pictures")
        tap("Amaryllis")
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 8))
        shoot("03-look-lines")
        tap("Shading")
        shoot("04-look-shading")
        tap("Photo")
        shoot("05-look-photo")
        tap("Lines")
        sleep(1)
        tap("Put it on my paper")
        see("Rest your phone above the paper")
        shoot("06-stand")
        tap("Open the camera")
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
        shoot("07-place")
        app.swipeLeft(velocity: .slow)
        app.pinch(withScale: 1.4, velocity: 1)
        shoot("08-moved-by-hand")
        tap("Reset")
        tap("Lock it here")
        shoot("09-locked")
        sleep(1)
        shoot("10-tracing")
        app.descendants(matching: .any)["peek"].firstMatch.press(forDuration: 1)
        tap("Back")
        see("Keep going")
        shoot("11-keep-going")
        tap("Continue Amaryllis")
        tap("Lock it here")
        tap("Finish")
        see("You drew that")
        shoot("12-finished")
        tap("Save")
        allowSaving()
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 12))
        tap("Done")
        see("Pictures")
        XCTAssertFalse(app.staticTexts["Keep going"].exists, "a finished drawing is no longer waiting")
    }

    /// The paper is knocked. Line up has to put the guide back over it.
    func testBump() {
        switches.append("-bump")
        open()
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Open the camera")
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
        tap("Lock it here")
        see("Your phone moved a little")
        shoot("13-bump")
        tap("Line up")
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 12), "it should lock again by itself")
        shoot("14-lined-up")
    }

    /// Three own photos are free. The fourth shows the paid screen, and paying carries on with that photo.
    func testOwnPhotosAndPaying() throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.clearTransactions()
        bank.disableDialogs = true
        open()
        for turn in 1...3 {
            app.buttons["myPhoto"].tap()
            XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 15))
            if turn == 1 { shoot("15-my-photo") }
            tap("Put it on my paper")
            if turn == 1 { tap("Open the camera") }
            tap("Lock it here")
            XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 5))
            if turn == 1 { shoot("16-my-photo-tracing") }
            tap("Back")
            see("Pictures")
        }
        app.buttons["myPhoto"].tap()
        see("This one is ready to trace")
        shoot("17-paid-screen")
        tap("Not now")
        app.buttons["myPhoto"].tap()
        see("This one is ready to trace")
        app.buttons["buy"].tap()
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 20), "carries on with the photo")
        tap("Back to pictures")
        shoot("18-pictures-paid")
        bank.clearTransactions()
    }

    func testTimeLapse() {
        open()
        tap("Settings")
        XCTAssertTrue(app.switches["Make a time-lapse"].waitForExistence(timeout: 5))
        app.switches["Make a time-lapse"].coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertEqual(app.switches["Make a time-lapse"].value as? String, "1")
        tap("Close")
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Open the camera")
        tap("Lock it here")
        sleep(7)
        tap("Finish")
        see("You drew that")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Time-lapse, '")).firstMatch.waitForExistence(timeout: 5))
        shoot("19-finished-time-lapse")
    }

    func testSettingsAndLockedPicture() {
        open()
        for name in ["Fruit", "Birds", "Sea life"] {
            tap(name)
            shoot("20-pictures-\(name.lowercased().replacingOccurrences(of: " ", with: "-"))")
        }
        app.buttons.matching(NSPredicate(format: "label ENDSWITH ', locked'")).firstMatch.tap()
        see("This one is ready to trace")
        shoot("25-paid-for-a-picture")
        tap("Not now")
        tap("Settings")
        see("Guide color")
        shoot("21-settings")
        tap("Help")
        shoot("22-help")
        tap("Close")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Unlock everything'")).firstMatch.tap()
        see("Trace anything you like")
        shoot("23-paid-from-settings")
        tap("Not now")
    }

    func testWithoutTheCamera() {
        switches.append("-cameraRefused")
        open()
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Open the camera")
        see("The camera is off")
        shoot("24-camera-off")
        tap("Back to pictures")
        see("Pictures")
    }
}
