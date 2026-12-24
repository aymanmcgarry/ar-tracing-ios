import StoreKit
import StoreKitTest
import XCTest
@testable import OntoPaper

@MainActor
final class PurchaseTests: XCTestCase {
    func testOnePaymentOpensEverythingUntilRefunded() async throws {
        let store = try SKTestSession(configurationFileNamed: "OntoPaper")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
        let shop = Purchases()
        await shop.load()
        XCTAssertEqual(shop.shelf, .ready)
        XCTAssertEqual(shop.product?.price, Decimal(string: "19.99"))
        XCTAssertEqual(shop.product?.type, .nonConsumable)
        XCTAssertFalse(shop.isPaid)
        let result = await shop.buy()
        XCTAssertEqual(result, .bought)
        XCTAssertTrue(shop.isPaid)
        let found = await shop.restore()
        XCTAssertTrue(found)
        try store.refundTransaction(identifier: XCTUnwrap(store.allTransactions().first).identifier)
        for _ in 0..<40 where shop.isPaid {
            await shop.refresh()
            try await Task.sleep(for: .milliseconds(250))
        }
        XCTAssertFalse(shop.isPaid)
    }
}
