import StoreKitTest
import XCTest
@testable import OntoPaper

/// For every way the plan can stand: what opens, and what Settings says about it.
@MainActor
final class PlanTests: XCTestCase {
    private var place: URL!
    private var desk: Desk!
    private var bank: SKTestSession!
    private var watch: Task<Void, Never>?

    override func setUp() async throws {
        bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        try await Task.sleep(for: .seconds(2))
        place = .temporaryDirectory.appending(path: "plan-\(UUID().uuidString)")
        let store = try XCTUnwrap(UserDefaults(suiteName: "plan"))
        store.removePersistentDomain(forName: "plan")
        desk = Desk(store: store, drafts: Drafts(folder: place))
        for photo in ["first", "second", "third"] { desk.allowance.count(photo) }
        await desk.unlock.askPrice()
    }

    override func tearDown() async throws {
        watch?.cancel()
        bank.resetToDefaultState()
        bank.clearTransactions()
        try? FileManager.default.removeItem(at: place)
    }

    private func wait(_ what: String, until isTrue: () -> Bool) async throws {
        let end = Date.now + 180
        while !isTrue(), Date.now < end { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertTrue(isTrue(), "\(what): \(desk.unlock.standing), open: \(desk.unlock.isOpen)")
    }

    private func subscribe() async throws -> SKTestTransaction {
        try XCTSkipIf(desk.unlock.offer == nil && ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion: 26, minorVersion: 3, patchVersion: 0)),
                      "Apple's test store doesn't answer on this iOS version")
        watch = Task { [desk] in await desk?.unlock.keepWatch() }
        let answer = await payPatiently(desk.unlock)
        XCTAssertEqual(answer, .opened)
        return try await bank.firstPayment()
    }

    /// The day the paid month ends, the way Americans write it, straight from the test store.
    private func lastDay(of payment: SKTestTransaction) throws -> String {
        let style = DateFormatter()
        style.locale = Locale(identifier: "en_US")
        style.dateFormat = "MMM d"
        return style.string(from: try XCTUnwrap(payment.expirationDate))
    }

    /// Taps a picture that is always free, one from the start, one from a monthly set and a fourth photo of their own.
    private func check(isOpen: Bool, says line: String, at spot: UInt = #line) async throws {
        XCTAssertEqual(desk.unlock.line, line, line: spot)
        let free = try XCTUnwrap(Catalog.all.first(where: \.free))
        let paid = try XCTUnwrap(Catalog.all.first { !$0.free && $0.month == nil })
        let monthly = try XCTUnwrap(Batch.all.last?.pictures.first)
        for (picture, opens) in [(free, true), (paid, isOpen), (monthly, isOpen)] {
            desk.choose(picture)
            XCTAssertEqual(desk.lockedBy, opens ? nil : .picture, picture.id, line: spot)
            XCTAssertEqual(desk.screen == .look, opens, picture.id, line: spot)
            desk.lockedBy = nil
            desk.backToPictures()
        }
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 150)).image { $0.fill(CGRect(x: 40, y: 40, width: 90, height: 60)) }
        await desk.choose(photo: photo.pngData())
        XCTAssertEqual(desk.lockedBy, isOpen ? nil : .photo, "a fourth photo", line: spot)
        XCTAssertEqual(desk.screen == .look, isOpen, "a fourth photo", line: spot)
    }

    func testWithoutThePlan() async throws {
        try XCTSkipIf(desk.unlock.offer == nil && ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion: 26, minorVersion: 3, patchVersion: 0)),
                      "Apple's test store doesn't answer on this iOS version")
        try await check(isOpen: false, says: "$4.99 a month")
    }

    func testWhileItRenews() async throws {
        let payment = try await subscribe()
        try await wait("it renews") { if case .renews = desk.unlock.standing { true } else { false } }
        try await check(isOpen: true, says: "Renews \(lastDay(of: payment))")
    }

    func testAfterCancelling() async throws {
        let payment = try await subscribe()
        try bank.disableAutoRenewForTransaction(identifier: payment.identifier)
        try await wait("it ends") { if case .ends = desk.unlock.standing { true } else { false } }
        try await check(isOpen: true, says: "Open until \(lastDay(of: payment))")
    }

    func testOnGraceDays() async throws {
        _ = try await subscribe()
        bank.billingGracePeriodIsEnabled = true
        bank.shouldEnterBillingRetryOnRenewal = true
        try bank.forceRenewalOfSubscription(productIdentifier: Unlock.id)
        try await wait("the card failed") { desk.unlock.standing == .paymentTrouble }
        try await check(isOpen: true, says: "Payment problem")
    }

    func testWhenTheMonthIsNotPaid() async throws {
        _ = try await subscribe()
        bank.shouldEnterBillingRetryOnRenewal = true
        try bank.forceRenewalOfSubscription(productIdentifier: Unlock.id)
        try await wait("the card failed") { desk.unlock.standing == .paymentTrouble && !desk.unlock.isOpen }
        try await check(isOpen: false, says: "Payment problem")
    }

    func testAfterARefund() async throws {
        let payment = try await subscribe()
        try bank.refundTransaction(identifier: payment.identifier)
        try await wait("it is locked again") { !desk.unlock.isOpen }
        try await check(isOpen: false, says: "$4.99 a month")
    }

    func testAfterItEnded() async throws {
        let payment = try await subscribe()
        try bank.disableAutoRenewForTransaction(identifier: payment.identifier)
        try bank.expireSubscription(productIdentifier: Unlock.id)
        try await wait("it is over") { !desk.unlock.isOpen }
        try await check(isOpen: false, says: "$4.99 a month")
    }

    /// The month runs out while they are in the middle of something. Apple says nothing at that moment, so the app has to look by itself.
    func testItClosesByItselfWhenTheMonthIsOver() async throws {
        bank.timeRate = .oneRenewalEveryThirtySeconds
        let payment = try await subscribe()
        try bank.disableAutoRenewForTransaction(identifier: payment.identifier)
        try await wait("it ends") { if case .ends = desk.unlock.standing { true } else { false } }
        guard case .ends(let end) = desk.unlock.standing else { return }
        XCTAssertLessThan(end.timeIntervalSinceNow, 60, "the test store's short month")
        while Date.now < end.addingTimeInterval(20), desk.unlock.isOpen { try await Task.sleep(for: .milliseconds(200)) }
        XCTAssertGreaterThan(Date.now, end.addingTimeInterval(-1), "not before the day they paid for")
        try await check(isOpen: false, says: "$4.99 a month")
    }

    /// The words alone, with a day that never changes. This one needs no store, so it runs on every iOS version.
    func testTheWordsForEachStanding() throws {
        let day = try XCTUnwrap(Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: 1, day: 26, hour: 12)))
        XCTAssertEqual(Unlock.Standing.none.words, "Open")
        XCTAssertEqual(Unlock.Standing.renews(day).words, "Renews Jan 26")
        XCTAssertEqual(Unlock.Standing.ends(day).words, "Open until Jan 26")
        XCTAssertEqual(Unlock.Standing.paymentTrouble.words, "Payment problem")
    }
}
