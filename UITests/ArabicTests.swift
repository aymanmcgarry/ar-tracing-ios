import StoreKitTest
import XCTest

/// Every screen in Arabic, which runs from right to left. Each one is searched for forgotten English and for things beside the screen,
/// and photographed to be looked at by eye.
final class ArabicTests: HandsOnTests {
    override func setUpWithError() throws {
        try super.setUpWithError()
        language = "ar"
        region = "ar_SA"
    }

    func testSaudiArabia() throws { try visitAll { try look($0, as: "ar-sa") } }

    /// The same words, but 0123 instead of ٠١٢٣.
    func testEmirates() throws {
        region = "ar_AE"
        try visitAll { try look($0, as: "ar-ae") }
    }

    func testLargestLettersInDarkMode() throws {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        switches += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        try visitAll { try look($0, as: "ar-big") }
    }

    /// Back is on the right and Close on the left, the next part lies to the left, and sliders fill up from the right.
    func testItRunsFromRightToLeft() throws {
        open()
        let middle = app.windows.firstMatch.frame.midX
        func place(of name: String) -> CGFloat { app.buttons[said(name)].firstMatch.frame.midX }
        tap("Settings")
        see("Guide color")
        XCTAssertLessThan(place(of: "Close"), middle)
        XCTAssertGreaterThan(place(of: "Red"), place(of: "Blue"))
        tap("Close")
        tap("Amaryllis")
        XCTAssertTrue(app.buttons[said("Back to pictures")].waitForExistence(timeout: 8))
        XCTAssertGreaterThan(place(of: "Back to pictures"), middle)
        let detail = app.descendants(matching: .any)[said("Detail")].firstMatch
        slide(detail, to: 0.1)
        let much = number(detail)
        try look("detail-high", as: "ar")
        slide(detail, to: 0.6)
        XCTAssertGreaterThan(much, number(detail), "more lies to the left")
        tap("Put it on my paper")
        tap("Continue")
        tap("Lock it here")
        XCTAssertGreaterThan(place(of: "Back"), middle)
        XCTAssertLessThan(place(of: "Finish"), app.descendants(matching: .any)["peek"].firstMatch.frame.midX)
        tap("Part by part")
        tap("Right hand")
        XCTAssertLessThan(place(of: "Next part"), place(of: "Previous part"))
    }

    /// What the walk past every screen leaves out.
    func testTheOtherScreens() throws {
        app.resetAuthorizationStatus(for: .photos)
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        open()
        for name in ["Fruit", "Birds", "Sea life"] {
            tap(name)
            sleep(1)
            try look("pictures-" + name.lowercased().replacingOccurrences(of: " ", with: "-"), as: "ar")
        }
        tap("Settings")
        let film = app.switches[said("Make a time-lapse")]
        XCTAssertTrue(film.waitForExistence(timeout: 5))
        film.coordinate(withNormalizedOffset: CGVector(dx: 0.07, dy: 0.5)).tap()
        XCTAssertEqual(film.value as? String, "1", "the switch is on the left")
        tap("How to rest your phone")
        sleep(1)
        try look("stand-again", as: "ar")
        tap("Got it")
        buttons(starting: "Full Shelf").tap()
        see("Trace anything you like")
        try look("paid-from-settings", as: "ar")
        tap("Not now")
        tap("Restore subscription")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 20))
        try look("nothing-to-restore", as: "ar")
        app.alerts.buttons[said("OK")].tap()
        tap("Close")
        tap("Flowers")
        tap("Amaryllis")
        for style in ["Shading", "Photo"] {
            tap(style)
            sleep(1)
            try look("look-" + style.lowercased(), as: "ar")
        }
        tap("Lines")
        tap("Mirror")
        sleep(1)
        try look("look-mirrored", as: "ar")
        tap("Put it on my paper")
        tap("Continue")
        tap("Turn the light on")
        try look("light", as: "ar")
        tap("Lock it here")
        XCTAssertTrue(app.staticTexts[said("Filming time-lapse")].waitForExistence(timeout: 5))
        tap("Part by part")
        XCTAssertTrue(app.buttons[said("Right hand")].waitForExistence(timeout: 5))
        try look("which-hand", as: "ar")
        tap("Right hand")
        sleep(4)
        try look("filming", as: "ar")
        tap("Finish")
        see("You drew that")
        sleep(1)
        try look("finished-with-film", as: "ar")
        tap("Save")
        answerApple("Don’t Allow", or: "عدم السماح")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "الحفظ غير مسموح به")).firstMatch.waitForExistence(timeout: 8))
        try look("saving-refused", as: "ar")
        tap("Keep drawing")
        tap("Back")
        tap("Remove Amaryllis")
        XCTAssertTrue(app.buttons[said("Remove")].waitForExistence(timeout: 5))
        try look("remove", as: "ar")
        app.resetAuthorizationStatus(for: .photos)
    }

    /// It comes by itself only when nobody opened the price page before, so it has a test of its own.
    func testThePriceAfterTheFirstDrawing() throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        open()
        putOnPaper("Amaryllis")
        tap("Lock it here")
        tap("Finish")
        see("You drew that")
        sleep(1)
        try look("finished", as: "ar")
        tap("Done")
        see("What will you trace next?")
        try look("price-after-the-first-drawing", as: "ar")
        tap("Close")
        see("You drew that")
    }

    func testMovedAndLinedUp() throws {
        switches.append("-bump")
        open()
        putOnPaper("Amaryllis")
        tap("Lock it here")
        see("Your phone moved a little", patience: 40)
        tap("Line up")
        XCTAssertTrue(app.buttons[said("Finish")].waitForExistence(timeout: 12))
        try look("lined-up", as: "ar")
    }

    func testLiftToLook() throws {
        switches.append("-hand")
        open()
        putOnPaper("Amaryllis")
        tap("Lock it here")
        XCTAssertTrue(app.staticTexts[said("Guide hidden")].waitForExistence(timeout: 30))
        try look("hand-away", as: "ar")
    }

    /// Without a connection, with one, waiting for a parent, and with a running plan. Only works up to iOS 26, like the other tests that pay.
    @MainActor
    func testPaying() async throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        bank.askToBuyEnabled = true
        try await bank.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        open()
        lockedPicture.tap()
        see("The App Store can’t be reached. Check your connection.")
        try look("paid-offline", as: "ar")
        try await bank.setSimulatedError(nil, forAPI: .loadProducts)
        app.buttons["buy"].tap()
        see("Renews every month until you cancel.")
        let price = app.descendants(matching: .any)["price"].firstMatch
        XCTAssertTrue(price.waitForExistence(timeout: 8) && price.label.contains(said("a month")), price.label)
        try look("paid-with-price", as: "ar")
        app.buttons["buy"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 40))
        try look("paid-waiting", as: "ar")
        app.alerts.buttons[said("OK")].tap()
        try bank.approveAskToBuyTransaction(identifier: await bank.firstPayment().identifier)
        XCTAssertTrue(app.buttons[said("Put it on my paper")].waitForExistence(timeout: 20))
        tap("Back to pictures")
        tap("Settings")
        XCTAssertTrue(app.buttons[said("Manage subscription")].waitForExistence(timeout: 8))
        try look("settings-with-plan", as: "ar")
        bank.resetToDefaultState()
        bank.clearTransactions()
    }

    /// One, two, a few and many are different words in Arabic.
    func testCounting() throws {
        let folder = try XCTUnwrap(Bundle(for: ArabicTests.self).url(forResource: "Translations", withExtension: nil))
        let arabic = try XCTUnwrap(Bundle(url: folder.appending(path: "ar.lproj")))
        func said(_ count: Int, _ key: String) -> String {
            String(format: arabic.localizedString(forKey: key, value: nil, table: "Localizable"), locale: Locale(identifier: "ar_AE"), count)
        }
        let minutes = [0: "أقل من دقيقة من الرسم", 1: "دقيقة واحدة من الرسم", 2: "دقيقتان من الرسم", 3: "3 دقائق من الرسم", 11: "11 دقيقة من الرسم", 100: "100 دقيقة من الرسم"]
        for (count, words) in minutes { XCTAssertEqual(said(count, "%lld minutes of drawing"), words) }
        let photos = [0: "لم تبقَ صور مجانية", 1: "بقيت صورة مجانية واحدة", 2: "بقيت صورتان مجانيتان", 3: "بقيت 3 صور مجانية"]
        for (count, words) in photos { XCTAssertEqual(said(count, "%lld left for free"), words) }
        XCTAssertEqual(said(130, "All %lld pictures"), "جميع الصور الـ 130")
    }

    // MARK: Looking

    private func look(_ screen: String, as name: String) throws {
        shoot("\(name)-\(screen)")
        let window = app.windows.firstMatch.frame
        var problems: [String] = []
        func search(_ part: XCUIElementSnapshot, isInRow: Bool) {
            // The row of tabs goes on beside the screen, to be swiped.
            let isInRow = isInRow || (part.elementType == .scrollView && part.frame.height < 80)
            if [.staticText, .button, .switch, .link].contains(part.elementType), !part.label.isEmpty, part.frame.height > 0 {
                let rest = part.label.replacing(#/Onto Paper|App Store|Apple|iPhone|US\$/#, with: "")
                if rest.contains(#/[A-Za-z]{2}/#) { problems.append("not Arabic: \(part.label)") }
                if !isInRow, part.frame.minX < window.minX - 1 || part.frame.maxX > window.maxX + 1 { problems.append("beside the screen: \(part.label) \(part.frame)") }
            }
            for child in part.children { search(child, isInRow: isInRow) }
        }
        search(try app.snapshot(), isInRow: false)
        XCTAssertTrue(problems.isEmpty, "\(screen): " + problems.joined(separator: " ## "))
    }

    private func slide(_ slider: XCUIElement, to place: Double) { slider.coordinate(withNormalizedOffset: CGVector(dx: place, dy: 0.5)).tap() }
    private func number(_ slider: XCUIElement) -> Int { (slider.value as? String ?? "").compactMap(\.wholeNumberValue).reduce(0) { $0 * 10 + $1 } }

    /// Apple's own questions come in the language of the phone, which the tests leave in English.
    private func answerApple(_ english: String, or arabic: String) {
        let answer = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons.matching(NSPredicate(format: "label IN %@", [english, arabic])).firstMatch
        if answer.waitForExistence(timeout: 5) { answer.tap() }
    }
}
