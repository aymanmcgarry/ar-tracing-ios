import Foundation

enum AppInfo {
    static let name = "Onto Paper"
    static let appleTerms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// Add before launch. The row is hidden while this is nil.
    static let contactEmail: String? = nil
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0" }
    static func isTest(_ flag: String) -> Bool { ProcessInfo.processInfo.arguments.contains(flag) }
}
