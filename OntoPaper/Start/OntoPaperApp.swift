import SwiftUI

@main
struct OntoPaperApp: App {
    @State private var desk = Desk()

    var body: some Scene {
        WindowGroup { Whole().environment(desk) }
    }
}

/// The app's screens, plus what has to happen when someone leaves or comes back.
private struct Whole: View {
    @Environment(Desk.self) private var desk
    @Environment(\.scenePhase) private var presence

    var body: some View {
        Stage()
            .task { await desk.unlock.keepWatch() }
            .onChange(of: presence) {
                if presence == .active {
                    desk.cameBack()
                    // A payment may have been approved or refunded meanwhile.
                    Task { await desk.unlock.look() }
                }
                if presence == .background { desk.wentAway() }
            }
    }
}
