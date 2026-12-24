import Foundation

/// Names, addresses and links in one place.
enum Facts {
    static let name = "Onto Paper"
    static let terms = URL(string: "https://jobcatcherapp.com/terms")!
    static let privacyPage = URL(string: "https://jobcatcherapp.com/privacy/onto-paper")!
    static let helpPage = URL(string: "https://jobcatcherapp.com/support/onto-paper")!
    static let mail = URL(string: "mailto:inquiries@jobcatcherapp.com?subject=Onto%20Paper")!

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
