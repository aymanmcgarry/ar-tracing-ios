import Foundation

/// Text that is shown in the language of the app. Plain String is for text that is already translated, or never is.
typealias Words = LocalizedStringResource

/// Names, addresses and links in one place.
enum Facts {
    static let name = "Onto Paper"
    /// What the monthly plan is called.
    static var plan: String { String(localized: "Full Shelf") }
    static let terms = URL(string: "https://jobcatcherapp.com/terms")!
    static let privacyPage = URL(string: "https://jobcatcherapp.com/privacy/onto-paper")!
    static let helpPage = URL(string: "https://jobcatcherapp.com/support/onto-paper")!
    static let address = "inquiries@jobcatcherapp.com"
    static let mail = URL(string: "mailto:\(address)?subject=Onto%20Paper")!

    /// The language the app itself is in, which is not always the phone's.
    static let language = Bundle.main.preferredLocalizations.first ?? "en"
    /// For dates, so that they match the words around them.
    static let locale = Locale(identifier: language == "en" ? "en_US" : language)

    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    /// The tests can pretend it is another month.
    static func today() -> Date {
        #if targetEnvironment(simulator)
        if let day = ProcessInfo.processInfo.environment["DEMO_DAY"], let date = try? Date(day + "T12:00:00Z", strategy: .iso8601) { return date }
        #endif
        return .now
    }

    /// Switches for the automatic tests. They do nothing outside the simulator.
    static func isTest(_ flag: String) -> Bool {
        #if targetEnvironment(simulator)
        CommandLine.arguments.contains(flag)
        #else
        false
        #endif
    }
}
