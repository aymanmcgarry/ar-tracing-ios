import XCTest

/// Goes past every screen once, for Apple's accessibility check and again with the largest text.
final class EveryScreenTests: HandsOnTests {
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
