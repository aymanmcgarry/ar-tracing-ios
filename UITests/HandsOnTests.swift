import XCTest

/// What a person can do with the app, in words the tests read well with.
class HandsOnTests: XCTestCase {
    lazy var app = XCUIApplication()
    var switches = ["-freshStart"]
    /// Another sheet of paper for the simulator’s camera than the empty one.
    var paper: String?

    /// The tests are written in English. In another language they look for the translated words.
    var language: String?
    /// The country of the phone, where it isn't the one that comes with the language.
    var region: String?
    private lazy var words: [String: String] = ["Pictures", "Localizable"].reduce(into: [:]) { all, table in
        guard let language, let folder = Bundle(for: HandsOnTests.self).url(forResource: "Translations", withExtension: nil),
              let file = try? Data(contentsOf: folder.appending(path: "\(language).lproj/\(table).strings")),
              let read = try? PropertyListSerialization.propertyList(from: file, format: nil) as? [String: String] else { return }
        all.merge(read) { $1 }
    }

    func said(_ text: String) -> String {
        guard language != nil else { return text }
        if let whole = words[text] { return whole }
        for verb in ["Continue", "Remove"] where text.hasPrefix(verb + " ") {
            if let pattern = words[verb + " %@"] {
                let name = said(String(text.dropFirst(verb.count + 1)))
                // From right to left, iOS puts invisible marks around a name inside a sentence.
                return pattern.replacingOccurrences(of: "%@", with: language == "ar" ? "\u{2068}\(name)\u{2069}" : name)
            }
        }
        XCTFail("no \(language ?? "") words for \(text)")
        return text
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
        guard !Self.isWarm else { return }
        // On a new simulator Apple's test store refuses everything until the app has been open for a moment.
        app.launch()
        sleep(10)
        app.terminate()
        Self.isWarm = true
    }

    private static var isWarm = false

    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    /// True while iOS asks for a permission.
    var isAsked: Bool { springboard.alerts.firstMatch.exists }

    /// A question nobody answered would lie on top of the next test's pictures.
    override func tearDown() {
        for _ in 0..<3 where isAsked { springboard.alerts.buttons.firstMatch.tap() }
        super.tearDown()
    }

    func launch(again: Bool = false) {
        app.launchArguments = again ? switches.filter { $0 != "-freshStart" } : switches
        if let language { app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", region ?? language.replacingOccurrences(of: "-", with: "_")] }
        let given = ProcessInfo.processInfo.environment
        app.launchEnvironment = given.filter { $0.key.hasPrefix("DEMO_") }
        if let paper { app.launchEnvironment["DEMO_PAPER"] = paper }
        app.launch()
    }

    func shoot(_ step: String) {
        sleep(1)
        let screenshot = app.windows.firstMatch.screenshot()
        // A second copy on the Mac itself, because Xcode once crashed at the end of a run and took all pictures with it.
        try? screenshot.pngRepresentation.write(to: URL(filePath: "/tmp/onto-paper-pictures/step-\(step).png"))
        let picture = XCTAttachment(screenshot: screenshot, quality: .original)
        picture.name = "step-" + step
        picture.lifetime = .keepAlways
        add(picture)
    }

    /// A tap scrolls to a button first, so only this notices one that hangs over the bottom of the screen.
    func fits(_ english: String, file: StaticString = #filePath, line: UInt = #line) {
        let screen = app.windows.firstMatch.frame, button = app.buttons[said(english)].firstMatch.frame
        XCTAssertTrue(screen.contains(button), "\(english) is at \(button), the screen is \(screen)", file: file, line: line)
    }

    func tap(_ english: String, file: StaticString = #filePath, line: UInt = #line) {
        let name = said(english)
        // While a new screen fades in, the app ignores taps for 0.4 seconds, so that a double tap doesn't press something on it. People are slower than this test.
        if !app.buttons[name].firstMatch.exists, app.buttons[name].firstMatch.waitForExistence(timeout: 12) { usleep(600_000) }
        XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 12), "no button called \(name)", file: file, line: line)
        // A page on top of another can have the same button, such as Close.
        let button = app.buttons.matching(identifier: name).allElementsBoundByIndex.last { $0.isHittable }
        (button ?? app.buttons[name].firstMatch).tap()
    }

    /// The button with the price. The simulator loses a tap now and then, always after waiting for its own home screen.
    /// When the page looks exactly as before after three seconds, that tap never arrived.
    func tapPrice() {
        let button = app.buttons["buy"], words = button.label
        button.tap()
        sleep(3)
        if !app.alerts.firstMatch.exists, button.exists, button.isEnabled, button.label == words { button.tap() }
    }

    func see(_ english: String, file: StaticString = #filePath, line: UInt = #line, patience: Double = 12) {
        let text = said(english)
        XCTAssertTrue(app.staticTexts[text].firstMatch.waitForExistence(timeout: patience), "can't see \(text)", file: file, line: line)
    }

    /// iOS asks by itself, outside the app.
    func answerApple(_ button: String) {
        let answer = springboard.alerts.buttons.matching(identifier: button).firstMatch
        if answer.waitForExistence(timeout: 20) { answer.tap() }
    }

    func buttons(starting words: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", said(words))).firstMatch }
    /// The shelf stays in the list of things behind a page on top of it, so it is the last one a finger can reach.
    var lockedPicture: XCUIElement {
        let all = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", said("%@, locked").replacingOccurrences(of: "%@", with: "")))
        return all.allElementsBoundByIndex.last { $0.isHittable } ?? all.firstMatch
    }
    var guide: XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Guide picture'")).firstMatch }

    /// From the pictures to the camera, with the guide not locked yet.
    func putOnPaper(_ picture: String) {
        tap(picture)
        tap("Put it on my paper")
        if app.buttons[said("Continue")].waitForExistence(timeout: 3) { tap("Continue") }
        XCTAssertTrue(app.buttons[said("Lock it here")].waitForExistence(timeout: 8))
    }

    func open() {
        launch()
        tap("Choose a picture")
        // Right after a simulator starts, it can lose a tap. testFirstDrawing doesn't get this second try.
        if !app.staticTexts[said("Pictures")].firstMatch.waitForExistence(timeout: 6), app.buttons[said("Choose a picture")].exists { tap("Choose a picture") }
        see("Pictures")
    }
}

extension HandsOnTests {
    /// Goes past every screen, one after the other.
    func visitAll(_ look: (String) throws -> Void) rethrows {
        launch()
        XCTAssertTrue(app.buttons[said("Choose a picture")].waitForExistence(timeout: 12))
        try look("welcome")
        tap("Choose a picture")
        see("Pictures")
        sleep(1)
        try look("pictures")
        buttons(starting: "New pictures").tap()
        see("New every month")
        sleep(1)
        try look("months")
        tap("Close")
        for _ in 0..<8 where !(lockedPicture.exists && lockedPicture.isHittable) { app.swipeUp(velocity: .slow) }
        lockedPicture.tap()
        see("Trace this one with Full Shelf")
        try look("paid")
        tap("Not now")
        for _ in 0..<8 where !app.buttons[said("Settings")].isHittable { app.swipeDown() }
        tap("Settings")
        see("Guide color")
        try look("settings")
        for (row, page) in [("Help", "help"), ("Privacy: nothing leaves your phone", "privacy")] {
            reach(row)
            tap(row)
            sleep(1)
            try look(page)
            tap("Close")
        }
        for _ in 0..<4 where !app.buttons[said("Close")].isHittable { app.swipeDown() }
        tap("Close")
        reach("Amaryllis")
        tap("Amaryllis")
        XCTAssertTrue(app.buttons[said("Put it on my paper")].waitForExistence(timeout: 8))
        sleep(1)
        try look("look")
        tap("Put it on my paper")
        see("Rest your phone above the paper")
        try look("stand")
        tap("Continue")
        XCTAssertTrue(app.buttons[said("Lock it here")].waitForExistence(timeout: 8))
        try look("place")
        tap("Lock it here")
        sleep(2)
        try look("locked")
        tap("Part by part")
        XCTAssertTrue(app.buttons[said("Right hand")].waitForExistence(timeout: 5))
        see("Which hand do you draw with?")
        see("The parts come in an order that keeps your hand off finished lines.")
        XCTAssertTrue(app.buttons[said("Left hand")].exists)
        try look("which-hand")
        tap("Right hand")
        tap("Next part")
        sleep(1)
        try look("part")
        tap("Whole picture")
        tap("Back")
        see("Keep going")
        try look("keep-going")
        tap("Continue Amaryllis")
        tap("Lock it here")
        tap("Finish")
        see("You drew that")
        // The page fades in, and pale letters halfway look like a mistake.
        sleep(1)
        try look("finished")
        app.terminate()

        let usual = switches
        switches = usual + ["-bump"]
        open()
        reach("Amaryllis")
        putOnPaper("Amaryllis")
        tap("Lock it here")
        see("Your phone moved a little", patience: 40)
        try look("moved")
        app.terminate()

        switches = usual + ["-cameraRefused"]
        open()
        reach("Amaryllis")
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Continue")
        see("The camera is off")
        try look("camera-off")
    }

    private func reach(_ name: String) {
        for _ in 0..<8 where !(app.buttons[said(name)].firstMatch.exists && app.buttons[said(name)].firstMatch.isHittable) { app.swipeUp(velocity: .slow) }
    }
}
