import SwiftUI

/// Shows the very picture they picked, already half turned into lines.
struct PayScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var open
    let reason: AppModel.PayReason
    let close: () -> Void
    @State private var isBusy = false
    @State private var message: String?
    @State private var showsPrivacy = false

    var body: some View {
        VStack(spacing: 0) {
            hero.frame(minHeight: 120, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 12) {
                Text(headline).font(.title(38)).lineSpacing(-3).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(explanation).font(.plain()).foregroundStyle(Color.pale).fixedSize(horizontal: false, vertical: true)
                Button { Task { await buy() } } label: { if isBusy { ProgressView().tint(.white) } else { Text(buttonText) } }
                    .buttonStyle(.pill).disabled(isBusy).padding(.top, 6).accessibilityIdentifier("buy")
                Text("One payment. Never a subscription.").font(.strong(15)).frame(maxWidth: .infinity)
                HStack {
                    Button("Not now", action: close)
                    Spacer()
                    Button("Restore") { Task { await restore() } }.disabled(isBusy)
                    Spacer()
                    Button("Terms") { open(AppInfo.appleTerms) }
                    Spacer()
                    Button("Privacy") { showsPrivacy = true }
                }
                .font(.strong(14)).foregroundStyle(Color.pale).buttonStyle(.plain).frame(minHeight: 44)
            }
            .padding(.horizontal, 28).padding(.top, 26)
            .foregroundStyle(.white)
            .background(Color.leaf.ignoresSafeArea(edges: .bottom))
        }
        .background(Color.leaf.ignoresSafeArea())
        .overlay(alignment: .topTrailing) { RoundButton("xmark", "Close", action: close).padding(.trailing, 18).padding(.top, 6) }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
        .sheet(isPresented: $showsPrivacy) { PrivacyScreen() }
        .task { if model.purchases.shelf == .failed { await model.purchases.load() } }
    }

    private var headline: String {
        reason == .settings ? "Trace anything you like" : "This one is ready to trace"
    }

    private var explanation: String {
        switch reason {
        case .photo: "You have used your 3 free photos. Pay once and trace as many as you like, plus all 120 pictures."
        case .picture, .settings: "Pay once to open all 120 pictures and trace as many of your own photos as you like."
        }
    }

    private var buttonText: String { model.purchases.product.map { "Unlock for \($0.displayPrice)" } ?? "Unlock everything" }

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
    private var backdrop: Color { reason != .settings && model.work?.isPhoto == true ? .hot : Color(hex: 0x8DB8FF) }

    private var heroPicture: (lines: Image, whole: Image) {
        guard reason != .settings, let work = model.work, let guide = work.guide else { return (Art.amaryllisLines, Art.amaryllis) }
        return (Image(uiImage: guide.image), Image(uiImage: UIImage(cgImage: work.base)))
    }

    private func buy() async {
        isBusy = true
        defer { isBusy = false }
        if model.purchases.product == nil { await model.purchases.load() }
        switch await model.purchases.buy() {
        case .bought: close()
        case .cancelled: break
        case .waiting: message = "This purchase is waiting for approval. Everything opens by itself once it is approved."
        case .failed(let reason): message = reason
        }
    }

    private func restore() async {
        isBusy = true
        defer { isBusy = false }
        if await model.purchases.restore() { close() } else { message = "No earlier purchase was found for this Apple Account." }
    }
}
