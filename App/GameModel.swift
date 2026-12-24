import Foundation
import MoonJellyRules
import Observation

/// What the menus need to know about the game.
@MainActor
@Observable
final class GameModel {
    enum Screen { case home, playing, paused, gameOver }

    var screen = Screen.home
    var isShowingLeaderboard = false
    private(set) var score = 0
    private(set) var best = BestScoreStore().best
    private(set) var isNewBest = false
    let gameCenter = GameCenter()

    private let bestScores = BestScoreStore()

    /// What to beat next, for the menus.
    var target: NextTarget? {
        NextTarget.choose(score: best, rivals: gameCenter.rivals)
    }

    func finish(_ run: RunResult) {
        score = run.score
        isNewBest = bestScores.record(run.score)
        best = bestScores.best
        gameCenter.record(run)
    }
}
