import StoreKitTest
import XCTest

/// Walks through the app like a person and keeps a picture of every step.
final class WalkthroughTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-freshStart"]
        for name in ["DEMO_PHOTO", "DEMO_PAPER"] { app.launchEnvironment[name] = ProcessInfo.processInfo.environment[name] ?? "" }
    }

    private func keep(_ name: String) {
        sleep(1)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "screen-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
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

    private func answerSystemQuestion() {
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for title in ["Allow", "OK", "Allow While Using App"] where home.buttons[title].waitForExistence(timeout: 2) {
            home.buttons[title].tap()
            return
        }
    }

    private func open() {
        app.launch()
        tap("Choose a picture")
        see("Pictures")
    }

    /// A built-in picture from the first open to a saved drawing, stopping halfway to come back later.
    func testFirstDrawing() {
        app.launch()
        XCTAssertTrue(app.buttons["Choose a picture"].waitForExistence(timeout: 12))
        keep("01-welcome")
        app.buttons["Choose a picture"].tap()
        see("Pictures")
        keep("02-pictures")
        tap("Amaryllis")
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 8))
        keep("03-look-lines")
        tap("Shading")
        keep("04-look-shading")
        tap("Photo")
        keep("05-look-photo")
        tap("Lines")
        sleep(1)
        tap("Put it on my paper")
        see("Rest your phone above the paper")
        keep("06-stand")
        tap("Open the camera")
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
        keep("07-place")
        app.swipeLeft(velocity: .slow)
        app.pinch(withScale: 1.4, velocity: 1)
        keep("08-moved-by-hand")
        tap("Reset")
        tap("Lock it here")
        keep("09-locked")
        sleep(1)
        keep("10-tracing")
        app.descendants(matching: .any)["peek"].firstMatch.press(forDuration: 1)
        tap("Back")
        see("Keep going")
        keep("11-keep-going")
        tap("Continue Amaryllis")
        tap("Lock it here")
        tap("Finish")
        see("You drew that")
        keep("12-finished")
        tap("Save")
        answerSystemQuestion()
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 12))
        tap("Done")
        see("Pictures")
        XCTAssertFalse(app.staticTexts["Keep going"].exists, "a finished drawing is no longer waiting")
    }

    /// The paper is knocked. Line up has to put the guide back over it.
    func testBump() {
        app.launchArguments.append("-bump")
        open()
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Open the camera")
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
        tap("Lock it here")
        see("Your phone moved a little")
        keep("13-bump")
        tap("Line up")
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 12), "it should lock again by itself")
        keep("14-lined-up")
    }

    /// Three own photos are free. The fourth shows the paid screen, and paying carries on with that photo.
    func testOwnPhotosAndPaying() throws {
        let store = try SKTestSession(configurationFileNamed: "OntoPaper")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
        open()
        for turn in 1...3 {
            app.buttons["myPhoto"].tap()
            XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 15))
            if turn == 1 { keep("15-my-photo") }
            tap("Put it on my paper")
            if turn == 1 { tap("Open the camera") }
            tap("Lock it here")
            XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 5))
            if turn == 1 { keep("16-my-photo-tracing") }
            tap("Back")
            see("Pictures")
        }
        app.buttons["myPhoto"].tap()
        see("This one is ready to trace")
        keep("17-paid-screen")
        tap("Not now")
        app.buttons["myPhoto"].tap()
        see("This one is ready to trace")
        app.buttons["buy"].tap()
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 20), "carries on with the photo")
        tap("Back to pictures")
        keep("18-pictures-paid")
        store.clearTransactions()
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
        keep("19-finished-time-lapse")
    }

    func testSettingsAndLockedPicture() {
        open()
        for name in ["Fruit", "Birds", "Sea life"] {
            tap(name)
            keep("20-pictures-\(name.lowercased().replacingOccurrences(of: " ", with: "-"))")
        }
        app.buttons.matching(NSPredicate(format: "label ENDSWITH ', locked'")).firstMatch.tap()
        see("This one is ready to trace")
        keep("25-paid-for-a-picture")
        tap("Not now")
        tap("Settings")
        see("Guide color")
        keep("21-settings")
        tap("Help")
        keep("22-help")
        tap("Close")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Unlock everything'")).firstMatch.tap()
        see("Trace anything you like")
        keep("23-paid-from-settings")
        tap("Not now")
    }

    func testCameraRefused() {
        app.launchArguments.append("-cameraRefused")
        open()
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Open the camera")
        see("The camera is off")
        keep("24-camera-off")
        tap("Back to pictures")
        see("Pictures")
    }
}
