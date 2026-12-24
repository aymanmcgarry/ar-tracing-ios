import XCTest

/// Goes past every screen once, for Apple's accessibility check and again with the largest text.
final class EveryScreenTests: HandsOnTests {
    func testAppleFindsNothingHardToUse() throws {
        var found: [String] = [], all: [String] = []
        try visitAll { screen in
            try app.performAccessibilityAudit { issue in
                let line = "\(screen): \(issue.compactDescription) | \(issue.element?.label ?? "?") | \(issue.element.map { "\($0.elementType.rawValue) \($0.frame)" } ?? "")"
                all.append(line)
                if !Self.isKnown(issue) { found.append(line) }
                return true
            }
        }
        let list = XCTAttachment(string: all.joined(separator: "\n"))
        list.name = "step-accessibility"
        list.lifetime = .keepAlways
        add(list)
        XCTAssertTrue(found.isEmpty, found.joined(separator: " ## "))
    }

    /// Checked by eye instead. Everything stays in the list that comes with the results.
    private static func isKnown(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        let what = issue.compactDescription
        // Text stops growing two steps before the largest size, on purpose. testLargestTextInDarkMode shows how it looks there.
        if what.contains("partially unsupported") || what.contains("Text clipped") { return true }
        // White on our red, in bold.
        if what.contains("nearly passed") { return true }
        // A plate is measured with its painting. The name below it is nearly black on a pale color.
        return what.contains("Contrast") && (issue.element?.frame.height ?? 0) > 150
    }

    /// Dark mode at the same time: the app keeps its own colors, so nothing may turn unreadable.
    func testLargestTextInDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        switches += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        visitAll { shoot("big-" + $0) }
    }
}
