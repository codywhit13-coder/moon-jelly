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
                    case .leaderboard: LeaderboardView(gameCenter: model.gameCenter, contest: model.contest)
                    case .ranks: RanksView(model: model)
                    case .rules: MenuSheet(title: RulesView.title) { RulesView(contest: model.contest) }
                    case .settings: SettingsView(model: model)
                    }
                }
                .task { model.gameCenter.start() }
                .task(id: scenePhase) {
                    if scenePhase == .active { await model.contest.keepReady() }
                }
                .onChange(of: scenePhase) {
                    // A good moment to send scores that were made offline.
                    guard scenePhase == .active else { return }
                    model.gameCenter.sync()
                    Task { await model.contest.refresh() }
                }
        }
    }
}
