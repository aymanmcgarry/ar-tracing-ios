import SwiftUI

/// How to rest the phone. Comes up once by itself, and any time from Settings.
struct StandScreen: View {
    let action: () -> Void
    var back: (() -> Void)?
    var button: Words = "Continue"

    var body: some View {
        FullPage { VStack(spacing: 0) {
            Color.clear.frame(minWidth: 0, maxWidth: .infinity, minHeight: 220, idealHeight: 220, maxHeight: .infinity)
                .background {
                    Art.stand.resizable().scaledToFill()
                        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity).clipped()
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2)], startPoint: .top, endPoint: .bottom))
                        .ignoresSafeArea(edges: .horizontal)
                }
                .accessibilityElement().accessibilityAddTraits(.isImage)
                .accessibilityLabel("A phone lying on a stack of books, with its camera hanging over a sheet of paper")
            Panel {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Rest your phone above the paper").font(.title(36)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text("About 8 inches up, with the camera hanging over the edge. Books, a tall glass or a stand all work. Then both hands are free.")
                        .font(.plain()).foregroundStyle(Color.pale).fixedSize(horizontal: false, vertical: true)
                    Button(action: action) { Text(button) }.buttonStyle(.pill).padding(.top, 6)
                }
                .padding(.top, 8).padding(.horizontal, 4)
            }
        } }
        .background(Color(hex: 0x2E8A63).ignoresSafeArea())
        .overlay(alignment: .topLeading) {
            if let back { RoundButton("chevron.backward", "Back", action: back).padding(.leading, 20).padding(.top, 6) }
        }
    }
}

struct NoCameraScreen: View {
    @Environment(Desk.self) private var desk
    @Environment(\.openURL) private var open

    var body: some View {
        FullPage { VStack(alignment: .leading, spacing: 12) {
            Group {
                if let guide = desk.work?.guide { GuideView(guide: guide, color: .white, isFlipped: desk.work?.look.isFlipped ?? false).opacity(0.35) } else { Color.clear }
            }
            .frame(maxWidth: .infinity, minHeight: 160, idealHeight: 160, maxHeight: .infinity).padding(.vertical, 24).accessibilityHidden(true)
            Text("The camera is off").font(.title(38)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text("\(Facts.name) needs it to show your sheet of paper. Your picture is waiting.").font(.plain()).foregroundStyle(Color.pale)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open iPhone Settings") { if let settings = URL(string: UIApplication.openSettingsURLString) { open(settings) } }.buttonStyle(.pill).padding(.top, 12)
            Button("Back to pictures", action: desk.backToPictures).font(.bold()).frame(maxWidth: .infinity, minHeight: 52)
        }
        .padding(.horizontal, 28).padding(.bottom, 12) }
        .foregroundStyle(.white)
        .background(Color.leaf.ignoresSafeArea())
    }
}
