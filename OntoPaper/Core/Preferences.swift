import Observation
import SwiftUI

enum GuideColor: String, CaseIterable, Identifiable {
    case red, blue, green, pink, black
    var id: Self { self }
    var color: Color {
        switch self {
        case .red: Color(hex: 0xFF3B2E)
        case .blue: Color(hex: 0x1F5BFF)
        case .green: Color(hex: 0x00A36C)
        case .pink: Color(hex: 0xE5006E)
        case .black: Color(hex: 0x111111)
        }
    }
    var name: String { rawValue.capitalized }
}

@MainActor
@Observable
final class Preferences {
    var guideColor: GuideColor { didSet { store.set(guideColor.rawValue, forKey: "guideColor") } }
    var makesTimeLapse: Bool { didSet { store.set(makesTimeLapse, forKey: "timeLapse") } }
    var sawWelcome: Bool { didSet { store.set(sawWelcome, forKey: "sawWelcome") } }
    var sawStand: Bool { didSet { store.set(sawStand, forKey: "sawStand") } }

    @ObservationIgnored private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        guideColor = GuideColor(rawValue: store.string(forKey: "guideColor") ?? "") ?? .red
        makesTimeLapse = store.bool(forKey: "timeLapse")
        sawWelcome = store.bool(forKey: "sawWelcome")
        sawStand = store.bool(forKey: "sawStand")
    }
}
