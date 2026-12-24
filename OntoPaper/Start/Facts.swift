import Foundation

/// Names, addresses and links in one place.
enum Facts {
    static let name = "Onto Paper"
    /// What the monthly plan is called.
    static let plan = "Full Shelf"
    static let terms = URL(string: "https://jobcatcherapp.com/terms")!
    static let privacyPage = URL(string: "https://jobcatcherapp.com/privacy/onto-paper")!
    static let helpPage = URL(string: "https://jobcatcherapp.com/support/onto-paper")!
    static let mail = URL(string: "mailto:inquiries@jobcatcherapp.com?subject=Onto%20Paper")!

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
