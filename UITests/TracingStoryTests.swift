import StoreKit
import StoreKitTest
import XCTest

extension SKTestSession {
    /// Apple's test store lists a payment a moment after the app has heard of it.
    @MainActor
    func firstPayment() async throws -> SKTestTransaction {
        for _ in 0..<100 where allTransactions().isEmpty { try await Task.sleep(for: .milliseconds(100)) }
        return try XCTUnwrap(allTransactions().first)
    }
}

/// Uses the app from start to end, the way someone at a kitchen table would, and photographs each step.
final class TracingStoryTests: HandsOnTests {
    /// A built-in picture from the first open to a saved drawing, stopping halfway to come back later.
    /// The page with the price comes up by itself once: after that first drawing, and never again.
    func testFirstDrawing() throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        launch()
        XCTAssertTrue(app.buttons["Choose a picture"].waitForExistence(timeout: 12))
        XCTAssertFalse(isAsked, "nobody is asked for a permission before it is needed")
        shoot("01-welcome")
        fits("Choose a picture")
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
        tap("Continue")
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
        shoot("07-place")
        let middle = guide.frame
        app.swipeLeft(velocity: .slow)
        shoot("08-moved-by-hand")
        XCTAssertLessThan(guide.frame.midX, middle.midX - 20)
        app.pinch(withScale: 1.4, velocity: 1)
        XCTAssertGreaterThan(guide.frame.width, middle.width * 1.1)
        tap("Reset")
        sleep(1)
        XCTAssertEqual(guide.frame.midX, middle.midX, accuracy: 2)
        XCTAssertEqual(guide.frame.width, middle.width, accuracy: 2)
        tap("Lock it here")
        shoot("09-locked")
        sleep(1)
        shoot("10-tracing")
        let spot = guide.frame
        app.swipeLeft(velocity: .slow)
        app.pinch(withScale: 1.4, velocity: 1)
        XCTAssertEqual(guide.frame, spot, "a locked picture doesn't move")
        app.descendants(matching: .any)["peek"].firstMatch.press(forDuration: 1)
        tap("Back")
        see("Keep going")
        shoot("11-keep-going")
        tap("Continue Amaryllis")
        tap("Lock it here")
        tap("Finish")
        see("You drew that")
        shoot("12-finished")
        fits("Save")
        fits("Share")
        tap("Save")
        answerApple("Allow")
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 40))
        tap("Done")
        see("What will you trace next?")
        XCTAssertTrue(app.buttons["Close"].isHittable, "nobody has to look for the way out")
        shoot("37-price-once")
        tap("Close")
        see("You drew that")
        tap("Done")
        see("Pictures")
        XCTAssertFalse(app.staticTexts["Keep going"].exists, "a finished drawing is no longer waiting")
        app.terminate()
        launch(again: true)
        putOnPaper("Amaryllis")
        tap("Lock it here")
        tap("Finish")
        see("You drew that")
        tap("Done")
        see("Pictures")
        XCTAssertFalse(app.staticTexts["What will you trace next?"].exists)
    }

    /// Someone new gets a picture onto their paper within two minutes, waiting included.
    func testAPictureIsOnThePaperWithinTwoMinutes() {
        let began = Date.now
        launch()
        tap("Choose a picture")
        putOnPaper("Amaryllis")
        tap("Lock it here")
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 8))
        XCTAssertLessThan(Date.now.timeIntervalSince(began), 120)
    }

    /// The paper is knocked. Line up has to put the guide back over it.
    func testBump() {
        switches.append("-bump")
        open()
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Continue")
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
        tap("Lock it here")
        see("Your phone moved a little", patience: 40)
        shoot("13-bump")
        tap("Line up")
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 12), "it should lock again by itself")
        shoot("14-lined-up")
    }

    /// Three own photos are free. The fourth shows the paid screen, and paying carries on with that photo.
    func testOwnPhotosAndPaying() throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        open()
        for turn in 1...3 {
            XCTAssertTrue(app.buttons["myPhoto"].label.contains("\(4 - turn) left for free"), app.buttons["myPhoto"].label)
            app.buttons["myPhoto"].tap()
            XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 15))
            if turn == 1 { shoot("15-my-photo") }
            tap("Put it on my paper")
            if turn == 1 { tap("Continue") }
            tap("Lock it here")
            XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 5))
            if turn == 1 { shoot("16-my-photo-tracing") }
            tap("Back")
            see("Pictures")
        }
        XCTAssertTrue(app.buttons["myPhoto"].label.contains("Free photos used"), app.buttons["myPhoto"].label)
        app.buttons["myPhoto"].tap()
        see("Trace this one with Full Shelf")
        see("Your 3 free photos are used.")
        let colors = pricePicture()
        XCTAssertGreaterThan(colors.red, 0.1, "their photo, half of it on red")
        XCTAssertLessThan(colors.blue, 0.02)
        shoot("17-paid-screen")
        tap("Not now")
        app.buttons["myPhoto"].tap()
        see("Trace this one with Full Shelf")
        tapPrice()
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 20), "carries on with the photo")
        tap("Back to pictures")
        shoot("18-pictures-paid")
        tap("Settings")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Renews '")).firstMatch.waitForExistence(timeout: 8))
        shoot("30-settings-with-plan")
        let before = XCUIScreen.main.screenshot().pngRepresentation
        tap("Manage subscription")
        sleep(4)
        // iOS 27 sometimes shows nothing. testThePageToCancelDoesNotCome is about that.
        if #unavailable(iOS 27) { XCTAssertNotEqual(XCUIScreen.main.screenshot().pngRepresentation, before, "Apple's page") }
        shoot("31-manage-subscription")
        app.terminate()
        bank.clearTransactions()
    }

    /// What the picture at the top of the price page is made of, as shares of its area. VoiceOver leaves it out, so this looks at the screen.
    private func pricePicture() -> (red: Double, blue: Double, other: Double) {
        sleep(1)
        guard let whole = app.windows.firstMatch.screenshot().image.cgImage else { return (0, 0, 0) }
        let (columns, rows) = (60, 60)
        var bytes = [UInt8](repeating: 0, count: columns * rows * 4)
        // The page's own top sixth, below the clock and above the words.
        let top = CGRect(x: 0, y: Double(whole.height) * 0.09, width: Double(whole.width), height: Double(whole.height) * 0.16)
        guard let picture = whole.cropping(to: top), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let canvas = CGContext(data: &bytes, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: columns * 4, space: space,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return (0, 0, 0) }
        canvas.draw(picture, in: CGRect(x: 0, y: 0, width: columns, height: rows))
        var (red, blue, plain) = (0.0, 0.0, 0.0)
        for spot in 0..<columns * rows {
            let (r, g, b) = (Int(bytes[spot * 4]), Int(bytes[spot * 4 + 1]), Int(bytes[spot * 4 + 2]))
            if abs(r - 0x8D) < 14, abs(g - 0xB8) < 14, b > 240 { blue += 1 } else if r > 235, g < 110, b < 100 { red += 1 } else if r > 235, g > 225, b > 200 { plain += 1 }
        }
        let all = Double(columns * rows)
        return (red / all, blue / all, 1 - (red + blue + plain) / all)
    }

    private var price: XCUIElement { app.descendants(matching: .any)["price"].firstMatch }

    /// The newest pictures, from the shelf to one of them.
    func testNewEveryMonth() {
        open()
        shoot("32-pictures-with-new-ones")
        XCTAssertFalse(app.buttons["Butterflies"].exists, "nothing that isn't in this version")
        buttons(starting: "New pictures: Hummingbirds").tap()
        see("Every month an app update brings 10 new pictures. They are part of Full Shelf.")
        see("Hummingbirds")
        shoot("33-new-every-month")
        XCTAssertFalse(app.staticTexts["Coming"].exists)
        for _ in 0..<4 where !lockedPicture.isHittable { app.swipeUp(velocity: .slow) }
        lockedPicture.tap()
        see("Trace this one with Full Shelf")
        XCTAssertTrue(app.staticTexts["All 130 pictures"].exists)
        tap("Not now")
    }

    /// A hand draws and leaves. The guide steps aside without a touch, comes back, and can be told to stay.
    func testLiftToLook() {
        switches.append("-hand")
        open()
        putOnPaper("Amaryllis")
        XCTAssertFalse(app.switches["Lift to look"].exists, "only once the picture is locked")
        tap("Lock it here")
        shoot("41-lift-to-look")
        XCTAssertTrue(app.staticTexts["Guide hidden"].waitForExistence(timeout: 30), "the hand left")
        shoot("42-hand-away")
        XCTAssertTrue(app.staticTexts["Guide hidden"].waitForNonExistence(timeout: 8), "and the guide is back")
        app.switches["Lift to look"].firstMatch.tap()
        XCTAssertFalse(app.staticTexts["Guide hidden"].waitForExistence(timeout: 16), "switched off, it stays")
        shoot("43-lift-to-look-off")
        tap("Finish")
        see("You drew that")
    }

    /// Drawing part by part, with either hand, from the first part to the last.
    func testPartByPart() {
        open()
        putOnPaper("Amaryllis")
        XCTAssertFalse(app.buttons["Part by part"].exists, "only once the picture is locked")
        tap("Lock it here")
        for (hand, name) in [("Right hand", "right"), ("Left hand", "left")] {
            tap("Part by part")
            XCTAssertTrue(app.buttons[hand].waitForExistence(timeout: 5))
            if name == "right" { shoot("38-which-hand") }
            tap(hand)
            see("Part 1 of 6")
            XCTAssertFalse(app.buttons["Previous part"].isEnabled)
            shoot("39-part-1-\(name)")
            tap("Next part")
            see("Part 2 of 6")
            shoot("40-part-2-\(name)")
            for _ in 0..<4 { tap("Next part") }
            see("Part 6 of 6")
            XCTAssertFalse(app.buttons["Next part"].isEnabled)
            tap("Whole picture")
            XCTAssertTrue(app.buttons["Part by part"].waitForExistence(timeout: 5))
        }
        tap("Part by part")
        tap("Right hand")
        tap("Finish")
        see("You drew that")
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
        tap("Continue")
        tap("Lock it here")
        XCTAssertTrue(app.staticTexts["Filming time-lapse"].waitForExistence(timeout: 5), "filming must be visible")
        shoot("26-filming")
        sleep(6)
        tap("Finish")
        see("You drew that")
        XCTAssertTrue(buttons(starting: "Time-lapse, 1 second").waitForExistence(timeout: 5))
        XCTAssertTrue(buttons(starting: "Time-lapse, ").label.contains("1 minute of drawing"), buttons(starting: "Time-lapse, ").label)
        shoot("19-finished-time-lapse")
    }

    func testSettingsAndLockedPicture() {
        open()
        for name in ["Fruit", "Birds", "Sea life"] {
            tap(name)
            shoot("20-pictures-\(name.lowercased().replacingOccurrences(of: " ", with: "-"))")
        }
        lockedPicture.tap()
        see("Trace this one with Full Shelf")
        shoot("25-paid-for-a-picture")
        tap("Not now")
        tap("Settings")
        see("Guide color")
        shoot("21-settings")
        checkRows(hasPlan: false)
        tap("Help")
        shoot("22-help")
        tap("Close")
        buttons(starting: "Full Shelf").tap()
        see("Trace anything you like")
        shoot("23-paid-from-settings")
        tap("Not now")
    }

    /// One tap, every time. While lines were being broken, this tap sometimes did nothing, and nobody knew whether that was the simulator or the app.
    func testSettingsOpenEveryTime() {
        continueAfterFailure = true
        for turn in 1...12 {
            launch()
            tap("Choose a picture")
            see("Pictures")
            tap("Settings")
            if app.staticTexts["Guide color"].waitForExistence(timeout: 8) { continue }
            shoot("60-no-settings-\(turn)")
            print("NO SETTINGS in turn \(turn), state \(app.state.rawValue)\n\(app.debugDescription)")
            app.buttons["Settings"].firstMatch.tap()
            let later = app.staticTexts["Guide color"].waitForExistence(timeout: 8)
            shoot("61-second-tap-\(turn)")
            XCTFail("turn \(turn): Settings stayed away. After a second tap: \(later ? "open" : "still away")")
        }
    }

    /// The words nobody taps on are easy to lose without noticing. Settings, Help, Privacy, the price page and the finished page.
    func testEveryPageSaysAllOfIt() throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        func says(_ words: String..., line: UInt = #line) {
            for part in words {
                let text = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
                XCTAssertTrue(text.waitForExistence(timeout: 5), "nowhere to be read: \(part)", line: line)
            }
        }
        func leads(_ link: String, line: UInt = #line) {
            XCTAssertTrue(app.links[link].exists || app.buttons[link].exists, "no link called \(link)", line: line)
        }
        open()
        tap("Settings")
        // A simulator that has just started loses a tap here. testSettingsAndLockedPicture doesn't get this second try.
        if !app.staticTexts["Guide color"].waitForExistence(timeout: 5), app.buttons["Settings"].isHittable { tap("Settings") }
        says("Settings", "Guide color", "Make a time-lapse", "Onto Paper 1.")
        see("Settings")
        let colors = ["Red", "Blue", "Green", "Pink", "Black"]
        XCTAssertTrue(app.buttons["Red"].isSelected, "until they pick another")
        for color in colors.reversed() {
            tap(color)
            XCTAssertEqual(colors.filter { app.buttons[$0].isSelected }, [color], "the one they picked, and no other")
        }
        tap("Help")
        // The row in Settings behind it is called Help, too.
        XCTAssertTrue(app.staticTexts.matching(identifier: "Help").allElementsBoundByIndex.contains { $0.isHittable }, "the title")
        says("won’t stay on the paper", "Rest it on something steady", "can’t see the whole page", "Raise the phone a little", "looks blurry", "phone is too close",
             "too busy, or too few", "Move the Detail slider", "stop and finish later", "Your drawing waits at the top", "How do free photos count", "when you first lock it",
             "What is in Full Shelf", "10 new ones every month", "How do I cancel", "tap Manage subscription, or open Settings", "when my plan ends", "Nothing is deleted",
             "My payment didn’t work", "check your payment method")
        leads("Write to us")
        leads("Help on the web")
        tap("Close")
        tap("Privacy: nothing leaves your phone")
        says("Nothing leaves your phone", "no account, no ads and no tracking", "The camera shows your paper", "sees only that one photo", "Unfinished drawings", "Apple handles payments")
        leads("Read this on the web")
        tap("Close")
        buttons(starting: "Full Shelf").tap()
        // The row in Settings behind this page has the same words, but no finger reaches it.
        XCTAssertTrue(app.staticTexts.matching(identifier: "Full Shelf").allElementsBoundByIndex.contains { $0.isHittable }, "the name of the plan")
        let flower = pricePicture()
        XCTAssertGreaterThan(flower.blue, 0.1, "the flower, half of it on blue")
        XCTAssertGreaterThan(flower.other, 0.05, "and the flower itself")
        says("Trace anything you like", "All 130 pictures", "10 new pictures every month", "As many of your own photos as you like")
        for button in ["Not now", "Restore", "Terms", "Privacy"] { XCTAssertTrue(app.buttons[button].exists, button) }
        if !price.waitForExistence(timeout: 12), app.buttons["buy"].label == "Try again" { tapPrice() }
        XCTAssertTrue(price.waitForExistence(timeout: 60))
        XCTAssertTrue(price.label.contains("4.99") && price.label.contains("a month"), price.label)
        says("Renews every month until you cancel.")
        fits("Not now")
        tap("Not now")
        let row = buttons(starting: "Full Shelf").staticTexts
        XCTAssertGreaterThan(row.element(boundBy: 1).frame.minX, row.element(boundBy: 0).frame.maxX, "the price beside the name")
        XCTAssertGreaterThan(row.element(boundBy: 1).frame.maxX, buttons(starting: "Full Shelf").frame.maxX - 2, "at the end of the row")
        tap("Close")
        putOnPaper("Amaryllis")
        tap("Lock it here")
        tap("Finish")
        says("You drew that", "Photo of your drawing", "Time-lapse next time", "A short video of your drawing")
        for button in ["Keep drawing", "Done", "Save", "Share"] { XCTAssertTrue(app.buttons[button].exists, button) }
        tap("Done")
        see("Pictures")
        XCTAssertFalse(app.staticTexts["What will you trace next?"].exists, "they saw the price in Settings already")
    }

    /// Every row Settings should have. Without a plan there is nothing to manage.
    private func checkRows(hasPlan: Bool, line: UInt = #line) {
        for row in ["How to rest your phone", "Restore subscription", "Help", "Send feedback", "Privacy: nothing leaves your phone"] {
            XCTAssertTrue(app.buttons[row].exists, row, line: line)
        }
        XCTAssertEqual(app.buttons["Manage subscription"].exists, hasPlan, "Manage subscription", line: line)
    }

    func testWithoutTheCamera() {
        switches.append("-cameraRefused")
        open()
        tap("Amaryllis")
        tap("Put it on my paper")
        tap("Continue")
        see("The camera is off")
        shoot("24-camera-off")
        fits("Open iPhone Settings")
        fits("Back to pictures")
        tap("Back to pictures")
        see("Pictures")
    }

    /// Swiped away in the middle of a drawing.
    func testClosedHalfway() {
        open()
        putOnPaper("Amaryllis")
        let start = guide.frame
        app.swipeUp(velocity: .slow)
        let spot = guide.frame
        XCTAssertLessThan(spot.midY, start.midY - 20, "it moved, so there is something to remember")
        tap("Lock it here")
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 5))
        app.terminate()
        launch(again: true)
        see("Keep going")
        tap("Continue Amaryllis")
        XCTAssertTrue(app.buttons["Lock it here"].waitForExistence(timeout: 8))
        sleep(1)
        XCTAssertEqual(guide.frame.midY, spot.midY, accuracy: 2)
        XCTAssertEqual(guide.frame.width, spot.width, accuracy: 2)
    }

    /// A call comes in halfway. Back in the app, the camera is on again and the drawing can be finished.
    func testAwayAndBack() {
        open()
        putOnPaper("Amaryllis")
        XCUIDevice.shared.press(.home)
        sleep(3)
        app.activate()
        // Without a running camera there is nothing to lock on.
        let isBack = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: app.buttons["Lock it here"])
        wait(for: [isBack], timeout: 12)
        tap("Lock it here")
        XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 5))
        // The page is looked at a second after locking. Without that there is nothing to compare with.
        sleep(4)
        XCUIDevice.shared.press(.home)
        sleep(3)
        app.activate()
        sleep(3)
        XCTAssertFalse(app.staticTexts["Your phone moved a little"].exists, "nothing moved")
        tap("Finish")
        // Right after the Home Screen, the simulator itself was busy once and a tap never reached the app.
        if !app.staticTexts["You drew that"].waitForExistence(timeout: 6) { tap("Finish") }
        see("You drew that")
    }

    /// Quick double taps must do one thing, and never press what comes up next.
    func testDoubleTaps() {
        app.resetAuthorizationStatus(for: .photos)
        launch()
        app.buttons["Choose a picture"].doubleTap()
        see("Pictures")
        sleep(1)
        XCTAssertFalse(app.buttons["Put it on my paper"].exists || app.buttons["buy"].exists)
        app.buttons["Amaryllis"].doubleTap()
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 8))
        sleep(1)
        app.buttons["Put it on my paper"].doubleTap()
        see("Rest your phone above the paper")
        sleep(1)
        XCTAssertTrue(app.buttons["Continue"].exists)
        app.buttons["Continue"].doubleTap()
        sleep(2)
        XCTAssertTrue(app.buttons["Lock it here"].exists)
        app.buttons["Lock it here"].doubleTap()
        sleep(1)
        app.buttons["Finish"].doubleTap()
        see("You drew that")
        sleep(1)
        app.buttons["Save"].doubleTap()
        answerApple("Allow")
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 40))
    }

    /// Everything the other stories walk past.
    func testTheOtherButtons() throws {
        // Without a test store, Restore waits for someone to sign in.
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        open()
        tap("Amaryllis")
        tap("Mirror")
        let detail = app.descendants(matching: .any)["Detail"].firstMatch
        let before = detail.value as? String
        detail.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertNotEqual(detail.value as? String, before)
        tap("Put it on my paper")
        tap("Back")
        tap("Put it on my paper")
        tap("Continue")
        tap("Turn the light on")
        tap("Turn the light off")
        tap("Lock it here")
        tap("Locked in place")
        tap("Lock it here")
        tap("Finish")
        tap("Keep drawing")
        tap("Lock it here")
        tap("Finish")
        tap("Share")
        XCTAssertTrue(app.otherElements["ActivityListView"].firstMatch.waitForExistence(timeout: 12), "Apple's share sheet")
        let shut = app.buttons["header.closeButton"].firstMatch
        if shut.waitForExistence(timeout: 3) { shut.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap() }
        XCTAssertTrue(app.otherElements["ActivityListView"].firstMatch.waitForNonExistence(timeout: 8))
        tap("Keep drawing")
        tap("Lock it here")
        tap("Back")
        tap("Remove Amaryllis")
        tap("Remove")
        XCTAssertTrue(app.staticTexts["Keep going"].waitForNonExistence(timeout: 5))
        tap("Settings")
        tap("Blue")
        XCTAssertTrue(app.buttons["Blue"].isSelected)
        tap("How to rest your phone")
        tap("Got it")
        tap("Privacy: nothing leaves your phone")
        see("Nothing leaves your phone")
        XCTAssertTrue(app.links["Read this on the web"].exists || app.buttons["Read this on the web"].exists)
        tap("Close")
        tap("Restore subscription")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue(app.alerts.firstMatch.label.contains("No running plan"))
        app.alerts.buttons["OK"].tap()
        tap("Close")
        see("Pictures")
    }

    func testSavingRefused() {
        app.resetAuthorizationStatus(for: .photos)
        open()
        putOnPaper("Amaryllis")
        tap("Lock it here")
        tap("Finish")
        tap("Save")
        answerApple("Don’t Allow")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Saving is turned off'")).firstMatch.waitForExistence(timeout: 8))
        let words = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Saving is turned off'")).firstMatch
        shoot("27-saving-refused")
        // On an iPad the whole message fits on one line.
        if app.windows.firstMatch.frame.width < 600 { XCTAssertGreaterThan(words.frame.height, 50, "three lines, all of them showing") }
        XCTAssertTrue(app.buttons["Share"].isHittable, "there is another way")
        app.resetAuthorizationStatus(for: .photos)
    }

    /// No connection first, then a parent has to approve. The picture they picked is still there at the end.
    @MainActor
    func testPayingTheHardWay() async throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        bank.askToBuyEnabled = true
        try await bank.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        open()
        lockedPicture.tap()
        see("The App Store can’t be reached. Check your connection.")
        XCTAssertEqual(app.buttons["buy"].label, "Try again")
        shoot("28-paid-screen-offline")
        try await bank.setSimulatedError(nil, forAPI: .loadProducts)
        tapPrice()
        XCTAssertTrue(buttons(starting: "Subscribe").waitForExistence(timeout: 12))
        XCTAssertTrue(price.label.contains("4.99") && price.label.contains("a month"), price.label)
        XCTAssertTrue(app.staticTexts["Renews every month until you cancel."].exists)
        tapPrice()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 40))
        XCTAssertTrue(app.alerts.firstMatch.label.contains("waiting for approval"))
        shoot("29-waiting-for-approval")
        app.alerts.buttons["OK"].tap()
        try bank.approveAskToBuyTransaction(identifier: await bank.firstPayment().identifier)
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 20), "it carries on with the picture they picked")
        bank.resetToDefaultState()
        bank.clearTransactions()
    }

    private func parentalBank() throws -> SKTestSession {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        bank.askToBuyEnabled = true
        return bank
    }

    /// iOS 27 keeps a refused purchase in the list of paid ones. It must not open anything, not even after closing the app.
    @MainActor
    func testAParentSaysNo() async throws {
        var bank = try parentalBank()
        open()
        lockedPicture.tap()
        if !buttons(starting: "Subscribe").waitForExistence(timeout: 12) {
            // Right after a simulator starts, Apple's test store can still be closed and forgets what it was told.
            bank = try parentalBank()
            app.terminate()
            launch(again: true)
            see("Pictures")
            lockedPicture.tap()
        }
        XCTAssertTrue(buttons(starting: "Subscribe").waitForExistence(timeout: 20))
        tapPrice()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 40))
        app.alerts.buttons["OK"].tap()
        try bank.declineAskToBuyTransaction(identifier: await bank.firstPayment().identifier)
        XCTAssertFalse(app.buttons["Put it on my paper"].waitForExistence(timeout: 10), "a refused plan opens nothing")
        XCTAssertTrue(buttons(starting: "Subscribe").exists)
        app.terminate()
        launch(again: true)
        see("Pictures")
        sleep(3)
        lockedPicture.tap()
        see("Trace this one with Full Shelf")
        shoot("44-refused-stays-locked")
        bank.resetToDefaultState()
        bank.clearTransactions()
    }

    /// Buys the plan from a locked picture and goes back to the shelf, where nothing is locked any more.
    @MainActor
    private func subscribe(rate: SKTestSession.TimeRate? = nil) throws -> SKTestSession {
        func freshBank() throws -> SKTestSession {
            let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
            bank.resetToDefaultState()
            bank.clearTransactions()
            bank.disableDialogs = true
            if let rate { bank.timeRate = rate }
            return bank
        }
        var bank = try freshBank()
        open()
        lockedPicture.tap()
        if !buttons(starting: "Subscribe").waitForExistence(timeout: 12) {
            bank = try freshBank()
            reopen()
            lockedPicture.tap()
        }
        XCTAssertTrue(buttons(starting: "Subscribe").waitForExistence(timeout: 20))
        tapPrice()
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 40))
        tap("Back to pictures")
        see("Pictures")
        XCTAssertFalse(lockedPicture.exists, "everything is open")
        return bank
    }

    private func reopen() {
        app.terminate()
        launch(again: true)
        see("Pictures")
        sleep(3)
    }

    /// Settings names the day, before and after they cancel, and everything stays open until then.
    @MainActor
    func testACancelledPlanSaysUntilWhen() async throws {
        let bank = try subscribe()
        let payment = try await bank.firstPayment()
        let day = try XCTUnwrap(payment.expirationDate).formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "en_US")))
        func says(_ words: String) -> Bool {
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.waitForExistence(timeout: 12)
        }
        tap("Settings")
        XCTAssertTrue(says("Renews \(day)"))
        checkRows(hasPlan: true)
        try bank.disableAutoRenewForTransaction(identifier: payment.identifier)
        sleep(3)
        reopen()
        XCTAssertFalse(lockedPicture.exists, "paid until the day it ends")
        tap("Settings")
        XCTAssertTrue(says("Open until \(day)"))
        checkRows(hasPlan: true)
        shoot("46-cancelled")
        bank.resetToDefaultState()
        bank.clearTransactions()
    }

    /// iOS 27 keeps a month that Apple couldn't charge for in the list of paid ones, too.
    /// This name comes last in the alphabet for a reason: Apple's own message about the card can still lie over the app in the next test and swallow its taps.
    @MainActor
    func testWrongCardClosesThePlan() throws {
        let bank = try subscribe()
        bank.shouldEnterBillingRetryOnRenewal = true
        try bank.forceRenewalOfSubscription(productIdentifier: "ontopaper.fullshelf.monthly")
        sleep(3)
        reopen()
        XCTAssertTrue(lockedPicture.waitForExistence(timeout: 20), "an unpaid month opens nothing")
        tap("Settings")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Payment problem'")).firstMatch.waitForExistence(timeout: 12)
            || app.buttons.matching(NSPredicate(format: "label CONTAINS 'Payment problem'")).firstMatch.exists)
        shoot("45-payment-problem")
        // Help tells them to tap it.
        checkRows(hasPlan: true)
        buttons(starting: "Full Shelf").tap()
        see("Trace anything you like")
        bank.resetToDefaultState()
        bank.clearTransactions()
    }

    /// Apple's page to cancel sometimes doesn't come on iOS 27. Here it never does, so the second tap has to lead somewhere.
    @MainActor
    func testThePageToCancelDoesNotCome() throws {
        switches.append("-noPlanPage")
        let bank = try subscribe()
        tap("Settings")
        tap("Manage subscription")
        sleep(3)
        XCTAssertFalse(app.wait(for: .runningBackground, timeout: 20), "the first tap asks Apple")
        tap("Manage subscription")
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 60), "the second opens the page on the web")
        shoot("47-page-on-the-web")
        app.activate()
        see("Guide color")
        bank.resetToDefaultState()
        bank.clearTransactions()
    }

    /// On iOS 27, buying again after the plan had ended handed out the old month and sold nothing.
    @MainActor
    func testComingBackAfterThePlanEnded() async throws {
        let bank = try subscribe(rate: .oneRenewalEveryThirtySeconds)
        try bank.disableAutoRenewForTransaction(identifier: await bank.firstPayment().identifier)
        XCTAssertTrue(lockedPicture.waitForExistence(timeout: 90), "the month ran out while the app was open")
        reopen()
        XCTAssertTrue(lockedPicture.waitForExistence(timeout: 20), "the month is over")
        bank.timeRate = .realTime
        lockedPicture.tap()
        XCTAssertTrue(buttons(starting: "Subscribe").waitForExistence(timeout: 20))
        tapPrice()
        XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 40), "it can be bought again")
        bank.resetToDefaultState()
        bank.clearTransactions()
    }
}
