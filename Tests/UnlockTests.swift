import StoreKit
import StoreKitTest
import XCTest
@testable import OntoPaper

extension SKTestSession {
    /// Apple's test store lists a payment a moment after the app has heard of it.
    @MainActor
    func firstPayment() async throws -> SKTestTransaction {
        for _ in 0..<100 where allTransactions().isEmpty { try await Task.sleep(for: .milliseconds(100)) }
        return try XCTUnwrap(allTransactions().first)
    }
}

extension XCTestCase {
    /// Apple's test store needs a moment to forget a problem it was told to have. A person would tap again, too.
    @MainActor
    func payPatiently(_ unlock: Unlock) async -> Unlock.Answer {
        var answer = await unlock.pay()
        for _ in 0..<8 where answer != .opened {
            try? await Task.sleep(for: .seconds(1))
            answer = await unlock.pay()
        }
        return answer
    }
}

/// Everything that can happen between tapping the price and the plan running out, in Apple's test store.
@MainActor
final class UnlockTests: XCTestCase {
    private var bank: SKTestSession!
    private var unlock: Unlock!
    private var watch: Task<Void, Never>?

    override func setUp() async throws {
        bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank.disableDialogs = true
        try await Task.sleep(for: .seconds(2))
        unlock = Unlock()
        await unlock.askPrice()
        try XCTSkipIf(unlock.offer == nil && ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion: 26, minorVersion: 3, patchVersion: 0)),
                      "Apple's test store doesn't answer on this iOS version")
        watch = Task { [unlock] in await unlock?.keepWatch() }
    }

    override func tearDown() async throws {
        watch?.cancel()
        bank.resetToDefaultState()
        bank.clearTransactions()
    }

    private var newest: SKTestTransaction? { bank.allTransactions().max { $0.identifier < $1.identifier } }
    private var paid: [SKTestTransaction] { bank.allTransactions().filter { $0.state == .purchased } }

    private func wait(_ what: String, until isTrue: () -> Bool) async throws {
        // Mostly under a second. On a simulator that has just started, Apple's test store once needed minutes.
        let end = Date.now + 180
        while !isTrue(), Date.now < end { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertTrue(isTrue(), what)
    }

    func testThePlanIsPaidByTheMonthWithoutATrial() async throws {
        let offer = try XCTUnwrap(unlock.offer)
        XCTAssertEqual(offer.price, Decimal(string: "4.99"))
        XCTAssertEqual(offer.type, .autoRenewable)
        let terms = try XCTUnwrap(offer.subscription)
        XCTAssertEqual(terms.subscriptionPeriod.unit, .month)
        XCTAssertEqual(terms.subscriptionPeriod.value, 1, "the paid screen says a month")
        XCTAssertNil(terms.introductoryOffer)
        XCTAssertEqual(offer.displayName, Facts.plan)
    }

    func testPriceIsWrittenTheLocalWay() async throws {
        bank.locale = Locale(identifier: "de_DE")
        bank.storefront = "DEU"
        let abroad = Unlock()
        await abroad.askPrice()
        XCTAssertTrue(try XCTUnwrap(abroad.offer).displayPrice.contains("4,99"), abroad.offer?.displayPrice ?? "")
    }

    func testPayingOpensAndARefundLocksAgain() async throws {
        XCTAssertFalse(unlock.isOpen)
        // Clearing the test store before each test can come through late and take the new payment with it.
        var answer: Unlock.Answer?
        for _ in 0..<5 where paid.isEmpty {
            answer = await payPatiently(unlock)
            try await Task.sleep(for: .seconds(1))
        }
        XCTAssertEqual(answer, .opened)
        XCTAssertTrue(unlock.isOpen)
        let payment = try await bank.firstPayment()
        try bank.refundTransaction(identifier: payment.identifier)
        try await wait("a refund locks it again") { !unlock.isOpen }
    }

    /// The app was just opened. Nobody has to visit a page with a price first.
    func testThePriceComesByItself() async throws {
        let fresh = Unlock()
        let watching = Task { await fresh.keepWatch() }
        defer { watching.cancel() }
        try await wait("the price") { fresh.offer != nil }
    }

    /// Someone who pays opens the app the next day, and everything is open without a tap.
    func testThePlanIsStillOpenAfterTheAppWasClosed() async throws {
        let answer = await payPatiently(unlock)
        XCTAssertEqual(answer, .opened)
        watch?.cancel()
        try await Task.sleep(for: .seconds(2))
        let nextDay = Unlock()
        XCTAssertFalse(nextDay.isOpen)
        let watching = Task { await nextDay.keepWatch() }
        defer { watching.cancel() }
        try await wait("it is open by itself") { nextDay.isOpen }
    }

    /// Apple's news can come late or never. Paying opens the plan without it, and it closes by itself on the day.
    func testItWorksWithoutNewsFromApple() async throws {
        watch?.cancel()
        bank.timeRate = .oneRenewalEveryThirtySeconds
        let quiet = Unlock()
        let answer = await payPatiently(quiet)
        XCTAssertEqual(answer, .opened)
        var waiting = 0
        for await _ in Transaction.unfinished { waiting += 1 }
        XCTAssertEqual(waiting, 0, "a payment that isn't put away comes back at every start")
        try bank.disableAutoRenewForTransaction(identifier: await bank.firstPayment().identifier)
        let end = Date.now + 150
        while quiet.isOpen, Date.now < end { try await Task.sleep(for: .milliseconds(200)) }
        XCTAssertFalse(quiet.isOpen, "the month is over: \(quiet.standing)")
    }

    func testRestoreOnANewPhone() async throws {
        let nothing = await unlock.restore()
        XCTAssertFalse(nothing)
        _ = await unlock.pay()
        let newPhone = Unlock()
        XCTAssertFalse(newPhone.isOpen)
        let found = await newPhone.restore()
        XCTAssertTrue(found)
    }

    func testChangingYourMindSaysNothing() async throws {
        try await bank.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        let answer = await unlock.pay()
        XCTAssertEqual(answer, .changedMind)
        XCTAssertFalse(unlock.isOpen)
        XCTAssertTrue(paid.isEmpty)
    }

    func testAPaymentThatFailsChargesNothingAndCanBeTriedAgain() async throws {
        bank.failTransactionsEnabled = true
        guard case .problem(let words) = await unlock.pay() else { return XCTFail("it has to say what happened") }
        XCTAssertTrue(words.contains("nothing was charged"))
        XCTAssertFalse(unlock.isOpen)
        XCTAssertTrue(paid.isEmpty)
        // Once a payment has failed, this test store refuses every later one, whatever it is told.
        // So the store is replaced, and the app's side stays as the failed payment left it.
        watch?.cancel()
        bank.resetToDefaultState()
        bank.clearTransactions()
        bank = try SKTestSession(configurationFileNamed: "OntoPaper")
        bank.disableDialogs = true
        watch = Task { [unlock] in await unlock?.keepWatch() }
        let again = await payPatiently(unlock)
        XCTAssertEqual(again, .opened)
    }

    func testWithoutTheAppStoreBuyersStayOpenAndOthersCanTryAgain() async throws {
        _ = await unlock.pay()
        try await bank.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        let offline = Unlock()
        await offline.askPrice()
        await offline.look()
        XCTAssertNil(offline.offer)
        XCTAssertTrue(offline.isOutOfReach)
        XCTAssertTrue(offline.isOpen, "someone who paid never needs a connection")
        try await bank.setSimulatedError(nil, forAPI: .loadProducts)
        await offline.askPrice()
        XCTAssertNotNil(offline.offer)
        XCTAssertFalse(offline.isOutOfReach)
    }

    func testAParentSaysYes() async throws {
        bank.askToBuyEnabled = true
        let answer = await unlock.pay()
        XCTAssertEqual(answer, .needsApproval)
        XCTAssertFalse(unlock.isOpen)
        try bank.approveAskToBuyTransaction(identifier: await bank.firstPayment().identifier)
        try await wait("it opens by itself") { unlock.isOpen }
    }

    func testAParentSaysNo() async throws {
        bank.askToBuyEnabled = true
        _ = await unlock.pay()
        try bank.declineAskToBuyTransaction(identifier: await bank.firstPayment().identifier)
        try await Task.sleep(for: .seconds(2))
        XCTAssertFalse(unlock.isOpen)
    }

    /// Apple sometimes stops a payment, for example to have new terms accepted, and finishes it later.
    func testAnInterruptedPaymentFinishesLaterAndOnlyOnce() async throws {
        bank.interruptedPurchasesEnabled = true
        let answer = await unlock.pay()
        XCTAssertNotEqual(answer, .opened)
        XCTAssertFalse(unlock.isOpen)
        bank.interruptedPurchasesEnabled = false
        try bank.resolveIssueForTransaction(identifier: await bank.firstPayment().identifier)
        let end = Date.now + 40
        while !unlock.isOpen, Date.now < end {
            try await Task.sleep(for: .seconds(1))
            await unlock.look()
        }
        XCTAssertTrue(unlock.isOpen, "\(bank.allTransactions().map { ($0.state.rawValue, $0.hasPurchaseIssue) })")
        XCTAssertEqual(paid.count, 1)
    }

    // MARK: Month after month

    private func subscribe() async throws -> UInt {
        let answer = await unlock.pay()
        XCTAssertEqual(answer, .opened)
        let payment = try XCTUnwrap(newest)
        return payment.identifier
    }

    func testTheNextMonthKeepsItOpen() async throws {
        _ = try await subscribe()
        guard case .renews(let first) = unlock.standing else { return XCTFail("\(unlock.standing)") }
        XCTAssertGreaterThan(first, .now)
        try bank.forceRenewalOfSubscription(productIdentifier: Unlock.id)
        try await wait("the renewal is noticed") { paid.count == 2 }
        await unlock.look()
        XCTAssertTrue(unlock.isOpen)
        guard case .renews = unlock.standing else { return XCTFail("\(unlock.standing)") }
    }

    func testCancelledStaysOpenUntilTheMonthIsOver() async throws {
        let payment = try await subscribe()
        try bank.disableAutoRenewForTransaction(identifier: payment)
        try await wait("Settings says until when") { if case .ends = unlock.standing { true } else { false } }
        XCTAssertTrue(unlock.isOpen)
        try bank.expireSubscription(productIdentifier: Unlock.id)
        try await wait("it closes when the month is over") { !unlock.isOpen }
        XCTAssertEqual(unlock.standing, .none)
        let again = await unlock.pay()
        XCTAssertEqual(again, .opened, "and can be started again")
    }

    func testAnUnpaidRenewalClosesAndPayingOpensItAgain() async throws {
        _ = try await subscribe()
        bank.shouldEnterBillingRetryOnRenewal = true
        try bank.forceRenewalOfSubscription(productIdentifier: Unlock.id)
        try await wait("it closes and says why") { !unlock.isOpen && unlock.standing == .paymentTrouble }
        bank.shouldEnterBillingRetryOnRenewal = false
        try bank.resolveIssueForTransaction(identifier: XCTUnwrap(newest).identifier)
        try await wait("it opens by itself") { unlock.isOpen }
    }

    func testGraceDaysKeepItOpen() async throws {
        _ = try await subscribe()
        bank.billingGracePeriodIsEnabled = true
        bank.shouldEnterBillingRetryOnRenewal = true
        try bank.forceRenewalOfSubscription(productIdentifier: Unlock.id)
        try await wait("Settings mentions the payment") { unlock.standing == .paymentTrouble }
        XCTAssertTrue(unlock.isOpen)
    }

    func testABoughtPlanOnAnotherPhoneOpensThisOne() async throws {
        _ = try await bank.buyProduct(identifier: Unlock.id)
        try await wait("without a tap") { unlock.isOpen }
    }
}
