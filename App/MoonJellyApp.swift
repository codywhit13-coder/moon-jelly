import SwiftUI

@main
struct MoonJellyApp: App {
    @State private var model = GameModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            GameView(model: model, isCovered: model.isShowingLeaderboard)
                .overlay { MenuOverlay(model: model) }
                .ignoresSafeArea()
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .sheet(isPresented: $model.isShowingLeaderboard) {
                    LeaderboardView(gameCenter: model.gameCenter)
                }
                .task { model.gameCenter.start() }
                .onChange(of: scenePhase) {
                    // A good moment to send scores that were made offline.
                    if scenePhase == .active { model.gameCenter.sync() }
                }
        }
    }
}
