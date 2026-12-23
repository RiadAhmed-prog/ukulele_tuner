import SwiftUI

@main
struct UkeTunerApp: App {
    @StateObject private var model = TunerModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.light)
                .onAppear { model.setActive(true) }
        }
        .onChange(of: phase) { _, now in
            if now == .active { model.setActive(true) }
            if now == .background { model.setActive(false) }
        }
    }
}
