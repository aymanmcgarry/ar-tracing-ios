import Foundation

/// Decides from the motion sensor when the phone was knocked and has come to rest again.
/// Tapping the screen makes small shakes, which are let through.
struct BumpDetector {
    enum Event: Equatable { case quiet, disturbed, cameToRest(turned: Double) }

    /// In g. A finger tap on a phone that rests on books stays below this.
    static let knock = 0.09
    /// In degrees. The guide is visibly off after about this much.
    static let turn = 0.7
    static let restSeconds = 0.6

    private var isDisturbed = false
    private var lastShake = 0.0

    /// - Parameters:
    ///   - shake: how hard the phone is being moved right now, in g
    ///   - turned: degrees away from where it was when the picture was locked
    mutating func feed(time: Double, shake: Double, turned: Double) -> Event {
        if shake > Self.knock || (turned > Self.turn && !isDisturbed && lastShake >= 0) {
            isDisturbed = true
            lastShake = time
            return .disturbed
        }
        guard isDisturbed else { return .quiet }
        if shake > Self.knock / 4 { lastShake = time }
        guard time - lastShake >= Self.restSeconds else { return .disturbed }
        isDisturbed = false
        // Stays quiet until the app has answered and starts a new detector.
        lastShake = turned > Self.turn ? -1 : 0
        return .cameToRest(turned: turned)
    }
}
