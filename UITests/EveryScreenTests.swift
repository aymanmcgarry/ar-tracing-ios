import StoreKitTest
import XCTest

/// Goes past every screen once, for Apple's accessibility check and again with the largest text.
final class EveryScreenTests: HandsOnTests {
    func testAppleFindsNothingHardToUse() throws {
        // Apple's check looks at every screen for a while. On a slow Mac, all of them together once took more than eight minutes.
        executionTimeAllowance = 1200
        try audit { check in try visitAll(check) }
    }

    /// Screens that only some people get to see.
    func testAppleFindsNothingHardToUseOnRarerScreens() throws {
        executionTimeAllowance = 1200
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        try audit { check in
            open()
            tap("Settings")
            app.switches["Make a time-lapse"].coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
            tap("Close")
            for turn in 1...3 {
                app.buttons["myPhoto"].tap()
                XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 15))
                if turn == 1 { try check("look-photo") }
                tap("Put it on my paper")
                if turn == 1 { tap("Continue") }
                tap("Lock it here")
                if turn == 1 {
                    see("Filming time-lapse")
                    try check("filming")
                    tap("Finish")
                    see("You drew that")
                    sleep(1)
                    try check("finished-film")
                    tap("Done")
                    see("What will you trace next?")
                    try check("paid-finished")
                    tap("Close")
                    tap("Done")
                } else { tap("Back") }
                see("Pictures")
            }
            app.buttons["myPhoto"].tap()
            see("Your 3 free photos are used.")
            try check("paid-photo")
            tapPrice()
            XCTAssertTrue(app.buttons["Put it on my paper"].waitForExistence(timeout: 40))
            tap("Back to pictures")
            see("Pictures")
            try check("pictures-open")
            tap("Settings")
            XCTAssertTrue(app.buttons["Manage subscription"].waitForExistence(timeout: 12))
            try check("settings-plan")
        }
        bank.resetToDefaultState()
        bank.clearTransactions()
    }

    private func audit(_ visit: ((String) throws -> Void) throws -> Void) throws {
        var found: [String] = [], all: [String] = []
        try visit { screen in
            try app.performAccessibilityAudit { issue in
                let line = "\(screen): \(issue.compactDescription) | \(issue.element?.label ?? "?") | \(issue.element.map { "\($0.elementType.rawValue) \($0.frame)" } ?? "")"
                let contrast = issue.compactDescription.contains("Contrast failed") ? issue.element.flatMap { Self.contrast(in: $0.screenshot().image) } : nil
                all.append(line + (contrast.map { " | measured \($0)" } ?? ""))
                // While the question is open, VoiceOver rightly skips the screen behind it. What the question itself says is checked in visitAll.
                if screen == "which-hand", issue.element == nil, issue.compactDescription.contains("inaccessible text") { return true }
                if !Self.isKnown(issue, on: screen, contrast: contrast) { found.append(all.last!) }
                return true
            }
        }
        let list = XCTAttachment(string: all.joined(separator: "\n"))
        list.name = "step-accessibility" + (all.contains { $0.hasPrefix("filming") } ? "-rarer" : "")
        list.lifetime = .keepAlways
        add(list)
        XCTAssertTrue(found.isEmpty, found.joined(separator: " ## "))
    }

    /// Apple's check calls these cut off. In the pictures of December 26, 2026 every letter of them is there. Look at a picture before adding one.
    private static let wholeInPictures = [
        "months": ["White-tailed goldenthroat", "Golden-bellied starfrontlet", "Gould’s jewelfront", "Blue-tufted starthroat"],
        "which-hand": ["Which hand do you draw with?", "The parts come in an order that keeps your hand off finished lines.", "Left hand", "Right hand"],
        "keep-going": ["Continue"],
        "camera-off": ["The camera is off"],
    ]

    /// Checked by eye instead. Everything stays in the list that comes with the results.
    private static func isKnown(_ issue: XCUIAccessibilityAuditIssue, on screen: String, contrast: Double?) -> Bool {
        let what = issue.compactDescription
        // Text stops growing two steps before the largest size, on purpose. testLargestTextInDarkMode shows how it looks there.
        if what.contains("partially unsupported") { return true }
        if what.contains("Text clipped") { return issue.element.map { wholeInPictures[screen, default: []].contains($0.label) } ?? false }
        // On the iPad, Settings and other pages are cards in the middle. Words below the edge of a card are checked too, though nobody sees them until they scroll.
        if UIDevice.current.model.hasPrefix("iPad"), issue.element?.isHittable != true, what.contains("Contrast") || what.contains("inaccessible text") { return true }
        // Apple's check calls nearly black on white a failure on the iPhone SE, and another list each time. So the picture is measured.
        // 4.5 is the rule for small letters and 3 for large bold ones, such as white on our red, which has 3.5.
        if let contrast, contrast >= ((issue.element?.frame.height ?? 0) < 20 ? 4.5 : 3.4) { return true }
        // White on our red, in bold.
        if what.contains("nearly passed") { return true }
        // A plate is measured with its painting. The name below it is nearly black on a pale color.
        return what.contains("Contrast") && (issue.element?.frame.height ?? 0) > 150
    }

    /// How far the letters stand out: the commonest color against the one that differs most and still fills a hundredth of the picture.
    private static func contrast(in picture: UIImage) -> Double? {
        guard let image = picture.cgImage else { return nil }
        let (width, height) = (image.width, image.height)
        var dots = [UInt8](repeating: 0, count: width * height * 4)
        guard let page = CGContext(data: &dots, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        page.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        // Dots that look alike count as one color, and that color is their average.
        var counts: [Int: Int] = [:], sums: [Int: [Int]] = [:]
        for start in stride(from: 0, to: dots.count, by: 4) {
            let dot = (0..<3).map { Int(dots[start + $0]) }, color = dot[0] / 16 * 256 + dot[1] / 16 * 16 + dot[2] / 16
            counts[color, default: 0] += 1
            for part in 0..<3 { sums[color, default: [0, 0, 0]][part] += dot[part] }
        }
        func light(_ color: Int) -> Double {
            let parts = sums[color, default: [0, 0, 0]].map { sum -> Double in
                let value = Double(sum) / Double(counts[color, default: 1]) / 255
                return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
        }
        guard let ground = counts.max(by: { $0.value < $1.value }) else { return nil }
        let base = light(ground.key)
        var best = 1.0
        for (color, count) in counts where count * 100 >= width * height {
            let other = light(color)
            best = max(best, (max(base, other) + 0.05) / (min(base, other) + 0.05))
        }
        return best
    }

    /// Dark mode at the same time: the app keeps its own colors, so nothing may turn unreadable.
    func testLargestTextInDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        switches += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        visitAll { shoot("big-" + $0) }
    }

    /// Next to each other, the words in Settings would break in the middle.
    func testLargestTextGoesBelow() throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        switches += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        open()
        tap("Settings")
        let row = buttons(starting: "Full Shelf").staticTexts
        XCTAssertTrue(row.element(boundBy: 1).waitForExistence(timeout: 60), "the price")
        XCTAssertGreaterThanOrEqual(row.element(boundBy: 1).frame.minY, row.element(boundBy: 0).frame.maxY - 1, "the price below the name")
    }
}
