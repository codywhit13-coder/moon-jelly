import Foundation
import MoonJellyRules
import Observation

/// What the menus need to know about the game.
@MainActor
@Observable
final class GameModel {
    enum Screen { case home, playing, paused, gameOver }

    enum Sheet: Identifiable {
        case leaderboard, ranks, rules, settings, skins

        var id: Self { self }
    }

    var screen = Screen.home
    var sheet: Sheet?
    private(set) var score = 0
    private(set) var best: Int
    private(set) var isNewBest = false
    /// The rank earned by the last run, if it was a new one.
    private(set) var newRank: Rank?
    private(set) var color: JellyColor
    private(set) var reef: ReefStyle
    private(set) var isSoundOn: Bool
    private(set) var isVibrationOn: Bool
    let gameCenter = GameCenter()
    let contest = Contest()
    let ads = AdManager()
    let shop: Shop

    /// Set by the game, so the menus can control it.
    @ObservationIgnored var play: () -> Void = {}
    @ObservationIgnored var pauseRun: () -> Void = {}
    @ObservationIgnored var goHome: () -> Void = {}

    private let bestScores = BestScoreStore()
    private let settings: PlayerSettings
    /// True in test versions where everyone can wear the shop skins. Set in `Support/Skins.xcconfig`.
    let lendsShopSkins: Bool

    init() {
        let best = BestScoreStore().best
        let paidSkins = (Bundle.main.object(forInfoDictionaryKey: "PaidSkins") as? String).flatMap(PaidSkins.init)
        let settings = PlayerSettings(paidSkins: paidSkins ?? .off)
        self.settings = settings
        lendsShopSkins = paidSkins == .test
        shop = Shop(isOpen: paidSkins == .shop, settings: settings)
        self.best = best
        color = settings.color(best: best)
        reef = settings.reef
        isSoundOn = settings.isSoundOn
        isVibrationOn = settings.isVibrationOn
        gameCenter.foundOwnScore = { [weak self] in self?.restoreBest($0) }
        shop.tookBack = { [weak self] in self?.updateColorBetweenRuns() }
    }

    /// True while another screen is in front of the game.
    var isCovered: Bool { sheet != nil || ads.isShowingAd }

    /// Opens a screen, unless an ad opened under the player's finger.
    func open(_ newSheet: Sheet) {
        guard !ads.isShowingAd else { return }
        sheet = newSheet
    }

    /// What to beat next, for the menus.
    var target: NextTarget? {
        NextTarget.choose(score: best, rivals: gameCenter.rivals)
    }

    func finish(_ game: GameState) {
        let run = game.result(date: .now)
        let oldRank = Rank.earned(by: best)
        score = run.score
        isNewBest = run.score > best
        if isNewBest {
            _ = bestScores.record(run.score)
            best = run.score
        }
        let rank = Rank.earned(by: best)
        newRank = rank == oldRank ? nil : rank
        updateColor()
        gameCenter.record(run)
        contest.finishRun(game)
        ads.finishRun()
    }

    /// Saves the score of a paused run, because the system may end the app before the run goes on.
    /// `best` stays as it was, so the end of the run still knows whether it is a new best.
    func keep(_ game: GameState) {
        let run = game.result(date: .now)
        _ = bestScores.record(run.score)
        gameCenter.record(run)
    }

    /// Brings back the best score after the game was installed again. Never in the middle of a run.
    private func restoreBest(_ score: Int) {
        guard screen == .home || screen == .gameOver, score > best else { return }
        _ = bestScores.record(score)
        best = score
        updateColor()
    }

    // MARK: Looks

    /// Takes off a color when its 24 hours are over. Never in the middle of a run.
    func updateColor() {
        color = settings.color(best: best)
    }

    func updateColorBetweenRuns() {
        if screen == .home || screen == .gameOver { updateColor() }
    }

    func wear(_ newColor: JellyColor) {
        settings.choose(newColor, best: best)
        updateColor()
    }

    func choose(_ newReef: ReefStyle) {
        // Without ads there is no way to earn a style, so every one is free.
        if !ads.isOn { settings.unlock(newReef) }
        settings.choose(newReef)
        reef = settings.reef
    }

    func isUnlocked(_ color: JellyColor) -> Bool {
        // The shop tells the screen when this changes, and the settings cannot.
        if shop.isOpen, color.isForSale { return shop.owned.contains(color) }
        return settings.isUnlocked(color, best: best)
    }

    func isUnlocked(_ reef: ReefStyle) -> Bool { !ads.isOn || settings.isUnlocked(reef) }

    /// When the player's color has to be given back. Nil if it was earned with a score.
    var trialEnd: Date? {
        Rank.allCases.contains { $0.color == color && $0.isEarned(by: best) } ? nil : settings.trialEnd(of: color)
    }

    /// Shows an ad, and lends the color for a day if it was watched to the end.
    func tryOn(_ newColor: JellyColor) async -> Bool {
        guard await ads.watchForReward() else { return false }
        settings.startTrial(of: newColor)
        wear(newColor)
        return true
    }

    /// Shows an ad, and unlocks the style if it was watched to the end.
    func unlock(_ newReef: ReefStyle) async -> Bool {
        guard await ads.watchForReward() else { return false }
        settings.unlock(newReef)
        choose(newReef)
        return true
    }

    /// Buys a skin and puts it on. If a run was started while Apple was busy, the jelly changes after it.
    func buy(_ newColor: JellyColor) async {
        guard await shop.buy(newColor) else { return }
        settings.choose(newColor, best: best)
        updateColorBetweenRuns()
    }

    func setSound(_ isOn: Bool) {
        settings.isSoundOn = isOn
        isSoundOn = isOn
    }

    func setVibration(_ isOn: Bool) {
        settings.isVibrationOn = isOn
        isVibrationOn = isOn
    }
}
