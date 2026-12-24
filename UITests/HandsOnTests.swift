import XCTest

/// What a person can do with the app, in words the tests read well with.
class HandsOnTests: XCTestCase {
    lazy var app = XCUIApplication()
    var switches = ["-freshStart"]
    /// The app thinks it is this day, so that the pictures of the month don't depend on when the tests run.
    var day = "2027-03-10"

    override func setUpWithError() throws { continueAfterFailure = false }

    func launch(again: Bool = false) {
        app.launchArguments = again ? switches.filter { $0 != "-freshStart" } : switches
        let given = ProcessInfo.processInfo.environment
        app.launchEnvironment = given.filter { $0.key.hasPrefix("DEMO_") }
        app.launchEnvironment["DEMO_DAY"] = day
        app.launch()
    }

    func shoot(_ step: String) {
        sleep(1)
        let picture = XCTAttachment(screenshot: app.windows.firstMatch.screenshot(), quality: .original)
        picture.name = "step-" + step
        picture.lifetime = .keepAlways
        add(picture)
    }

    func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 12), "no button called \(name)", file: file, line: line)
        // A page on top of another can have the same button, such as Close.
        let button = app.buttons.matching(identifier: name).allElementsBoundByIndex.last { $0.isHittable }
        (button ?? app.buttons[name].firstMatch).tap()
    }

    func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[text].firstMatch.waitForExistence(timeout: 12), "can't see \(text)", file: file, line: line)
    }

    /// iOS asks by itself, outside the app.
    func answerApple(_ button: String) {
        let answer = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons[button]
        if answer.waitForExistence(timeout: 5) { answer.tap() }
    }

    func buttons(starting words: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", words)).firstMatch }
    var lockedPicture: XCUIElement { app.buttons.matching(NSPredicate(format: "label ENDSWITH ', locked'")).firstMatch }
    var guide: XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Guide picture'")).firstMatch }

    /// From the pictures to the camera, with the guide not locked yet.
    func putOnPaper(_ picture: String) {
        tap(picture)
        tap("Put it on my paper")
        if app.buttons["Open the camera"].waitForExistence(timeout: 3) { tap("Open the camera") }
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
    }

    func open() {
        launch()
        tap("Choose a picture")
        see("Pictures")
    }
}
