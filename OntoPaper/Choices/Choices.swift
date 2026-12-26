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
    var name: Words {
        switch self {
        case .red: "Red"
        case .blue: "Blue"
        case .green: "Green"
        case .pink: "Pink"
        case .black: "Black"
        }
    }
}

@MainActor
@Observable
final class Choices {
    var guideColor: GuideColor { didSet { store.set(guideColor.rawValue, forKey: "guideColor") } }
    var makesTimeLapse: Bool { didSet { store.set(makesTimeLapse, forKey: "timeLapse") } }
    /// The guide fades while the drawing hand is away. On until someone switches it off.
    var liftsToLook: Bool { didSet { store.set(liftsToLook, forKey: "liftToLook") } }
    var sawLift: Bool { didSet { store.set(sawLift, forKey: "sawLift") } }
    var sawWelcome: Bool { didSet { store.set(sawWelcome, forKey: "sawWelcome") } }
    /// The page with the price was shown, by itself or because they asked. It never comes up by itself again.
    var sawPrice: Bool { didSet { store.set(sawPrice, forKey: "sawPrice") } }
    var sawStand: Bool { didSet { store.set(sawStand, forKey: "sawStand") } }

    @ObservationIgnored private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        guideColor = GuideColor(rawValue: store.string(forKey: "guideColor") ?? "") ?? .red
        makesTimeLapse = store.bool(forKey: "timeLapse")
        liftsToLook = store.object(forKey: "liftsToLook") as? Bool ?? true
        sawLift = store.bool(forKey: "sawLift")
        sawWelcome = store.bool(forKey: "sawWelcome")
        sawPrice = store.bool(forKey: "sawPrice")
        sawStand = store.bool(forKey: "sawStand")
    }
}
