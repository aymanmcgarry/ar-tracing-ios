import XCTest

/// Every screen in each language that isn't released yet, to be looked at by eye. A missing word stops the walk.
final class LanguageTests: HandsOnTests {
    private func visit(in language: String) {
        self.language = language
        visitAll { shoot("\(language)-\($0)") }
        // What the paid screen says after the first drawing and in Settings.
        switches = ["-freshStart"]
        open()
        tap("Settings")
        for _ in 0..<4 where !buttons(starting: "Full Shelf").isHittable { app.swipeUp(velocity: .slow) }
        buttons(starting: "Full Shelf").tap()
        see("Trace anything you like")
        shoot("\(language)-paid-settings")
    }

    func testSpanish() { visit(in: "es") }
    func testPortuguese() { visit(in: "pt-BR") }
    func testJapanese() { visit(in: "ja") }
}
