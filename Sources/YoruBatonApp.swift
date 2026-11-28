import SwiftUI

@main
struct YoruBatonApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(model.proStore)
                .environmentObject(model.piyoLog)
                .tint(Theme.coral)
                .onAppear {
                    model.start()
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.handleSceneActive()
            }
        }
    }
}
