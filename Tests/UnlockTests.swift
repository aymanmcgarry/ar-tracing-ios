import StoreKit
import StoreKitTest
import XCTest
@testable import OntoPaper

@MainActor
final class UnlockTests: XCTestCase {
    /// Pays in Apple's test store, then takes the money back.
    func testOnePaymentOpensEverythingUntilRefunded() async throws {
        let bank = try SKTestSession.empty()
        let unlock = Unlock()
        await unlock.look()
        XCTAssertFalse(unlock.isOpen)
        await unlock.askPrice()
        let offer = try XCTUnwrap(unlock.offer)
        XCTAssertEqual(offer.price, Decimal(string: "19.99"))
        XCTAssertEqual(offer.type, .nonConsumable, "one payment, never a subscription")

        let answer = await unlock.pay()
        XCTAssertEqual(answer, .opened)
        XCTAssertTrue(unlock.isOpen)
        let newPhone = Unlock()
        let found = await newPhone.restore()
        XCTAssertTrue(found)

        let payment = try XCTUnwrap(bank.allTransactions().first)
        try bank.refundTransaction(identifier: payment.identifier)
        let end = Date.now + 10
        while unlock.isOpen, Date.now < end {
            try await Task.sleep(for: .milliseconds(200))
            await unlock.look()
        }
        XCTAssertFalse(unlock.isOpen)
    }
}

private extension SKTestSession {
    static func empty() throws -> SKTestSession {
        let session = try SKTestSession(configurationFileNamed: "OntoPaper")
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }
}
