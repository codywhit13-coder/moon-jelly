import Foundation
import MoonJellyRules
import Observation

/// What the menus need to know about the game.
@MainActor
@Observable
final class GameModel {
    enum Screen { case home, playing, paused, gameOver }

    enum Sheet: Identifiable {
        case leaderboard, ranks, rules, settings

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
    private(set) var isSoundOn: Bool
    private(set) var isVibrationOn: Bool
    let gameCenter = GameCenter()
    let contest = Contest()

    /// Set by the game, so the menus can control it.
    @ObservationIgnored var play: () -> Void = {}
    @ObservationIgnored var pauseRun: () -> Void = {}
    @ObservationIgnored var goHome: () -> Void = {}

    private let bestScores = BestScoreStore()
    private let settings = PlayerSettings()

    init() {
        let best = BestScoreStore().best
        let settings = PlayerSettings()
        self.best = best
        color = settings.color(best: best)
        isSoundOn = settings.isSoundOn
        isVibrationOn = settings.isVibrationOn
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
        color = settings.color(best: best)
        gameCenter.record(run)
        contest.finishRun(game)
    }

    func wear(_ newColor: JellyColor) {
        settings.choose(newColor, best: best)
        color = settings.color(best: best)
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
