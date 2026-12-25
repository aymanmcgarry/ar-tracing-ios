import AVKit
import StoreKit
import SwiftUI

struct FinishedScreen: View {
    @Environment(Desk.self) private var desk
    @Environment(\.requestReview) private var askForStars
    @State private var isSaving = false
    @State private var isSaved = false
    @State private var sawPriceHere = false
    @State private var film: AVPlayer?

    var body: some View {
        @Bindable var choices = desk.choices
        FullPage { VStack(spacing: 14) {
            HStack {
                RoundButton("chevron.backward", "Keep drawing", fill: .black.opacity(0.14), tint: .white, action: desk.keepDrawing)
                Spacer()
                Button("Done", action: leave).font(.bold()).frame(minWidth: 60, minHeight: 44).contentShape(.rect)
            }
            Text("You drew that").font(.title(46)).minimumScaleFactor(0.7).lineLimit(1).accessibilityAddTraits(.isHeader)
            if let drawing = desk.drawing {
                Image(uiImage: drawing.page).resizable().scaledToFit().clipShape(.rect(cornerRadius: 6))
                    .rotationEffect(.degrees(-2.5)).shadow(color: Color(hex: 0x6B0F0A).opacity(0.5), radius: 16, y: 14)
                    .padding(.horizontal, 22).padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 240, idealHeight: 240, maxHeight: .infinity)
                    .accessibilityLabel("Photo of your drawing")
                if let url = drawing.film {
                    Button { film = AVPlayer(url: url) } label: { filmRow(drawing) }.buttonStyle(.plain)
                } else {
                    Toggle(isOn: $choices.makesTimeLapse) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Time-lapse next time").font(.bold())
                            Text("A short video of your drawing").font(.plain(14))
                        }
                    }
                    .tint(.ink).padding(.horizontal, 18).padding(.vertical, 14).background(.black.opacity(0.13), in: .rect(cornerRadius: 24))
                }
                HStack(spacing: 10) {
                    Button { Task { await save() } } label: {
                        if isSaving { ProgressView().tint(Color.ink) } else if isSaved { Label("Saved", systemImage: "checkmark") } else { Text("Save") }
                    }
                    .buttonStyle(.pill(.white, .ink)).disabled(isSaving || isSaved)
                    ShareLink(items: [ShareItem(image: drawing.page)], preview: { SharePreview(Text("My drawing"), image: Image(uiImage: $0.image)) }) { Text("Share") }
                        .buttonStyle(.pill(.ink, .white))
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 24).padding(.top, 6).padding(.bottom, 14) }
        .foregroundStyle(.white)
        .background(Color.hot.ignoresSafeArea())
        .sheet(isPresented: Binding(get: { film != nil }, set: { if !$0 { film = nil } })) {
            VideoPlayer(player: film).ignoresSafeArea().onAppear { film?.play() }
        }
    }

    private func filmRow(_ drawing: Desk.Drawing) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "play.fill").font(.system(size: 24)).foregroundStyle(Color.hot).frame(width: 58, height: 58).background(.white, in: .rect(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 2) {
                let seconds = max(1, Int(drawing.filmSeconds.rounded()))
                (seconds == 1 ? Text("Time-lapse, 1 second") : Text("Time-lapse, \(seconds) seconds")).font(.bold())
                (drawing.minutes == 1 ? Text("1 minute of drawing") : Text("\(drawing.minutes) minutes of drawing")).font(.plain(14))
            }
            Spacer()
        }
        .padding(12).background(.black.opacity(0.13), in: .rect(cornerRadius: 24))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// Someone who just kept a drawing is a good person to ask. Apple shows its own question, three times a year at most.
    /// Never after the page with the price: one question is enough.
    private func leave() {
        guard desk.done() else { sawPriceHere = true; return }
        #if !targetEnvironment(simulator)
        if isSaved, !sawPriceHere { askForStars() }
        #endif
    }

    private func save() async {
        guard !isSaving, !isSaved else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await desk.saveDrawing()
            withAnimation { isSaved = true }
        } catch DrawingSaver.Problem.notAllowed {
            desk.say("Saving is turned off for \(Facts.name). You can allow it in iPhone Settings, under Photos, or use Share.")
        } catch {
            desk.say("It couldn’t be saved. Check that your iPhone has room, then try again.")
        }
    }
}

struct ShareItem: Transferable, Identifiable {
    let id = UUID()
    let image: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .jpeg) { $0.image.jpegData(compressionQuality: 0.95) ?? Data() }
    }
}
