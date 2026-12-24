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
            hero.frame(minHeight: 120, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 12) {
                Text(headline).font(.title(38)).lineSpacing(-3).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(explanation).font(.plain()).foregroundStyle(Color.pale).fixedSize(horizontal: false, vertical: true)
                Button { Task { await buy() } } label: { if let buttonText, !isPaying { Text(buttonText) } else { ProgressView().tint(.white) } }
                    .buttonStyle(.pill).disabled(isPaying).padding(.top, 6).accessibilityIdentifier("buy")
                VStack(spacing: 3) {
                    Text(desk.unlock.isOutOfReach ? "The App Store can’t be reached. Check your connection." : "One payment. Never a subscription.").font(.strong(15))
                    Text("You buy a license to use the pictures. See Terms.").font(.plain(13)).foregroundStyle(Color.pale)
                }
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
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
        .background(Color.leaf.ignoresSafeArea())
        .overlay(alignment: .topTrailing) { RoundButton("xmark", "Close", action: close).padding(.trailing, 18).padding(.top, 6) }
        .alert(answer ?? "", isPresented: Binding(get: { answer != nil }, set: { if !$0 { answer = nil } })) { Button("OK") {} }
        .sheet(isPresented: $readsPrivacy) { PrivacyPage() }
        .task { await desk.unlock.askPrice() }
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

    private func small(_ name: String) -> some View { Text(name).fixedSize().frame(minWidth: 44, minHeight: 44).contentShape(.rect) }

    private var headline: String {
        reason == .settings ? "Trace anything you like" : "This one is ready to trace"
    }

    private var explanation: String {
        switch reason {
        case .photo: "You have used your 3 free photos. Pay once and trace as many as you like, plus all 120 pictures."
        case .picture, .settings: "Pay once to open all 120 pictures and trace as many of your own photos as you like."
        }
    }

    /// Nil while the price is on its way. Nobody is asked to pay before they have seen it.
    private var buttonText: String? {
        if let offer = desk.unlock.offer { return "Unlock for \(offer.displayPrice)" }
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
        .background { HStack(spacing: 0) { Color.cream; backdrop }.ignoresSafeArea(edges: .top) }
        .accessibilityHidden(true)
    }

    /// Red goes well with photos. Many of the built-in pictures are red themselves, and all of them stand out on blue.
    private var backdrop: Color { reason != .settings && desk.work?.isPhoto == true ? .hot : Color(hex: 0x8DB8FF) }

    private var heroPicture: (lines: Image, whole: Image) {
        guard reason != .settings, let work = desk.work, let guide = work.guide else { return (Art.amaryllisLines, Art.amaryllis) }
        return (Image(uiImage: guide.image), Image(uiImage: UIImage(cgImage: work.base)))
    }

    private func buy() async {
        isPaying = true
        defer { isPaying = false }
        guard desk.unlock.offer != nil else { return await desk.unlock.askPrice() }
        switch await desk.unlock.pay() {
        case .opened, .changedMind: break
        case .needsApproval: answer = "This purchase is waiting for approval. Everything opens by itself once it is approved."
        case .problem(let reason): answer = reason
        }
    }

    private func restore() async {
        isPaying = true
        defer { isPaying = false }
        if await !desk.unlock.restore() { answer = "No earlier purchase was found for this Apple Account." }
    }
}
