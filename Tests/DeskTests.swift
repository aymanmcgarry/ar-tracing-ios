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
        leaves("they have the plan")
        bank.clearTransactions()
    }

    /// A second tap right after a screen changed does nothing. That must be over before a person has read the new screen.
    func testTapsCountAgainSoonAfterAScreenChanged() async throws {
        try await finishADrawing()
        XCTAssertTrue(desk.isTurning)
        let began = Date.now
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
        desk.hand(.left)
        try await wait("it comes back by itself") { !desk.isLooking }
        desk.hand(.left)
        desk.liftLock()
        XCTAssertFalse(desk.isLooking, "nobody can place a picture they don't see")
        desk.lock()
        desk.switchLiftToLook(false)
        desk.hand(.left)
        XCTAssertFalse(desk.isLooking, "switched off")
        XCTAssertFalse(freshDesk().choices.liftsToLook, "and it stays off")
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
        try await Task.sleep(for: .seconds(3))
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
        desk.leaveTrace()
        XCTAssertFalse(desk.isRecording)
    }
}
