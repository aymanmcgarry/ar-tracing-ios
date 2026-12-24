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

    func testSpanishInMexico() { visit(in: "es-419") }
    func testPortuguese() { visit(in: "pt-BR") }
    func testJapanese() { visit(in: "ja") }
    func testGerman() { visit(in: "de") }
    func testFrench() { visit(in: "fr") }
    func testSpanishInSpain() { visit(in: "es") }
    func testItalian() { visit(in: "it") }
    func testKorean() { visit(in: "ko") }
    func testTraditionalChinese() { visit(in: "zh-Hant") }
}
