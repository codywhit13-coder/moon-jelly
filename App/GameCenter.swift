import GameKit
import MoonJellyRules
import Observation

/// Signs in to Game Center, sends scores and finds the next player to chase.
/// The game never waits for any of this.
@MainActor
@Observable
final class GameCenter {
    enum Status { case connecting, signedOut, signedIn }

    private(set) var status = Status.connecting
    /// Real players just ahead of this one on the all-time board.
    private(set) var rivals: [Rival] = []
    /// Goes up when scores were sent, so an open leaderboard can load them.
    private(set) var timesSent = 0
    /// Called with the player's own score on the all-time board.
    @ObservationIgnored var foundOwnScore: (Int) -> Void = { _ in }
    /// Apple's sign-in screen. Kept until the player asks for it, so it never interrupts a run.
    private var signInScreen: UIViewController?

    private let outbox = ScoreOutbox()
    private var isSyncing = false
    private var needsSync = false

    var canSignIn: Bool { signInScreen != nil }

    func start() {
        #if DEBUG
            if SampleLeaderboard.isOn {
                status = .signedIn
                rivals = SampleLeaderboard.rivals
                return
            }
        #endif
        GKLocalPlayer.local.authenticateHandler = { [weak self] signInScreen, _ in
            self?.signInChanged(signInScreen: signInScreen)
        }
        Task {
            // Game Center may never answer. A late answer still updates the status.
            try? await Task.sleep(for: .seconds(8))
            if status == .connecting { status = .signedOut }
        }
    }

    func signIn() {
        guard let signInScreen, let presenter = Self.topViewController else { return }
        presenter.present(signInScreen, animated: true)
    }

    /// Saves the run first, so it is kept even if it cannot be sent now.
    func record(_ run: RunResult) {
        outbox.add(run)
        sync()
    }

    /// Sends waiting scores and refreshes the players ahead.
    func sync() {
        #if DEBUG
            if SampleLeaderboard.isOn { return }
        #endif
        needsSync = true
        guard status == .signedIn, !isSyncing else { return }
        isSyncing = true
        Task {
            while needsSync, status == .signedIn {
                needsSync = false
                await syncOnce()
                // Very short runs should not flood Game Center.
                try? await Task.sleep(for: .seconds(10))
            }
            isSyncing = false
        }
    }

    func page(of board: Leaderboard) async throws -> LeaderboardPage {
        #if DEBUG
            if SampleLeaderboard.isOn { return SampleLeaderboard.page }
        #endif
        return try await GameCenterRequests.page(of: board)
    }

    private func signInChanged(signInScreen: UIViewController?) {
        self.signInScreen = signInScreen
        if GKLocalPlayer.local.isAuthenticated {
            status = .signedIn
            sync()
        } else {
            status = .signedOut
            rivals = []
        }
    }

    private func syncOnce() async {
        let waiting = outbox.runs
        if !waiting.isEmpty {
            do {
                try await GameCenterRequests.send(waiting)
                outbox.remove(waiting)
                timesSent += 1
            } catch {
                // The runs stay saved and are sent another time.
            }
        }
        if let latest = try? await GameCenterRequests.playersAhead() {
            rivals = latest.rivals
            if let score = latest.ownScore { foundOwnScore(score) }
        }
    }

    private static var topViewController: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.compactMap { $0.keyWindow }.first?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}
