import StoreKit
import SwiftUI

struct ChoicesScreen: View {
    @Environment(Desk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var open
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var page: Page?
    @State private var message: String?
    @State private var showsPay = false
    @State private var managesPlan = false

    enum Page: String, Identifiable { case stand, help, privacy; var id: Self { self } }

    var body: some View {
        @Bindable var choices = desk.choices
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Settings").font(.title(38)).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                    Spacer()
                    RoundButton("xmark", "Close", fill: .mist, tint: .leaf) { dismiss() }
                }
                VStack(alignment: .leading, spacing: 14) {
                    Text("Guide color").font(.bold())
                    HStack(spacing: 14) {
                        ForEach(GuideColor.allCases) { item in
                            Button { choices.guideColor = item } label: {
                                Circle().fill(item.color).frame(width: 44, height: 44)
                                    .overlay { if item == choices.guideColor { Circle().stroke(Color.ink, lineWidth: 3).padding(-6) } }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(item.name))
                            .accessibilityAddTraits(item == choices.guideColor ? .isSelected : [])
                        }
                    }
                }
                .padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Color.mist, in: .rect(cornerRadius: 24))

                VStack(spacing: 0) {
                    Toggle(isOn: $choices.makesTimeLapse) { Text("Make a time-lapse").font(.strong()).padding(.vertical, 8) }.tint(.hot).frame(minHeight: 62)
                    row("How to rest your phone") { page = .stand }
                    if desk.unlock.isOpen {
                        line
                        sideBySide { Text(Facts.plan) } with: { Text(standing).foregroundStyle(Color.quiet) }.font(.strong())
                            .accessibilityElement(children: .combine)
                    } else {
                        row("Full Shelf", detail: desk.unlock.standing == .paymentTrouble ? standing : desk.unlock.offer.map { String(localized: "\($0.displayPrice) a month") }) { showsPay = true }
                    }
                    if desk.unlock.standing != .none { row("Manage subscription") { managesPlan = true } }
                    row("Restore subscription") { Task { message = await desk.unlock.restore() ? String(localized: "Everything is open again.") : String(localized: "No running plan was found for this Apple Account.") } }
                    row("Help") { page = .help }
                    // Without a mail app on the phone, they at least get the address.
                    row("Send feedback") { open(Facts.mail) { if !$0 { message = Facts.address } } }
                    row("Privacy: nothing leaves your phone") { page = .privacy }
                }
                .padding(.horizontal, 20).background(Color.mist, in: .rect(cornerRadius: 24))
                Text(verbatim: "\(Facts.name) \(Facts.version)").font(.plain(14)).foregroundStyle(Color.quiet).frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Color.ink)
        .background(Color.white.ignoresSafeArea())
        .sheet(item: $page) { page in
            switch page {
            case .stand: StandScreen(action: { self.page = nil }, button: "Got it")
            case .help: HelpPage()
            case .privacy: PrivacyPage()
            }
        }
        .manageSubscriptionsSheet(isPresented: $managesPlan)
        .fullScreenCover(isPresented: $showsPay) { UnlockScreen(reason: .settings) { showsPay = false }.belowWindowButtons() }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
    }

    private var standing: String {
        switch desk.unlock.standing {
        case .none: String(localized: "Open")
        case .renews(let day): String(localized: "Renews \(short(day))")
        case .ends(let day): String(localized: "Open until \(short(day))")
        case .paymentTrouble: String(localized: "Payment problem")
        }
    }

    private func short(_ day: Date) -> String { day.formatted(.dateTime.month(.abbreviated).day().locale(Facts.locale)) }

    private var line: some View { Rectangle().fill(Color.ink.opacity(0.1)).frame(height: 1) }

    /// With the largest letters, the second text goes below the first. Next to each other, words would break in the middle.
    private func sideBySide(@ViewBuilder _ first: () -> some View, @ViewBuilder with second: () -> some View) -> some View {
        let isLarge = textSize.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout())
        return layout {
            first()
            if !isLarge { Spacer() }
            second()
        }
        .multilineTextAlignment(.leading).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
    }

    private func row(_ name: Words, detail: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            line
            Button(action: action) {
                Group {
                    if let detail { sideBySide { Text(name) } with: { Text(detail).foregroundStyle(Color.quiet) } } else {
                        HStack {
                            Text(name).multilineTextAlignment(.leading).padding(.vertical, 8)
                            Spacer()
                            Image(systemName: "chevron.forward").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.quiet)
                        }
                        .frame(minHeight: 62)
                    }
                }
                .font(.strong()).contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}

struct HelpPage: View {
    private let answers: [(question: Words, answer: Words)] = [
        ("My guide won’t stay on the paper", "The guide stays still on your screen, so the phone has to stay still too. Rest it on something steady. If it gets bumped, tap Line up, or drag the picture back."),
        ("I can’t see the whole page", "Raise the phone a little. On some iPhones you can also tap 1× before you lock the picture, to get a wider view."),
        ("The paper looks blurry", "The phone is too close. Raise it an inch or two, and turn on the light if the room is dark."),
        ("The lines are too busy, or too few", "Move the Detail slider before you put the picture on your paper. Photos with one clear subject and good light work best."),
        ("Can I stop and finish later?", "Yes. Go back to Pictures at any time. Your drawing waits at the top. Tap it, and lay the picture over your page again."),
        ("How do free photos count?", "A photo counts when you first lock it over your paper. Using the same photo again is free."),
        ("What is in \(Facts.plan)?", "Every picture, 10 new ones every month in an app update, and as many of your own photos as you like. Tracing itself is free, with every tool."),
        ("How do I cancel?", "Open Settings here and tap Manage subscription, or open Settings on your iPhone, tap your name, then Subscriptions. It stays open until the month you paid for is over."),
        ("What happens when my plan ends?", "Nothing is deleted. You can still finish every drawing you have started, and the 24 free pictures stay free."),
        ("My payment didn’t work", "Tap Manage subscription in Settings and check your payment method. Everything opens again as soon as Apple is paid."),
    ]

    var body: some View {
        TextPage(title: "Help") {
            ForEach(answers, id: \.question.key) { question, answer in
                VStack(alignment: .leading, spacing: 6) {
                    Text(question).font(.bold(18)).accessibilityAddTraits(.isHeader)
                    Text(answer).font(.plain())
                }
            }
            Link("Write to us", destination: Facts.mail).font(.bold()).tint(.leaf).frame(minHeight: 44)
            Link("Help on the web", destination: Facts.helpPage).font(.bold()).tint(.leaf).frame(minHeight: 44)
        }
    }
}

struct PrivacyPage: View {
    var body: some View {
        TextPage(title: "Privacy") {
            Text("Nothing leaves your phone").font(.bold(18))
            Text("\(Facts.name) has no account, no ads and no tracking. It does not send your photos, your drawings or anything about you to anyone.")
            Text("The camera shows your paper, notices when your hand leaves it or the phone has moved, and takes the picture of your finished drawing. Nothing is filmed unless you turn on time-lapse. All of it stays on your phone.")
            Text("When you pick a photo, the app sees only that one photo. When you save a drawing, the app can add it to Photos but cannot look at what is there.")
            Text("Unfinished drawings, with a copy of your photo if you used one, are kept on your phone, and in its backup if you make one, until you finish or remove them. Deleting the app deletes them.")
            Text("Apple handles payments. The app only learns whether your plan is running.")
            Link("Read this on the web", destination: Facts.privacyPage).font(.bold()).tint(.leaf).frame(minHeight: 44)
        }
    }
}

private struct TextPage<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: Words
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(title).font(.title(38)).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                    Spacer()
                    RoundButton("xmark", "Close", fill: .mist, tint: .leaf) { dismiss() }
                }
                content
            }
            .font(.plain())
            .padding(.horizontal, 24).padding(.top, 22).padding(.bottom, 30)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Color.ink)
        .background(Color.white.ignoresSafeArea())
    }
}
