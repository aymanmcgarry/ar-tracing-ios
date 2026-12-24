import Foundation

/// Names, addresses and links in one place.
enum Facts {
    static let name = "Onto Paper"
    static let appleTerms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    // Placeholders. Put the real ones in before the app goes to the App Store.
    // Until then the rows that use them stay hidden, so nobody taps a dead link.
    static let contact = "support@example.com"
    static let privacyPage = "https://example.com/onto-paper/privacy"

    static var contactLink: URL? { isReal(contact) ? URL(string: "mailto:\(contact)") : nil }
    static var privacyLink: URL? { isReal(privacyPage) ? URL(string: privacyPage) : nil }
    private static func isReal(_ address: String) -> Bool { !address.contains("example.com") }

    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    /// Switches for the automatic tests. They do nothing outside the simulator.
    static func isTest(_ flag: String) -> Bool {
        #if targetEnvironment(simulator)
        CommandLine.arguments.contains(flag)
        #else
        false
        #endif
    }
}
