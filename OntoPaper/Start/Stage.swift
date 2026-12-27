import SwiftUI

struct Stage: View {
    @Environment(Desk.self) private var desk

    var body: some View {
        @Bindable var desk = desk
        ZStack {
            switch desk.screen {
            case .welcome: FirstLook().transition(.opacity)
            case .pictures: PictureShelf().transition(.opacity)
            case .look: LookScreen().transition(.opacity)
            case .stand: StandScreen(action: desk.openCamera, back: desk.backToLook).transition(.opacity)
            case .cameraOff: NoCameraScreen().transition(.opacity)
            case .trace: TraceScreen().transition(.opacity)
            case .finished: FinishedScreen().transition(.opacity)
            }
        }
        .belowWindowButtons()
        .allowsHitTesting(!desk.isTurning)
        // Only decides whether the clock at the top is black or white. All colors are fixed.
        .preferredColorScheme(desk.lockedBy != nil || [.pictures, .look].contains(desk.screen) ? .light : .dark)
        .overlay(alignment: .bottom) {
            if let note = desk.note {
                Bubble(words: note).padding(.horizontal, 28).padding(.bottom, 200)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $desk.showsChoices) { ChoicesScreen() }
        .sheet(isPresented: $desk.showsMonths, onDismiss: desk.monthsClosed) { MonthsPage() }
        .fullScreenCover(item: $desk.lockedBy) { UnlockScreen(reason: $0, close: desk.unlockClosed).belowWindowButtons().preferredColorScheme(.light) }
        // Beyond this, single words no longer fit on a small iPhone.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }
}

/// A short message. However long it gets, every word has to show.
struct Bubble: View {
    let words: String

    var body: some View {
        Text(words).font(.strong(16)).multilineTextAlignment(.center).foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20).padding(.vertical, 14)
            .background(.white, in: .rect(cornerRadius: 22)).shadow(color: .black.opacity(0.2), radius: 14, y: 6)
    }
}
