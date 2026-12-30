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
    /// Apple's own page with everyone's subscriptions. It asks for the Apple Account.
    static let subscriptions = URL(string: "https://apps.apple.com/account/subscriptions")!
    static let address = "inquiries@jobcatcherapp.com"
    static let mail = URL(string: "mailto:\(address)?subject=Onto%20Paper")!

    /// The language the app itself is in, which is not always the phone's.
    static let language = Bundle.main.preferredLocalizations.first ?? "en"
    /// For dates, so that they match the words around them.
    static let locale = switch language {
    case "en": Locale(identifier: "en_US")
    // Arab countries write their numbers in two ways, so the phone's own country counts.
    case "ar" where Locale.current.language.languageCode == .arabic: Locale.current
    default: Locale(identifier: language)
    }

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
