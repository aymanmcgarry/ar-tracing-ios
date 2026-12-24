import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        ZStack {
            switch model.screen {
            case .welcome: WelcomeScreen().transition(.opacity)
            case .pictures: PicturesScreen().transition(.opacity)
            case .look: LookScreen().transition(.opacity)
            case .stand: StandScreen(action: model.openCamera, back: model.backToLook).transition(.opacity)
            case .cameraOff: CameraOffScreen().transition(.opacity)
            case .trace: TraceScreen().transition(.opacity)
            case .finished: FinishedScreen().transition(.opacity)
            }
        }
        // Only decides whether the clock at the top is black or white. All colors are fixed.
        .preferredColorScheme(model.payReason != nil || [.pictures, .look].contains(model.screen) ? .light : .dark)
        .overlay(alignment: .bottom) {
            if let note = model.note {
                Text(note).font(.strong(16)).multilineTextAlignment(.center).foregroundStyle(Color.ink)
                    .padding(.horizontal, 20).padding(.vertical, 14)
                    .background(.white, in: .rect(cornerRadius: 22)).shadow(color: .black.opacity(0.2), radius: 14, y: 6)
                    .padding(.horizontal, 28).padding(.bottom, 200)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $model.showsSettings) { SettingsScreen() }
        .fullScreenCover(item: $model.payReason) { PayScreen(reason: $0, close: model.payClosed) }
    }
}
