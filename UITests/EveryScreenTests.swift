import XCTest

/// Goes past every screen once, for Apple's accessibility check and again with the largest text.
final class EveryScreenTests: HandsOnTests {
    private func visitAll(_ look: (String) throws -> Void) rethrows {
        launch()
        XCTAssertTrue(app.buttons["Choose a picture"].waitForExistence(timeout: 12))
        try look("welcome")
        tap("Choose a picture")
        see("Pictures")
        sleep(1)
        try look("pictures")
        buttons(starting: "New this month").tap()
        see("New every month")
        sleep(1)
        try look("months")
        tap("Close")
        for _ in 0..<8 where !(lockedPicture.exists && lockedPicture.isHittable) { app.swipeUp(velocity: .slow) }
        lockedPicture.tap()
        see("This one is ready to trace")
        try look("paid")
        tap("Not now")
        for _ in 0..<8 where !app.buttons["Settings"].isHittable { app.swipeDown() }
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
        for _ in 0..<4 where !app.buttons["Close"].isHittable { app.swipeDown() }
        tap("Close")
        reach("Amaryllis")
        tap("Amaryllis")
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 8))
        sleep(1)
        try look("look")
        tap("Put it on my paper")
        see("Rest your phone above the paper")
        try look("stand")
        tap("Open the camera")
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
        try look("place")
        tap("Lock it here")
        sleep(2)
        try look("locked")
        tap("Back")
        see("Keep going")
        try look("keep-going")
        tap("Continue Amaryllis")
        tap("Lock it here")
        tap("Finish")
        see("You drew that")
        try look("finished")
        app.terminate()

        switches = ["-freshStart", "-bump"]
        open()
        reach("Amaryllis")
        putOnPaper("Amaryllis")
        tap("Lock it here")
        see("Your phone moved a little")
        try look("moved")
        app.terminate()

        switches = ["-freshStart", "-cameraRefused"]
        open()
        reach("Amaryllis")
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Open the camera")
        see("The camera is off")
        try look("camera-off")
    }

    private func reach(_ name: String) {
        for _ in 0..<8 where !(app.buttons[name].firstMatch.exists && app.buttons[name].firstMatch.isHittable) { app.swipeUp(velocity: .slow) }
    }

    func testAppleFindsNothingHardToUse() throws {
        var found: [String] = []
        try visitAll { screen in
            try app.performAccessibilityAudit { issue in
                found.append("\(screen): \(issue.compactDescription) | \(issue.element?.label ?? "?") | \(issue.element.map { "\($0.elementType.rawValue) \($0.frame)" } ?? "")")
                return true
            }
        }
        let list = XCTAttachment(string: found.joined(separator: "\n"))
        list.name = "step-accessibility"
        list.lifetime = .keepAlways
        add(list)
        XCTAssertTrue(found.isEmpty, found.joined(separator: " ## "))
    }

    /// Dark mode at the same time: the app keeps its own colors, so nothing may turn unreadable.
    func testLargestTextInDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        switches += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        visitAll { shoot("big-" + $0) }
    }
}
