import SwiftUI

@main
struct MoonJellyApp: App {
    @State private var model = GameModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            GeometryReader { window in
                GameView(model: model, isCovered: model.isCovered)
                    .overlay { MenuOverlay(model: model, insets: window.safeAreaInsets) }
                    .ignoresSafeArea()
            }
            // The keyboard belongs to the sheets, so the menus behind them stay where they are.
            .ignoresSafeArea(.keyboard)
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
            .sheet(item: $model.sheet) { sheet in
                switch sheet {
                case .leaderboard: LeaderboardView(model: model)
                case .ranks: RanksView(model: model)
                case .rules: MenuSheet(title: RulesView.title) { RulesView(contest: model.contest) }
                case .settings: SettingsView(model: model)
                case .skins: SkinsView(model: model)
                }
            }
            .task { model.gameCenter.start() }
            .task { await model.shop.watchPurchases() }
            .task { await model.shop.refresh() }
            .task(id: model.screen) {
                guard model.screen == .gameOver else { return }
                await model.ads.showBetweenRuns { model.screen == .gameOver && !model.isCovered }
            }
            .task(id: scenePhase) {
                if scenePhase == .active { await model.contest.keepReady() }
            }
            .task(id: scenePhase) {
                if scenePhase == .active { await AgeCheck.run { model.screen == .home && !model.isCovered } }
            }
            .onChange(of: scenePhase) {
                // A good moment to send scores that were made offline.
                guard scenePhase == .active else { return }
                model.gameCenter.sync()
                model.updateColorBetweenRuns()
                Task { await model.contest.refresh() }
            }
        }
    }
}
