import StoreKit
import StoreKitTest
import XCTest
@testable import OntoPaper

/// Everything that can happen between tapping the price and owning the app, in Apple's test store.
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

    private var paid: [SKTestTransaction] { bank.allTransactions().filter { $0.state == .purchased } }

    private func wait(_ what: String, until isTrue: () -> Bool) async throws {
        let end = Date.now + 25
        while !isTrue(), Date.now < end { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertTrue(isTrue(), what)
    }

    func testThePriceComesFromAppleAndIsPaidOnce() async throws {
        let offer = try XCTUnwrap(unlock.offer)
        XCTAssertEqual(offer.price, Decimal(string: "19.99"))
        XCTAssertEqual(offer.type, .nonConsumable, "one payment, never a subscription")
        XCTAssertTrue(offer.displayPrice.contains("19"))
    }

    func testPriceIsWrittenTheLocalWay() async throws {
        bank.locale = Locale(identifier: "de_DE")
        bank.storefront = "DEU"
        let abroad = Unlock()
        await abroad.askPrice()
        XCTAssertTrue(try XCTUnwrap(abroad.offer).displayPrice.contains("19,99"), abroad.offer?.displayPrice ?? "")
    }

    func testPayingOpensAndARefundLocksAgain() async throws {
        XCTAssertFalse(unlock.isOpen)
        let answer = await unlock.pay()
        XCTAssertEqual(answer, .opened)
        XCTAssertTrue(unlock.isOpen)
        let payment = try XCTUnwrap(bank.allTransactions().first)
        try bank.refundTransaction(identifier: payment.identifier)
        try await wait("a refund locks it again") { !unlock.isOpen }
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
        try await bank.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        guard case .problem(let words) = await unlock.pay() else { return XCTFail("it has to say what happened") }
        XCTAssertTrue(words.contains("nothing was charged"))
        XCTAssertFalse(unlock.isOpen)
        XCTAssertTrue(paid.isEmpty)
        bank.resetToDefaultState()
        try await bank.setSimulatedError(nil, forAPI: .purchase)
        let again = await unlock.pay()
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
        try bank.approveAskToBuyTransaction(identifier: XCTUnwrap(bank.allTransactions().first).identifier)
        try await wait("it opens by itself") { unlock.isOpen }
    }

    func testAParentSaysNo() async throws {
        bank.askToBuyEnabled = true
        _ = await unlock.pay()
        try bank.declineAskToBuyTransaction(identifier: XCTUnwrap(bank.allTransactions().first).identifier)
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
        try bank.resolveIssueForTransaction(identifier: XCTUnwrap(bank.allTransactions().first).identifier)
        let end = Date.now + 40
        while !unlock.isOpen, Date.now < end {
            try await Task.sleep(for: .seconds(1))
            await unlock.look()
        }
        XCTAssertTrue(unlock.isOpen, "\(bank.allTransactions().map { ($0.state.rawValue, $0.hasPurchaseIssue) })")
        XCTAssertEqual(paid.count, 1)
    }
}
