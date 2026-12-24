import SwiftUI

@main
struct MoonJellyApp: App {
    @State private var model = GameModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            GameView(model: model, isCovered: model.sheet != nil)
                .overlay { MenuOverlay(model: model) }
                .ignoresSafeArea()
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .sheet(item: $model.sheet) { sheet in
                    switch sheet {
                    case .leaderboard: LeaderboardView(gameCenter: model.gameCenter)
                    case .ranks: RanksView(model: model)
                    case .settings: SettingsView(model: model)
                    }
                }
                .task { model.gameCenter.start() }
                .onChange(of: scenePhase) {
                    // A good moment to send scores that were made offline.
                    if scenePhase == .active { model.gameCenter.sync() }
                }
        }
    }
}
