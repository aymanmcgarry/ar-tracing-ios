import Observation
import StoreKit

/// Everything opens with one payment, so there is one thing to sell and one thing to know: is it open?
@MainActor
@Observable
final class Unlock {
    enum Answer: Equatable { case opened, changedMind, needsApproval, problem(String) }

    nonisolated static let id = "ontopaper.everything"

    private(set) var isOpen = false
    /// What Apple says it costs here. Nil until the App Store has answered.
    private(set) var offer: Product?
    /// The App Store was asked for the price and didn’t answer.
    private(set) var isOutOfReach = false

    /// Runs as long as the app does. Hears about approvals, refunds and payments on another phone.
    func keepWatch() async {
        await look()
        await askPrice()
        for await news in Transaction.updates {
            await (try? news.payloadValue)?.finish()
            await look()
        }
    }

    func askPrice() async {
        guard offer == nil else { return }
        offer = try? await Product.products(for: [Self.id]).first
        isOutOfReach = offer == nil
    }

    /// Apple signs every receipt. One that can't be checked, or was refunded, doesn't count.
    func look() async {
        let receipt = try? await Transaction.latest(for: Self.id)?.payloadValue
        isOpen = receipt.map { $0.revocationDate == nil } ?? false
    }

    func pay() async -> Answer {
        await askPrice()
        guard let offer else { return .problem("The App Store can’t be reached. Check your connection and try again.") }
        let reply: Product.PurchaseResult
        do { reply = try await offer.purchase() } catch StoreKitError.userCancelled { return .changedMind } catch {
            return .problem("The payment didn’t go through, and nothing was charged. Please try again.")
        }
        if case .pending = reply { return .needsApproval }
        guard case .success(let signed) = reply else { return .changedMind }
        guard let receipt = try? signed.payloadValue else { return .problem("Apple couldn’t confirm the payment yet. Try Restore in a minute.") }
        await receipt.finish()
        await look()
        return .opened
    }

    /// For a new phone, or after deleting the app.
    func restore() async -> Bool {
        try? await AppStore.sync()
        await look()
        return isOpen
    }
}
