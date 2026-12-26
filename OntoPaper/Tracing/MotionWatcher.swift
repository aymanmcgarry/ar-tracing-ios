import CoreMotion

/// Listens to the motion sensor while a picture is locked, and tells when the phone was knocked and came to rest.
@MainActor
final class MotionWatcher {
    private let sensor = CMMotionManager()
    private var detector = BumpDetector()
    /// Which way was down when it was locked. Unlike the compass, this doesn't drift over a long drawing.
    private var first: CMAcceleration?
    private var began: TimeInterval?
    /// True from a knock until the next start. What the camera sees meanwhile is no longer the page as it was locked.
    private(set) var isKnocked = false

    func start(_ onRest: @escaping @MainActor (_ turned: Double) -> Void) {
        stop()
        isKnocked = false
        guard sensor.isDeviceMotionAvailable else { return }
        detector = BumpDetector()
        (first, began) = (nil, nil)
        sensor.deviceMotionUpdateInterval = 1 / 25
        sensor.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            MainActor.assumeIsolated {
                // The finger that pressed Lock needs a moment to leave.
                guard let self else { return }
                guard let began = self.began else { self.began = motion.timestamp; return }
                guard motion.timestamp - began > 0.8 else { return }
                let now = motion.gravity
                guard let first = self.first else { self.first = now; return }
                let turned = acos(min(1, first.x * now.x + first.y * now.y + first.z * now.z)) * 180 / .pi
                let push = motion.userAcceleration
                let shake = (push.x * push.x + push.y * push.y + push.z * push.z).squareRoot()
                switch self.detector.feed(time: motion.timestamp, shake: shake, turned: turned) {
                case .quiet: break
                case .disturbed: self.isKnocked = true
                case .cameToRest(let turned): onRest(turned)
                }
            }
        }
    }

    func stop() { sensor.stopDeviceMotionUpdates() }

    #if targetEnvironment(simulator)
    /// The simulator has no motion sensor.
    func pretendKnock() { isKnocked = true }
    #endif
}
