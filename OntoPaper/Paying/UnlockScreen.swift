import StoreKit
import SwiftUI

/// Shows the very picture they picked, already half turned into lines.
struct UnlockScreen: View {
    @Environment(Desk.self) private var desk
    @Environment(\.openURL) private var open
    let reason: Desk.LockedBy
    let close: () -> Void
    @State private var isPaying = false
    @State private var answer: String?
    @State private var readsPrivacy = false

    var body: some View {
        FullPage { VStack(spacing: 0) {
            hero.frame(minHeight: 120, idealHeight: 120, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 12) {
                Text(headline).font(.title(34)).lineSpacing(-3).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if let reward { Text(reward).font(.plain()).foregroundStyle(Color.pale).fixedSize(horizontal: false, vertical: true) }
                plan
                Button { Task { await buy() } } label: { if let buttonText, !isPaying { Text(buttonText) } else { ProgressView().tint(.white) } }
                    .buttonStyle(.pill).disabled(isPaying).accessibilityIdentifier("buy")
                (desk.unlock.isOutOfReach ? Text("The App Store can’t be reached. Check your connection.") : Text("Renews every month until you cancel."))
                    .font(.strong(15)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { smallButtons(Spacer(minLength: 0)) }
                    VStack(alignment: .leading, spacing: 0) { smallButtons(EmptyView()) }
                }
                .font(.strong(14)).foregroundStyle(Color.pale).buttonStyle(.plain).frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 28).padding(.top, 26)
            .foregroundStyle(.white)
            .background(Color.leaf)
        } }
        .background {
            // The colors behind the picture go on behind the clock.
            ZStack(alignment: .top) { Color.leaf; heroColors.neverMirrored().frame(height: 130) }.ignoresSafeArea()
        }
        .overlay(alignment: .topTrailing) { RoundButton("xmark", "Close", action: close).padding(.trailing, 18).padding(.top, 6) }
        .alert(answer ?? "", isPresented: Binding(get: { answer != nil }, set: { if !$0 { answer = nil } })) { Button("OK") {} }
        .sheet(isPresented: $readsPrivacy) { PrivacyPage() }
        .task { await desk.unlock.askPrice() }
        .onChange(of: desk.unlock.offer != nil, initial: true) { _, isKnown in if isKnown { desk.choices.sawPrice = true } }
        // Also when a parent approves it, or it was bought on another phone.
        .onChange(of: desk.unlock.isOpen) { if desk.unlock.isOpen { close() } }
    }

    @ViewBuilder private func smallButtons(_ gap: some View) -> some View {
        Button(action: close) { small("Not now") }
        gap
        Button { Task { await restore() } } label: { small("Restore") }.disabled(isPaying)
        gap
        Button { open(Facts.terms) } label: { small("Terms") }
        gap
        Button { readsPrivacy = true } label: { small("Privacy") }
    }

    private func small(_ name: Words) -> some View { Text(name).fixedSize().frame(minWidth: 44, minHeight: 44).contentShape(.rect) }

    private var headline: Words {
        switch reason {
        case .photo, .picture: "Trace this one with Full Shelf"
        case .settings: "Trace anything you like"
        case .finished: "What will you trace next?"
        }
    }

    /// What someone gets out of it, not a list of features.
    private var reward: Words? {
        switch reason {
        case .photo: "Your 3 free photos are used."
        case .finished: "Any photo you love can become a drawing by your own hand."
        case .picture, .settings: nil
        }
    }

    private var gifts: [String] {
        [String(localized: "All \(Catalog.all.count) pictures"), String(localized: "10 new pictures every month"),
         String(localized: "As many of your own photos as you like")]
    }

    /// The plan on a label, like the ones in a plant collection: its name, what is in it, and the price.
    private var plan: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Facts.plan).font(.bold(18)).accessibilityAddTraits(.isHeader)
            ForEach(gifts, id: \.self) { gift in
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.hot).accessibilityHidden(true)
                    Text(gift).font(.strong(16)).fixedSize(horizontal: false, vertical: true)
                }
            }
            if let offer = desk.unlock.offer {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 7) { price(offer) }
                    VStack(alignment: .leading, spacing: 0) { price(offer) }
                }
                .accessibilityElement(children: .combine).accessibilityIdentifier("price")
            }
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 18).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cream, in: .rect(cornerRadius: 18))
    }

    @ViewBuilder private func price(_ offer: Product) -> some View {
        Text(offer.displayPrice).font(.price(44)).fixedSize()
        Text("a month").font(.bold(18)).fixedSize()
    }

    /// Nil while the price is on its way. Nobody is asked to pay before they have seen it.
    private var buttonText: Words? {
        if let offer = desk.unlock.offer { return "Subscribe for \(offer.displayPrice) a month" }
        return desk.unlock.isOutOfReach ? "Try again" : nil
    }

    private var hero: some View {
        GeometryReader { space in
            let picture = heroPicture
            ZStack {
                HalfAndHalf(lines: picture.lines, picture: picture.whole, color: .ink)
                    .padding(.top, 8).padding(.horizontal, 10)
                    .frame(width: space.size.width, height: space.size.height, alignment: .bottom)
            }
            .clipped()
        }
        .background(heroColors)
        .neverMirrored()
        .accessibilityHidden(true)
    }

    private var heroColors: some View { HStack(spacing: 0) { Color.cream.ignoresSafeArea(edges: .horizontal); backdrop.ignoresSafeArea(edges: .horizontal) } }

    /// Red goes well with photos. Many of the built-in pictures are red themselves, and all of them stand out on blue.
    private var backdrop: Color { theirs?.isPhoto == true ? .hot : Color(hex: 0x8DB8FF) }

    private var theirs: Work? { Self.theirs(desk.work, for: reason) }

    /// The picture they are waiting for. From Settings nobody waits for one, also when they looked at one before.
    static func theirs(_ work: Work?, for reason: Desk.LockedBy) -> Work? { reason == .settings ? nil : work }

    private var heroPicture: (lines: Image, whole: Image) {
        guard let work = theirs, let guide = work.guide else { return (Art.amaryllisLines, Art.amaryllis) }
        return (Image(uiImage: guide.image), Image(uiImage: UIImage(cgImage: work.base)))
    }

    private func buy() async {
        isPaying = true
        defer { isPaying = false }
        guard desk.unlock.offer != nil else { return await desk.unlock.askPrice() }
        switch await desk.unlock.pay() {
        case .opened, .changedMind: break
        case .needsApproval: answer = String(localized: "This plan is waiting for approval. Everything opens by itself once it is approved.")
        case .problem(let reason): answer = reason
        }
    }

    private func restore() async {
        isPaying = true
        defer { isPaying = false }
        if await !desk.unlock.restore() { answer = String(localized: "No running plan was found for this Apple Account.") }
    }
}
