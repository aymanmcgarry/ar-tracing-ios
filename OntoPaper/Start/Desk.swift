import Observation
import SwiftUI
import UIKit

/// What is on screen and what happens next. Screens read this and call it.
@MainActor
@Observable
final class Desk {
    enum Screen: Equatable { case welcome, pictures, look, stand, cameraOff, trace, finished }
    enum LockedBy: Identifiable { case photo, picture, settings, finished; var id: Self { self } }
    enum Tracing: Equatable { case placing, locked, moved, liningUp }

    struct Drawing {
        var page: UIImage
        var film: URL?
        var filmSeconds = 0.0

        var filmLine: String {
            let seconds = max(1, Int(filmSeconds.rounded()))
            return seconds == 1 ? String(localized: "Time-lapse, 1 second") : String(localized: "Time-lapse, \(seconds) seconds")
        }

        var minutesLine: String {
            let minutes = TimeLapse.minutesOfDrawing(in: filmSeconds)
            return minutes == 1 ? String(localized: "1 minute of drawing") : String(localized: "\(minutes) minutes of drawing")
        }
    }

    let choices: Choices
    let allowance: PhotoAllowance
    let drafts: Drafts
    let unlock = Unlock()
    let camera = PaperCamera()

    private(set) var screen: Screen
    var showsChoices = false
    var showsMonths = false
    var lockedBy: LockedBy?
    private(set) var work: Work?
    private(set) var tracing = Tracing.placing
    /// Set while they draw the picture part by part.
    var parts: Parts?
    /// The drawing hand is away, so the guide steps aside for a moment.
    private(set) var isLooking = false
    private(set) var isLoadingPhoto = false
    private(set) var isFinishing = false
    /// A time-lapse is being filmed. The screen has to say so.
    private(set) var isRecording = false
    private(set) var drawing: Drawing?
    /// A short message at the bottom of the screen.
    private(set) var note: String?

    @ObservationIgnored let motion = MotionWatcher()
    @ObservationIgnored private(set) var lastGoodFrame: CGImage?
    @ObservationIgnored private(set) var frameKeeper: Task<Void, Never>?
    @ObservationIgnored private var lookTimer: Task<Void, Never>?
    @ObservationIgnored private var noteTimer: Task<Void, Never>?
    @ObservationIgnored private var screenSize = CGSize(width: 393, height: 852)
    /// True once this drawing has been locked, so going back must not lose it.
    @ObservationIgnored private var hasBegun = false
    @ObservationIgnored private var chosenMeanwhile: Picture?
    /// Counts how often the camera was asked for, so that a late goodbye doesn't switch off a new visit.
    @ObservationIgnored private var visits = 0
    @ObservationIgnored private var isAway = false

    init(store: UserDefaults = .standard, drafts: Drafts? = nil) {
        if Facts.isTest("-freshStart") {
            if let name = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: name) }
            try? FileManager.default.removeItem(at: URL.applicationSupportDirectory.appending(path: "Drafts"))
        }
        let choices = Choices(store: store)
        self.choices = choices
        allowance = PhotoAllowance(store: store)
        self.drafts = drafts ?? Drafts()
        screen = choices.sawWelcome ? .pictures : .welcome
    }

    /// While one screen fades into the next, a second tap would land on whatever comes up under the finger.
    private(set) var isTurning = false
    @ObservationIgnored private var turn: Task<Void, Never>?

    private func go(_ next: Screen) {
        isTurning = true
        withAnimation(.smooth(duration: 0.35)) { screen = next }
        turn?.cancel()
        turn = Task {
            try? await Task.sleep(for: .seconds(0.4))
            if !Task.isCancelled { isTurning = false }
        }
    }

    func say(_ words: Words) {
        let text = String(localized: words)
        noteTimer?.cancel()
        withAnimation { note = text }
        UIAccessibility.post(notification: .announcement, argument: text)
        noteTimer = Task {
            // Long enough to read it at an easy pace.
            try? await Task.sleep(for: .seconds(max(4, Double(text.count) / 14)))
            if !Task.isCancelled { withAnimation { note = nil } }
        }
    }

    // MARK: Choosing a picture

    func leaveWelcome() {
        choices.sawWelcome = true
        go(.pictures)
    }

    func choose(_ picture: Picture) {
        guard let image = PictureLoader.image(at: picture.file) else { say("That picture couldn’t be opened."); return }
        let work = Work(source: .picture(picture.id), title: picture.title, original: image, cutOut: nil)
        begin(work, isOpen: picture.free || unlock.isOpen, reason: .picture)
    }

    /// Tapped on the page with new pictures. That page has to be gone before the next one can come.
    func chooseAfterClosing(_ picture: Picture) {
        chosenMeanwhile = picture
        showsMonths = false
    }

    func monthsClosed() {
        guard let picture = chosenMeanwhile else { return }
        chosenMeanwhile = nil
        choose(picture)
    }

    /// Given nil when the photo could not be read, for example while it is still only in iCloud.
    func choose(photo data: Data?) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        guard let data, let image = await Task.detached(operation: { PictureLoader.image(from: data) }).value else {
            say("That photo couldn’t be opened. Try another one.")
            return
        }
        let mark = PictureLoader.fingerprint(of: data)
        // A photo that is already see-through has its subject cut out.
        let cutOut = image.isCutOut ? image : await Subject.cutOut(of: image)
        var look = Look()
        look.removesBackground = cutOut != nil
        let work = Work(source: .photo(fingerprint: mark), title: String(localized: "My photo"), original: image, cutOut: cutOut, look: look)
        begin(work, isOpen: unlock.isOpen || allowance.allows(mark), reason: .photo)
    }

    private func begin(_ work: Work, isOpen: Bool, reason: LockedBy) {
        self.work = work
        hasBegun = false
        if isOpen { go(.look) } else {
            Task { await work.redraw() }
            lockedBy = reason
        }
    }

    func resume(_ id: UUID) {
        guard let work = drafts.open(id) else {
            say("That drawing couldn’t be opened.")
            drafts.reload()
            return
        }
        self.work = work
        hasBegun = true
        Task { await work.redraw() }
        openCamera()
    }

    func backToPictures() {
        work = nil
        drawing = nil
        go(.pictures)
    }

    /// The paid screen closes. When something was bought, carry on with the picture they picked.
    func unlockClosed() {
        let reason = lockedBy
        lockedBy = nil
        guard let reason, reason != .settings, unlock.isOpen, work != nil else { return }
        // After a finished drawing they stay with it.
        if reason != .finished { go(.look) }
        say("Everything is open. Thank you.")
    }

    // MARK: Camera

    func putOnPaper() { choices.sawStand ? openCamera() : go(.stand) }
    func backToLook() { go(.look) }

    func openCamera() {
        choices.sawStand = true
        visits += 1
        tracing = .placing
        parts = nil
        go(.trace)
        Task {
            await camera.turnOn()
            if camera.status == .forbidden { go(.cameraOff) } else { camera.freeze(false) }
        }
    }

    func onScreen(_ size: CGSize) { if size.width > 0, size.height > 0 { screenSize = size } }

    func lock() {
        guard let work, tracing == .placing, camera.status == .live else { return }
        if let mark = work.fingerprint { allowance.count(mark) }
        hasBegun = true
        withAnimation(.snappy) { tracing = .locked }
        if !drafts.save(work, preview: preview(of: work)) { say("Your iPhone is full, so this drawing can’t be kept for later.") }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        watch()
        startRecording()
        #if targetEnvironment(simulator)
        if Facts.isTest("-bump") {
            Task {
                try? await Task.sleep(for: .seconds(4))
                // On a slow Mac the page may not have been looked at yet, and then there is nothing to compare with.
                while lastGoodFrame == nil, tracing == .locked { try? await Task.sleep(for: .milliseconds(100)) }
                motion.pretendKnock()
                camera.pretend.nudge()
                try? await Task.sleep(for: .seconds(1))
                await checkForMove(turned: 2)
            }
        }
        if Facts.isTest("-hand") { camera.pretend.draw() }
        #endif
    }

    /// Only while locked, because the parts depend on how the picture is turned.
    func drawInParts(with hand: Parts.Hand) {
        guard tracing == .locked, let work, let guide = work.guide else { return }
        withAnimation(.snappy) { parts = Parts(guide: guide, isFlipped: work.look.isFlipped, placement: work.placement, hand: hand) }
    }

    func liftLock() {
        stopWatching()
        parts = nil
        withAnimation(.snappy) { tracing = .placing }
        pauseRecording()
    }

    private func watch() {
        UIApplication.shared.isIdleTimerDisabled = true
        camera.freeze(true)
        lastGoodFrame = nil
        watchHand()
        motion.start { [weak self] turned in Task { await self?.checkForMove(turned: turned) } }
        frameKeeper?.cancel()
        frameKeeper = Task { [weak self] in
            // The last good frame is what Line up compares with, so it has to be recent.
            try? await Task.sleep(for: .seconds(1))
            while !Task.isCancelled {
                guard let self else { return }
                let frame = await self.camera.glimpse()
                // The motion sensor tells a moment later than the camera. A page seen during a knock would hide that it moved.
                try? await Task.sleep(for: .milliseconds(300))
                if self.tracing == .locked, !Task.isCancelled, !self.motion.isKnocked, let frame { self.lastGoodFrame = frame }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private func stopWatching() {
        UIApplication.shared.isIdleTimerDisabled = false
        camera.freeze(false)
        motion.stop()
        frameKeeper?.cancel()
        camera.watchHand(nil)
        endLook()
    }

    // MARK: Looking at the drawing

    static let lookSeconds = 3.0

    func switchLiftToLook(_ isOn: Bool) {
        choices.liftsToLook = isOn
        watchHand()
    }

    private func watchHand() {
        endLook()
        guard choices.liftsToLook, tracing == .locked else { return camera.watchHand(nil) }
        camera.watchHand { [weak self] news in self?.hand(news) }
    }

    /// Off the paper: the guide fades, so they see only their own lines. It comes back after a moment, or at once with the hand.
    func hand(_ news: HandWatcher.News) {
        guard news == .left, tracing == .locked, choices.liftsToLook, !isFinishing else { return endLook() }
        isLooking = true
        if !choices.sawLift {
            choices.sawLift = true
            say("Your hand is away, so the guide steps aside. It comes back by itself.")
        }
        lookTimer?.cancel()
        lookTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.lookSeconds))
            if !Task.isCancelled { self?.isLooking = false }
        }
    }

    private func endLook() {
        lookTimer?.cancel()
        isLooking = false
    }

    /// The phone was knocked. Only speak up when the page really looks different.
    func checkForMove(turned: Double) async {
        guard tracing == .locked else { return }
        guard let old = lastGoodFrame else { return watch() }
        let change = await camera.glimpse().asyncMap { await Aligner.change(from: old, to: $0) } ?? nil
        guard tracing == .locked else { return }
        let hasMoved = change.map { $0.isNoticeable(in: CGSize(width: old.width, height: old.height)) }
        if hasMoved ?? (turned > 1) {
            camera.watchHand(nil)
            endLook()
            withAnimation(.snappy) { tracing = .moved }
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        } else { watch() }
    }

    func lineUp() async {
        guard let work, let old = lastGoodFrame else { return dragInstead(because: "There is nothing to compare with yet. Drag the picture back into place.") }
        withAnimation { tracing = .liningUp }
        guard let new = await camera.glimpse(), let change = await Aligner.change(from: old, to: new) else {
            return dragInstead(because: "The page couldn’t be matched. Drag the picture back into place.")
        }
        let onScreen = change.onScreen(screenSize, frame: CGSize(width: old.width, height: old.height))
        withAnimation(.smooth(duration: 0.7)) {
            work.placement = work.placement.moved(by: onScreen, in: screenSize)
            tracing = .locked
        }
        drafts.save(work, preview: nil)
        watch()
        startRecording()
    }

    func dragInstead(because reason: Words? = nil) {
        liftLock()
        if let reason { say(reason) }
    }

    func leaveTrace() {
        stopWatching()
        if let work, hasBegun {
            drafts.save(work, preview: nil)
            pauseRecording(thenStopCamera: true)
            backToPictures()
        } else {
            camera.turnOff()
            go(.look)
        }
    }

    // MARK: Time-lapse

    private func startRecording() {
        guard choices.makesTimeLapse, !isRecording, let work else { return }
        isRecording = true
        let file = drafts.folder(for: work.id).appending(path: "clip-\(UUID().uuidString).mov")
        camera.film(with: TimeLapse(file: file) { [weak self] in
            Task { @MainActor in
                self?.isRecording = false
                self?.say("The time-lapse stopped because your iPhone is full. You can keep drawing.")
            }
        })
    }

    private func pauseRecording(thenStopCamera: Bool = false) {
        guard let work else { return }
        isRecording = false
        let hold = UIApplication.shared.beginBackgroundTask(), visit = visits
        Task {
            await keepClip(for: work)
            if thenStopCamera, visit == visits { camera.turnOff() }
            UIApplication.shared.endBackgroundTask(hold)
        }
    }

    private func keepClip(for work: Work) async {
        guard let clip = await camera.stopFilming() else { return }
        work.clips.append(clip)
        drafts.save(work, preview: nil)
    }

    // MARK: Finishing

    func finish() async {
        guard let work, !isFinishing else { return }
        isFinishing = true
        defer { isFinishing = false }
        guard let photo = await camera.photographPage() else { return say("The photo didn’t work. Give it a moment and tap Finish again.") }
        isRecording = false
        await keepClip(for: work)
        stopWatching()
        let page = await Subject.page(in: photo)
        let film = await TimeLapse.join(work.clips, into: drafts.folder(for: work.id).appending(path: "film.mov"))
        let seconds = if let film { await TimeLapse.seconds(of: film) } else { 0.0 }
        drawing = Drawing(page: UIImage(cgImage: page), film: film, filmSeconds: seconds)
        camera.turnOff()
        go(.finished)
        // So that the price is there when they leave.
        Task { await unlock.askPrice() }
    }

    func keepDrawing() {
        drawing = nil
        openCamera()
    }

    /// Leaves the finished drawing. The very first time, the page with the price comes up instead, once and never again:
    /// not for someone who has the plan or saw that page before, and not without a price to show.
    /// Closing it leads back to the drawing. Returns false then.
    @discardableResult
    func done() -> Bool {
        if !choices.sawPrice, !unlock.isOpen, unlock.offer != nil {
            choices.sawPrice = true
            lockedBy = .finished
            return false
        }
        if let work { drafts.remove(work.id) }
        backToPictures()
        return true
    }

    func saveDrawing() async throws {
        guard let drawing, let page = drawing.page.jpegData(compressionQuality: 0.95) else { return }
        try await DrawingSaver(page: page, film: drawing.film).save()
    }

    // MARK: Coming and going

    func wentAway() {
        guard screen == .trace else { return }
        isAway = true
        motion.stop()
        frameKeeper?.cancel()
        if let work, hasBegun { drafts.save(work, preview: nil) }
        pauseRecording(thenStopCamera: true)
    }

    func cameBack() {
        if screen == .cameraOff {
            Task { if await PaperCamera.mayLook() { openCamera() } }
        }
        // Someone can be back before the camera has stopped, so this doesn't ask whether it is off.
        guard screen == .trace, isAway else { return }
        isAway = false
        visits += 1
        Task {
            if camera.status != .live { await camera.turnOn() }
            guard tracing == .locked else { camera.freeze(false); return }
            // The phone was very likely picked up in the meantime.
            if lastGoodFrame == nil { withAnimation { tracing = .moved }; return }
            try? await Task.sleep(for: .seconds(1))
            await checkForMove(turned: 90)
            if tracing == .locked { startRecording() }
        }
    }

    // MARK: Small picture for the Keep going card

    private func preview(of work: Work) -> UIImage? {
        guard let guide = work.guide else { return nil }
        let shrink = min(1, 360 / max(guide.size.width, guide.size.height))
        let size = CGSize(width: guide.size.width * shrink, height: guide.size.height * shrink)
        return UIGraphicsImageRenderer(size: size).image { canvas in
            if work.look.isFlipped {
                canvas.cgContext.translateBy(x: size.width, y: 0)
                canvas.cgContext.scaleBy(x: -1, y: 1)
            }
            (guide.isStencil ? guide.image.withTintColor(UIColor(Color.ink)) : guide.image).draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

private extension Optional {
    func asyncMap<T>(_ change: (Wrapped) async -> T) async -> T? {
        if let self { await change(self) } else { nil }
    }
}

extension CGImage {
    /// True for pictures with see-through corners.
    var isCutOut: Bool {
        guard ![.none, .noneSkipLast, .noneSkipFirst].contains(alphaInfo) else { return false }
        var corner = [UInt8](repeating: 255, count: 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let canvas = CGContext(data: &corner, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        canvas.clear(CGRect(x: 0, y: 0, width: 1, height: 1))
        canvas.draw(self, in: CGRect(x: 0, y: 1 - height, width: width, height: height))
        return corner[3] < 10
    }
}
