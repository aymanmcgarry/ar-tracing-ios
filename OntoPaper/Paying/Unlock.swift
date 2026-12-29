import Observation
import StoreKit

/// One plan, paid by the month. While it runs, everything is open.
@MainActor
@Observable
final class Unlock {
    enum Answer: Equatable { case opened, changedMind, needsApproval, problem(String) }

    /// Where the plan stands, for Settings.
    enum Standing: Equatable {
        case none
        case renews(Date)
        /// Cancelled, but paid until this day.
        case ends(Date)
        /// Apple couldn't charge the card. It may still be open while Apple tries again.
        case paymentTrouble

        var words: String {
            func short(_ day: Date) -> String { day.formatted(.dateTime.month(.abbreviated).day().locale(Facts.locale)) }
            return switch self {
            case .none: String(localized: "Open")
            case .renews(let day): String(localized: "Renews \(short(day))")
            case .ends(let day): String(localized: "Open until \(short(day))")
            case .paymentTrouble: String(localized: "Payment problem")
            }
        }
    }

    /// What Settings says next to the plan: how it stands, or what it costs. Nil while the price is on its way.
    var line: String? {
        if isOpen || standing == .paymentTrouble { return standing.words }
        return offer.map { String(localized: "\($0.displayPrice) a month") }
    }

    nonisolated static let id = "ontopaper.fullshelf.monthly"

    private(set) var isOpen = false
    private(set) var standing = Standing.none
    /// What Apple says it costs here. Nil until the App Store has answered.
    private(set) var offer: Product?
    /// The App Store was asked for the price and didn’t answer.
    private(set) var isOutOfReach = false
    /// Looks again right after the paid month is over, in case the app is still open then.
    @ObservationIgnored private var alarm: Task<Void, Never>?
    @ObservationIgnored private var looking: Task<Void, Never>?

    /// Runs as long as the app does. Hears about approvals, renewals, refunds and payments on another phone.
    func keepWatch() async {
        await look()
        await askPrice()
        async let changes: Void = watchStanding()
        for await news in Transaction.updates {
            await (try? news.payloadValue)?.finish()
            await look()
        }
        await changes
    }

    private func watchStanding() async {
        for await _ in Product.SubscriptionInfo.Status.updates { await look() }
    }

    func askPrice() async {
        guard offer == nil else { return }
        offer = try? await Product.products(for: [Self.id]).first
        isOutOfReach = offer == nil
    }

    /// Apple keeps the list of what is paid for right now, grace days included. It is signed, and works without a connection.
    /// One look at a time, so that an older answer never lands on top of a newer one.
    func look() async {
        let before = looking
        let mine = Task { await before?.value; await lookOnce() }
        looking = mine
        await mine.value
    }

    private func lookOnce() async {
        var receipt: Transaction?
        for await signed in Transaction.currentEntitlements {
            guard let paid = try? signed.payloadValue, paid.productID == Self.id, paid.revocationDate == nil else { continue }
            // iOS 27 also lists what a parent refused, with state 0, which isn't one of Apple's five, and a month Apple couldn't charge for.
            // Without an answer, such as offline, it counts as paid. Grace days have a state of their own and stay open.
            let state = await paid.subscriptionStatus?.state
            if state?.rawValue != 0, state != .inBillingRetryPeriod { receipt = paid }
        }
        let known = await standing(of: receipt)
        isOpen = receipt != nil
        standing = known
        alarm?.cancel()
        guard let end = receipt?.expirationDate else { return }
        // Apple's list can still hold the month a moment after its end, and grace days go past it. Then it looks again every minute.
        let pause = end > .now ? end.timeIntervalSinceNow + 1 : 60
        alarm = Task { [weak self] in
            try? await Task.sleep(for: .seconds(pause))
            if !Task.isCancelled { await self?.look() }
        }
    }

    private func standing(of receipt: Transaction?) async -> Standing {
        guard let receipt else {
            let last = try? await Transaction.latest(for: Self.id)?.payloadValue
            return await last?.subscriptionStatus?.state == .inBillingRetryPeriod ? .paymentTrouble : .none
        }
        guard let status = await receipt.subscriptionStatus, let end = receipt.expirationDate else { return .none }
        if status.state == .inGracePeriod { return .paymentTrouble }
        let renews = (try? status.renewalInfo.payloadValue.willAutoRenew) ?? true
        return renews ? .renews(end) : .ends(end)
    }

    func pay() async -> Answer {
        await askPrice()
        guard let offer else { return .problem(String(localized: "The App Store can’t be reached. Check your connection and try again.")) }
        var reply: Product.PurchaseResult
        do {
            reply = try await offer.purchase()
            // On iOS 27, someone whose plan had ended can be handed the old month again, and nothing new is sold. Once that is put away, buying works.
            if case .success(let signed) = reply, let old = try? signed.payloadValue, let end = old.expirationDate, end < .now {
                await old.finish()
                reply = try await offer.purchase()
            }
        } catch StoreKitError.userCancelled { return .changedMind } catch {
            return .problem(String(localized: "The payment didn’t go through, and nothing was charged. Please try again."))
        }
        if case .pending = reply { return .needsApproval }
        guard case .success(let signed) = reply else { return .changedMind }
        guard let receipt = try? signed.payloadValue else { return .problem(String(localized: "Apple couldn’t confirm the payment yet. Try Restore in a minute.")) }
        await receipt.finish()
        // Apple's list of what is paid for can be a moment behind. Nobody who has just paid should have to tap Restore.
        for wait in [0, 0.5, 1, 1.5, 2] {
            try? await Task.sleep(for: .seconds(wait))
            await look()
            if isOpen { break }
        }
        return isOpen ? .opened : .problem(String(localized: "Apple is still confirming the payment. Try Restore in a minute."))
    }

    /// For a new phone, or after deleting the app.
    func restore() async -> Bool {
        // Most plans are found right away. Only then does Apple ask people to sign in.
        await look()
        if isOpen { return true }
        try? await AppStore.sync()
        await look()
        return isOpen
    }
}
