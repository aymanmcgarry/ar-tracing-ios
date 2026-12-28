import StoreKitTest
import XCTest
@testable import OntoPaper

/// What happens after each tap, without the screens. The scheme hands the pretend camera a photo of paper.
@MainActor
final class DeskTests: XCTestCase {
    private var place: URL!
    private var store: UserDefaults!
    private var desk: Desk!

    override func setUp() async throws {
        place = .temporaryDirectory.appending(path: "desk-\(UUID().uuidString)")
        store = try XCTUnwrap(UserDefaults(suiteName: "desk"))
        store.removePersistentDomain(forName: "desk")
        desk = freshDesk()
    }

    override func tearDown() async throws {
        desk.camera.turnOff()
        UIApplication.shared.isIdleTimerDisabled = false
        try? FileManager.default.removeItem(at: place)
    }

    /// The same phone after the app was closed and opened again.
    private func freshDesk() -> Desk { Desk(store: store, drafts: Drafts(folder: place)) }

    private func wait(_ what: String, until isTrue: () -> Bool) async throws {
        let end = Date.now + 10
        while !isTrue(), Date.now < end { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(isTrue(), what)
    }

    private func openCamera() async throws {
        desk.openCamera()
        try await wait("the camera starts") { desk.camera.status == .live }
    }

    private func plainPhoto(_ shade: CGFloat) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 400, height: 300), format: format).image { canvas in
            UIColor(white: shade, alpha: 1).setFill()
            canvas.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
        }.jpegData(compressionQuality: 0.9))
    }

    func testAPhotoWithoutASubjectIsUsedWhole() async throws {
        await desk.choose(photo: try plainPhoto(0.6))
        XCTAssertEqual(desk.screen, .look)
        let work = try XCTUnwrap(desk.work)
        XCTAssertNil(work.cutOut)
        XCTAssertFalse(work.look.removesBackground)
        XCTAssertTrue(work.base === work.original)
    }

    /// Many pictures could be see-through but aren't. Only a see-through corner says that the background is gone.
    func testAFullPictureThatCouldBeSeeThrough() throws {
        func square(_ side: CGFloat) throws -> CGImage {
            try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 60, height: 60)).image { canvas in
                UIColor.orange.setFill()
                canvas.fill(CGRect(x: 30 - side / 2, y: 30 - side / 2, width: side, height: side))
            }.cgImage)
        }
        XCTAssertFalse(try square(60).isCutOut)
        XCTAssertTrue(try square(30).isCutOut)
    }

    func testAPhotoThatCannotBeReadSaysSo() async {
        await desk.choose(photo: Data("not a photo".utf8))
        XCTAssertNil(desk.work)
        XCTAssertEqual(desk.note, "That photo couldn’t be opened. Try another one.")
        await desk.choose(photo: nil)
        XCTAssertNil(desk.work)
        XCTAssertFalse(desk.isLoadingPhoto)
    }

    /// Photos count when they are locked over paper, not when they are looked at.
    func testTheFourthPhotoAsksAndKeepsThePhoto() async throws {
        for shade in [0.2, 0.4, 0.6] {
            let photo = try plainPhoto(shade)
            await desk.choose(photo: photo)
            let left = desk.allowance.left
            desk.backToPictures()
            XCTAssertEqual(desk.allowance.left, left, "looking is free")
            await desk.choose(photo: photo)
            try await openCamera()
            desk.lock()
            desk.lock()
            XCTAssertEqual(desk.allowance.left, left - 1)
            desk.leaveTrace()
            try await wait("the camera rests") { desk.camera.status == .off }
        }
        await desk.choose(photo: try plainPhoto(0.8))
        XCTAssertEqual(desk.lockedBy, .photo)
        XCTAssertNotNil(desk.work, "the photo waits while they decide")
        desk.unlockClosed()
        XCTAssertNil(desk.lockedBy)
        XCTAssertEqual(desk.screen, .pictures)
        await desk.choose(photo: try plainPhoto(0.4))
        XCTAssertNil(desk.lockedBy, "a photo that was used before stays free")
    }

    /// The plan ended, or was never there: a drawing on paper can still be finished.
    func testAStartedDrawingCanBeFinishedWithoutThePlan() async throws {
        let paid = try XCTUnwrap(Catalog.all.last { !$0.free }), image = try XCTUnwrap(PictureLoader.image(at: paid.file))
        let work = Work(source: .picture(paid.id), title: paid.name, original: image, cutOut: nil)
        await work.redraw()
        XCTAssertTrue(desk.drafts.save(work, preview: nil))
        desk.choose(paid)
        XCTAssertEqual(desk.lockedBy, .picture, "starting it anew needs the plan")
        desk.unlockClosed()
        desk = freshDesk()
        XCTAssertFalse(desk.unlock.isOpen)
        desk.resume(try XCTUnwrap(desk.drafts.cards.first).id)
        XCTAssertNil(desk.lockedBy)
        try await wait("the camera starts") { desk.camera.status == .live }
        desk.lock()
        XCTAssertEqual(desk.tracing, .locked)
        await desk.finish()
        XCTAssertEqual(desk.screen, .finished)
    }

    /// From iOS 26.3 on, Apple's test store gives unit tests no prices. The screen tests still pay there.
    private func skipWithoutAppleStore() throws {
        try XCTSkipIf(desk.unlock.offer == nil && ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion: 26, minorVersion: 3, patchVersion: 0)),
                      "Apple's test store doesn't answer on this iOS version")
    }

    private func finishADrawing() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        await desk.finish()
        XCTAssertEqual(desk.screen, .finished)
        XCTAssertNil(desk.lockedBy, "first they see what they made")
    }

    private func leaves(_ why: String, line: UInt = #line) {
        XCTAssertTrue(desk.done(), why, line: line)
        XCTAssertNil(desk.drawing, why, line: line)
        XCTAssertNil(desk.lockedBy, why, line: line)
        XCTAssertEqual(desk.screen, .pictures, why, line: line)
    }

    /// The page with the price comes up by itself a single time, after the first finished drawing.
    func testThePriceComesUpOnceAfterTheFirstDrawing() async throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.clearTransactions()
        bank.disableDialogs = true
        await desk.unlock.askPrice()
        try skipWithoutAppleStore()
        try await finishADrawing()
        XCTAssertFalse(desk.done())
        XCTAssertEqual(desk.lockedBy, .finished)
        XCTAssertEqual(desk.screen, .finished)
        desk.unlockClosed()
        XCTAssertNil(desk.lockedBy)
        XCTAssertEqual(desk.screen, .finished, "closing leads back to the drawing")
        XCTAssertNotNil(desk.drawing)
        leaves("not twice for the same drawing")
        try await finishADrawing()
        leaves("not after the second one")
        desk = freshDesk()
        await desk.unlock.askPrice()
        try await finishADrawing()
        leaves("not after the app was closed and opened again")
    }

    func testThePriceStaysAwayWhenItHasNoBusinessThere() async throws {
        let bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        try await bank.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        try await finishADrawing()
        await desk.unlock.askPrice()
        XCTAssertNil(desk.unlock.offer)
        leaves("no price, no page")
        try await bank.setSimulatedError(nil, forAPI: .loadProducts)

        desk = freshDesk()
        await desk.unlock.askPrice()
        desk.choices.sawPrice = true
        try await finishADrawing()
        leaves("they saw it before, by tapping a locked picture")

        store.removePersistentDomain(forName: "desk")
        desk = freshDesk()
        await desk.unlock.askPrice()
        try skipWithoutAppleStore()
        let answer = await payPatiently(desk.unlock)
        XCTAssertEqual(answer, .opened)
        try await finishADrawing()
        desk.lockedBy = .settings
        desk.unlockClosed()
        XCTAssertEqual(desk.screen, .finished)
        XCTAssertNil(desk.note, "Settings says it by itself")
        desk.lockedBy = .finished
        desk.unlockClosed()
        XCTAssertEqual(desk.screen, .finished, "after paying they stay with their drawing")
        XCTAssertEqual(desk.note, "Everything is open. Thank you.")
        desk.lockedBy = .picture
        desk.unlockClosed()
        XCTAssertEqual(desk.screen, .look, "after paying they carry on with the picture they picked")
        leaves("they have the plan")
        desk.lockedBy = .photo
        desk.unlockClosed()
        XCTAssertEqual(desk.screen, .pictures, "no picture was picked, so there is nothing to carry on with")
        bank.clearTransactions()
    }

    /// Two screens in quick succession: the second one gets its full moment too.
    func testAQuickSecondScreenGetsItsMoment() async throws {
        desk.leaveWelcome()
        try await Task.sleep(for: .milliseconds(250))
        desk.backToPictures()
        try await Task.sleep(for: .milliseconds(230))
        XCTAssertTrue(desk.isTurning)
    }

    /// A second tap right after a screen changed does nothing. That must be over before a person has read the new screen.
    func testTapsCountAgainSoonAfterAScreenChanged() async throws {
        try await finishADrawing()
        XCTAssertTrue(desk.isTurning)
        let began = Date.now
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertTrue(desk.isTurning, "long enough for a double tap")
        try await wait("taps count again") { !desk.isTurning }
        XCTAssertLessThan(Date.now.timeIntervalSince(began), 1.5)
    }

    func testAPictureFromTheMonthlyPageOpensAfterThePageIsGone() throws {
        desk.showsMonths = true
        desk.chooseAfterClosing(try XCTUnwrap(Batch.all.first?.pictures.first))
        XCTAssertFalse(desk.showsMonths)
        XCTAssertNil(desk.lockedBy)
        desk.monthsClosed()
        XCTAssertEqual(desk.lockedBy, .picture)
        desk.unlockClosed()
        desk.monthsClosed()
        XCTAssertNil(desk.lockedBy, "only once")
    }

    func testTheScreenStaysAwakeOnlyWhileLocked() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        desk.lock()
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled)
        desk.liftLock()
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        desk.lock()
        desk.leaveTrace()
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
    }

    /// The hand leaves: the guide steps aside for a moment. The hand is back, or time is up: it returns.
    func testTheGuideStepsAsideWhenTheHandLeaves() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.hand(.left)
        XCTAssertFalse(desk.isLooking, "never before the picture is locked")
        desk.lock()
        desk.hand(.left)
        XCTAssertTrue(desk.isLooking)
        XCTAssertNotNil(desk.note, "says once what happens")
        desk.hand(.cameBack)
        XCTAssertFalse(desk.isLooking)
        XCTAssertTrue(freshDesk().choices.sawLift, "the message comes up once")
        desk.hand(.left)
        try await Task.sleep(for: .seconds(1.5))
        desk.hand(.left)
        let began = Date.now
        try await wait("it comes back by itself") { !desk.isLooking }
        XCTAssertEqual(Date.now.timeIntervalSince(began), 3, accuracy: 1, "three seconds from the last time")
        desk.hand(.left)
        desk.liftLock()
        XCTAssertFalse(desk.isLooking, "nobody can place a picture they don't see")
        XCTAssertFalse(desk.camera.isWatchingHand)
        desk.lock()
        XCTAssertTrue(desk.camera.isWatchingHand)
        desk.hand(.left)
        desk.switchLiftToLook(false)
        XCTAssertFalse(desk.isLooking, "the guide is back at once")
        XCTAssertFalse(desk.camera.isWatchingHand)
        desk.hand(.left)
        XCTAssertFalse(desk.isLooking, "switched off")
        XCTAssertFalse(freshDesk().choices.liftsToLook, "and it stays off")
        desk.switchLiftToLook(true)
        XCTAssertTrue(desk.camera.isWatchingHand, "on again without locking again")
        desk.leaveTrace()
    }

    /// The parts belong to a locked picture. Moving it or opening it again starts with the whole one.
    func testPartsGoAwayWhenThePictureMoves() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.drawInParts(with: .left)
        XCTAssertNil(desk.parts, "nothing to divide until the picture is locked")
        desk.lock()
        await desk.work?.redraw()
        desk.drawInParts(with: .left)
        XCTAssertEqual(desk.parts?.count, 6)
        desk.liftLock()
        XCTAssertNil(desk.parts)
        desk.lock()
        desk.drawInParts(with: .right)
        desk.leaveTrace()
        try await openCamera()
        XCTAssertNil(desk.parts)
    }

    /// Every few seconds the app looks at the page again. If that falls between a knock and the answer to it, the knock still counts.
    func testAKnockIsNoticedWhenThePageWasJustLookedAt() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        try await wait("the page was looked at") { desk.lastGoodFrame != nil }
        desk.motion.pretendKnock()
        desk.camera.pretend.nudge()
        try await Task.sleep(for: .seconds(7))
        await desk.checkForMove(turned: 2)
        XCTAssertEqual(desk.tracing, .moved)
    }

    /// Back, and straight into the drawing again, before the camera had time to rest.
    func testGoingStraightBackKeepsTheCameraOn() async throws {
        desk.choices.makesTimeLapse = true
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        try await Task.sleep(for: .seconds(1))
        desk.leaveTrace()
        desk.resume(try XCTUnwrap(desk.drafts.cards.first).id)
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(desk.camera.status, .live)
    }

    /// A call comes in, or the app is swiped away: everything about the drawing is still there.
    func testNothingIsLostWhenTheAppIsClosed() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        let work = try XCTUnwrap(desk.work)
        work.look = Look(style: .shading, detail: 0.8, isFlipped: true)
        try await openCamera()
        work.placement = Placement(x: 0.4, y: 0.3, scale: 1.3, angle: 0.2)
        desk.lock()
        work.strength = 0.4
        desk.wentAway()
        let later = freshDesk()
        let card = try XCTUnwrap(later.drafts.cards.first)
        XCTAssertEqual(card.title, "Amaryllis")
        later.resume(card.id)
        let again = try XCTUnwrap(later.work)
        XCTAssertEqual(again.look, work.look)
        XCTAssertEqual(again.placement, work.placement)
        XCTAssertEqual(again.strength, 0.4)
        later.camera.turnOff()
    }

    func testChoicesAreRemembered() {
        desk.choices.guideColor = .blue
        desk.choices.makesTimeLapse = true
        desk.leaveWelcome()
        XCTAssertEqual(desk.screen, .pictures)
        let later = freshDesk()
        XCTAssertEqual(later.choices.guideColor, .blue)
        XCTAssertTrue(later.choices.makesTimeLapse)
        XCTAssertEqual(later.screen, .pictures, "the welcome comes up once")
    }

    func testTimeLapseIsOffUntilAskedFor() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        XCTAssertFalse(desk.isRecording)
        desk.liftLock()
        desk.choices.makesTimeLapse = true
        desk.lock()
        XCTAssertTrue(desk.isRecording)
        desk.liftLock()
        XCTAssertFalse(desk.isRecording, "moving the picture isn't drawing")
        desk.lock()
        XCTAssertTrue(desk.isRecording)
        desk.leaveTrace()
        XCTAssertFalse(desk.isRecording)
    }

    // MARK: What the line breaker found untested

    func testAMessageStaysLongEnoughAndGoesAway() async throws {
        desk.say("Everything is open. Thank you.")
        XCTAssertEqual(desk.note, "Everything is open. Thank you.")
        try await Task.sleep(for: .seconds(2))
        desk.say("That drawing couldn’t be opened.")
        try await Task.sleep(for: .seconds(3))
        XCTAssertEqual(desk.note, "That drawing couldn’t be opened.", "the clock of the first message doesn't count for the second")
        desk.say("Everything is open. Thank you.")
        try await Task.sleep(for: .seconds(5.5))
        XCTAssertNil(desk.note, "a short one doesn't lie over the picture for long")
        // This one takes longer to read, so it stays longer than the usual four seconds.
        desk.say("The time-lapse stopped because your iPhone is full. You can keep drawing.")
        try await Task.sleep(for: .seconds(4.6))
        XCTAssertNotNil(desk.note)
        let end = Date.now + 4
        while desk.note != nil, Date.now < end { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertNil(desk.note)
    }

    func testAPhotoWithASubjectLosesItsBackground() async throws {
        let car = try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: "toy-car", withExtension: "png")))
        let choosing = Task { await desk.choose(photo: car) }
        // A small picture is ready within a blink, so this looks all the time.
        while !desk.isLoadingPhoto, desk.work == nil { await Task.yield() }
        XCTAssertTrue(desk.isLoadingPhoto, "it says that it is working")
        await choosing.value
        XCTAssertFalse(desk.isLoadingPhoto)
        let work = try XCTUnwrap(desk.work)
        XCTAssertNotNil(work.cutOut)
        XCTAssertTrue(work.look.removesBackground)
        XCTAssertEqual(work.title, "My photo")
    }

    /// The first time there is a page about resting the phone. Later it is left out.
    func testTheWayToTheCameraAndBack() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        desk.putOnPaper()
        XCTAssertEqual(desk.screen, .stand)
        desk.backToLook()
        XCTAssertEqual(desk.screen, .look)
        desk.putOnPaper()
        try await openCamera()
        XCTAssertEqual(desk.screen, .trace)
        desk.leaveTrace()
        XCTAssertEqual(desk.screen, .look, "nothing was drawn yet, so it goes back one step")
        XCTAssertEqual(desk.camera.status, .off)
        XCTAssertTrue(desk.drafts.cards.isEmpty)
        desk.putOnPaper()
        XCTAssertEqual(desk.screen, .trace)
        try await wait("the camera starts") { desk.camera.status == .live }
    }

    /// Only what was locked over paper waits under Keep going, also when another drawing was locked before.
    func testLookingAtAnotherPictureLeavesNoDrawingBehind() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        desk.work?.strength = 0.3
        desk.leaveTrace()
        XCTAssertNil(desk.work)
        XCTAssertEqual(desk.drafts.cards.count, 1)
        XCTAssertEqual(desk.drafts.open(try XCTUnwrap(desk.drafts.cards.first).id)?.strength, 0.3, "changes made while drawing are kept")
        desk.choose(try XCTUnwrap(Catalog.all.last { $0.free }))
        try await openCamera()
        desk.leaveTrace()
        XCTAssertEqual(desk.screen, .look)
        XCTAssertEqual(desk.drafts.cards.map(\.title), ["Amaryllis"])
    }

    func testADrawingThatIsGoneSaysSo() {
        desk.choose(Catalog.all[0])
        guard let gone = desk.work else { return XCTFail("the first picture is free") }
        desk.drafts.save(gone, preview: nil)
        desk.backToPictures()
        XCTAssertEqual(desk.drafts.cards.count, 1)
        try? FileManager.default.removeItem(at: desk.drafts.folder(for: gone.id))
        desk.resume(gone.id)
        XCTAssertTrue(desk.drafts.cards.isEmpty, "its card goes away")
        XCTAssertEqual(desk.note, "That drawing couldn’t be opened.")
        XCTAssertNil(desk.work)
        XCTAssertNotEqual(desk.screen, .trace)
    }

    private func bump() async throws {
        try await wait("the page was looked at") { desk.lastGoodFrame != nil }
        desk.camera.pretend.nudge()
        try await Task.sleep(for: .seconds(1))
        desk.hand(.left)
        await desk.checkForMove(turned: 2)
        XCTAssertEqual(desk.tracing, .moved)
        XCTAssertFalse(desk.isLooking)
        XCTAssertFalse(desk.camera.isWatchingHand)
    }

    /// While a picture is locked the camera holds still and the page is looked at. Both stop as soon as nobody needs them.
    func testNothingKeepsRunningThatNobodyNeeds() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        XCTAssertFalse(desk.camera.isFrozen)
        desk.lock()
        XCTAssertTrue(desk.camera.isFrozen)
        let first = try XCTUnwrap(desk.frameKeeper)
        await desk.checkForMove(turned: 2)
        XCTAssertTrue(first.isCancelled, "never two at once")
        let second = try XCTUnwrap(desk.frameKeeper)
        XCTAssertFalse(second.isCancelled)
        desk.liftLock()
        XCTAssertTrue(second.isCancelled)
        XCTAssertFalse(desk.camera.isFrozen)
        desk.lock()
        try await wait("the page was looked at") { desk.lastGoodFrame != nil }
        let third = try XCTUnwrap(desk.frameKeeper)
        desk.wentAway()
        XCTAssertTrue(third.isCancelled)
        try await wait("the camera rests") { desk.camera.status == .off }
        desk.liftLock()
        desk.cameBack()
        try await wait("the camera starts") { desk.camera.status == .live }
        desk.lock()
        XCTAssertNil(desk.lastGoodFrame, "an older look at the page doesn't count for a new lock")
    }

    /// An hour of drawing changes the page, so what a knock is compared with has to be recent.
    func testThePageIsLookedAtEveryFewSeconds() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        try await wait("the page was looked at") { desk.lastGoodFrame != nil }
        let first = desk.lastGoodFrame, began = Date.now
        try await wait("and again") { desk.lastGoodFrame !== first }
        XCTAssertLessThan(Date.now.timeIntervalSince(began), 8)
        XCTAssertGreaterThan(Date.now.timeIntervalSince(began), 3, "all the time would warm the phone for nothing")
    }

    /// Opened from Keep going, looked at, and closed without a tap on Lock: it is still a started drawing.
    func testLookingAtAStartedDrawingKeepsIt() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        desk.leaveTrace()
        try await wait("the camera rests") { desk.camera.status == .off }
        desk = freshDesk()
        desk.resume(try XCTUnwrap(desk.drafts.cards.first).id)
        desk.leaveTrace()
        XCTAssertEqual(desk.screen, .pictures)
        XCTAssertEqual(desk.drafts.cards.count, 1)
    }

    /// The pretend knock moves, turns and enlarges the paper by known amounts. The guide has to follow all of it.
    func testLineUpPutsTheGuideWhereThePaperWent() async throws {
        let screen = CGSize(width: 500, height: 700)
        desk.choices.makesTimeLapse = true
        desk.onScreen(screen)
        desk.onScreen(.zero)
        desk.onScreen(CGSize(width: 390, height: 0))
        desk.onScreen(CGSize(width: 0, height: 844))
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        let paper = try XCTUnwrap(desk.camera.pretend.picture), before = try XCTUnwrap(desk.work).placement
        desk.lock()
        try await bump()
        await desk.lineUp()
        XCTAssertEqual(desk.tracing, .locked)
        XCTAssertTrue(desk.isRecording)
        XCTAssertTrue(desk.camera.isWatchingHand, "everything goes on as before")
        let (a, b, x, y) = (1.22 * cos(0.03), 1.22 * sin(0.03), Double(paper.width) / 2, Double(paper.height) / 2)
        let knock = Similarity(a: a, b: b, tx: x + 34 - a * x + b * y, ty: y + 22 - b * x - a * y)
        let wanted = before.moved(by: knock.onScreen(screen, frame: CGSize(width: paper.width, height: paper.height)), in: screen)
        let work = try XCTUnwrap(desk.work)
        XCTAssertEqual(work.placement.x, wanted.x, accuracy: 0.02)
        XCTAssertEqual(work.placement.y, wanted.y, accuracy: 0.02)
        XCTAssertEqual(work.placement.scale, wanted.scale, accuracy: 0.03)
        XCTAssertEqual(work.placement.angle, wanted.angle, accuracy: 0.01)
        XCTAssertEqual(desk.drafts.open(work.id)?.placement, work.placement, "kept for later")
        desk.leaveTrace()
    }

    func testDraggingInsteadOfLineUp() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        desk.dragInstead(because: "The page couldn’t be matched. Drag the picture back into place.")
        XCTAssertEqual(desk.tracing, .placing)
        XCTAssertEqual(desk.note, "The page couldn’t be matched. Drag the picture back into place.")
    }

    private func goAway() async throws {
        desk.wentAway()
        XCTAssertFalse(desk.isRecording)
        try await wait("the camera rests") { desk.camera.status == .off }
    }

    /// A call comes in and nobody touches the phone.
    func testComingBackGoesOnWhereItWas() async throws {
        desk.choices.makesTimeLapse = true
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        try await goAway()
        desk.cameBack()
        try await wait("the camera starts") { desk.camera.status == .live }
        XCTAssertEqual(desk.tracing, .placing)
        desk.lock()
        try await wait("the page was looked at") { desk.lastGoodFrame != nil }
        try await goAway()
        desk.cameBack()
        try await wait("it films again") { desk.isRecording }
        XCTAssertEqual(desk.tracing, .locked)
        XCTAssertEqual(desk.camera.status, .live)
        desk.leaveTrace()
    }

    /// Out and in again before the camera had time to stop.
    func testAwayForABlink() async throws {
        desk.choices.makesTimeLapse = true
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        try await wait("the page was looked at") { desk.lastGoodFrame != nil }
        desk.wentAway()
        desk.cameBack()
        try await wait("it films again") { desk.isRecording }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(desk.camera.status, .live)
        XCTAssertEqual(desk.tracing, .locked)
        desk.leaveTrace()
    }

    /// The camera shows nothing at that moment. Then only the turn of the phone counts.
    func testAKnockWithoutAPicture() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        for (turned, wanted) in [(0.5, Desk.Tracing.locked), (1.5, .moved)] {
            try await openCamera()
            desk.lock()
            try await wait("the page was looked at") { desk.lastGoodFrame != nil }
            desk.camera.turnOff()
            try await Task.sleep(for: .milliseconds(300))
            desk.hand(.left)
            XCTAssertTrue(desk.isLooking)
            await desk.checkForMove(turned: turned)
            XCTAssertEqual(desk.tracing, wanted)
            XCTAssertFalse(desk.isLooking, "the guide is back, so they can see what happened to it")
        }
    }

    /// The phone was picked up for the call.
    func testComingBackNoticesThatThePhoneMoved() async throws {
        desk.choices.makesTimeLapse = true
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        try await wait("the page was looked at") { desk.lastGoodFrame != nil }
        try await goAway()
        desk.camera.pretend.nudge()
        desk.cameBack()
        try await wait("it says so") { desk.tracing == .moved }
        XCTAssertFalse(desk.isRecording, "nothing is filmed until the guide is back in place")
        await desk.lineUp()
        XCTAssertEqual(desk.tracing, .locked)
        XCTAssertTrue(desk.isRecording)
        desk.leaveTrace()
    }

    /// Gone again before the page was ever looked at. Then the app can't know, so it asks.
    func testComingBackWithoutAnythingToCompare() async throws {
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        try await goAway()
        XCTAssertNil(desk.lastGoodFrame)
        desk.cameBack()
        try await wait("it asks") { desk.tracing == .moved }
    }

    /// Coming back to any other screen leaves the camera alone.
    func testComingBackToThePictures() async throws {
        desk.leaveWelcome()
        desk.wentAway()
        desk.cameBack()
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(desk.screen, .pictures)
        XCTAssertEqual(desk.camera.status, .off)
    }

    /// Drawn on two evenings: one film of both, and the page at the end.
    func testTwoSittingsMakeOneFilm() async throws {
        desk.choices.makesTimeLapse = true
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        let id = try XCTUnwrap(desk.work).id
        try await openCamera()
        desk.lock()
        try await Task.sleep(for: .seconds(2.5))
        desk.leaveTrace()
        try await wait("the first evening is kept") { desk.drafts.open(id)?.clips.count == 1 }
        desk.resume(id)
        try await wait("the camera starts") { desk.camera.status == .live }
        desk.lock()
        try await Task.sleep(for: .seconds(2.5))
        let finishing = Task { await desk.finish() }
        while !desk.isFinishing { await Task.yield() }
        await desk.finish()
        XCTAssertTrue(desk.isFinishing, "a second tap changes nothing")
        await finishing.value
        XCTAssertFalse(desk.isFinishing)
        XCTAssertFalse(desk.isRecording)
        XCTAssertEqual(desk.camera.status, .off)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        XCTAssertEqual(desk.drafts.open(id)?.clips.count, 2)
        let drawing = try XCTUnwrap(desk.drawing)
        XCTAssertEqual(drawing.film?.lastPathComponent, "film.mov")
        XCTAssertEqual(drawing.filmSeconds, 4.0 / 30, accuracy: 0.07)

        desk.keepDrawing()
        XCTAssertNil(desk.drawing)
        XCTAssertEqual(desk.screen, .trace)
        try await wait("the camera starts again") { desk.camera.status == .live }
        desk.lock()
        XCTAssertEqual(desk.tracing, .locked)
        desk.leaveTrace()
    }

    /// Nothing can be written. They can still draw, and are told what is missing.
    func testAFullPhoneSaysSoAndGoesOn() async throws {
        try Data().write(to: place)
        desk.choices.makesTimeLapse = true
        desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
        try await openCamera()
        desk.lock()
        XCTAssertEqual(desk.note, "Your iPhone is full, so this drawing can’t be kept for later.")
        try await wait("the film stops") { !desk.isRecording }
        XCTAssertEqual(desk.note, "The time-lapse stopped because your iPhone is full. You can keep drawing.")
        XCTAssertEqual(desk.tracing, .locked)
    }

    /// The small picture under Keep going is small, and mirrored when the guide is.
    func testTheSmallPictureLooksLikeTheGuide() async throws {
        func left(of picture: CGImage) throws -> Double {
            let side = 100
            var cover = [UInt8](repeating: 0, count: side * side)
            let canvas = try XCTUnwrap(CGContext(data: &cover, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
                                                 space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue))
            canvas.draw(picture, in: CGRect(x: 0, y: 0, width: side, height: side))
            let all = cover.reduce(0) { $0 + Double($1) }
            XCTAssertGreaterThan(all, 0, "not empty")
            return cover.enumerated().filter { $0.offset % side < side / 2 }.reduce(0) { $0 + Double($1.element) } / all
        }
        var guide = 0.0
        func lefts(isFlipped: Bool) async throws -> Double {
            desk.choose(try XCTUnwrap(Catalog.picture("amaryllis")))
            let work = try XCTUnwrap(desk.work)
            work.look.isFlipped = isFlipped
            await work.redraw()
            guide = try left(of: XCTUnwrap(work.guide?.image.cgImage))
            try await openCamera()
            desk.lock()
            let small = try XCTUnwrap(desk.drafts.cards.first?.preview?.cgImage)
            XCTAssertLessThanOrEqual(max(small.width, small.height), 1080)
            XCTAssertGreaterThan(max(small.width, small.height), 300)
            var one = [UInt8](repeating: 0, count: 4)
            let dot = try XCTUnwrap(CGContext(data: &one, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            dot.interpolationQuality = .medium
            dot.draw(small, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            XCTAssertGreaterThan(one[3], 0)
            // The app's ink is a very dark green, and the bare stencil is black.
            XCTAssertGreaterThan(Double(one[1]) / Double(max(one[3], 1)), 0.08, "lines are drawn in ink")
            desk.leaveTrace()
            desk.drafts.remove(work.id)
            return try left(of: small)
        }
        let usual = try await lefts(isFlipped: false), mirrored = try await lefts(isFlipped: true)
        XCTAssertGreaterThan(abs(usual - 0.5), 0.01, "a picture with two different halves")
        XCTAssertEqual(usual, guide, accuracy: 0.005)
        XCTAssertEqual(mirrored, 1 - usual, accuracy: 0.005)
    }
}
