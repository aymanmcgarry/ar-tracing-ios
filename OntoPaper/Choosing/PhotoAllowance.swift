import Foundation
import Observation

/// Three of your own photos are free. A photo counts when it is first locked over the paper,
/// and the same photo never counts twice.
@MainActor
@Observable
final class PhotoAllowance {
    static let limit = 3
    private static let key = "freePhotosUsed"

    private(set) var used: [String]
    @ObservationIgnored private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        used = store.stringArray(forKey: Self.key) ?? []
    }

    var left: Int { max(0, Self.limit - used.count) }

    func allows(_ fingerprint: String) -> Bool { left > 0 || used.contains(fingerprint) }

    func count(_ fingerprint: String) {
        guard !used.contains(fingerprint) else { return }
        used.append(fingerprint)
        store.set(used, forKey: Self.key)
    }
}
