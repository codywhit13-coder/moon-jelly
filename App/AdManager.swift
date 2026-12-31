import MoonJellyRules
import Observation
import SwiftUI

enum AdKind {
    /// Fills the screen on the game-over screen, and can be closed at once.
    case betweenRuns
    /// Chosen by the player. Watching it to the end earns a look, and never anything that helps in the game.
    case reward
}

/// Everything the game needs from an ad company.
@MainActor
protocol AdNetwork {
    /// False while an ad is still loading and without internet.
    func isReady(_ kind: AdKind) -> Bool
    /// Returns when the ad has closed. True if it was watched to the end, and nil if it never opened.
    func show(_ kind: AdKind, over presenter: UIViewController) async -> Bool?
    /// Fits in `AdBanner.size`. Nil while there is no ad to show.
    func banner() -> AnyView?
}

/// Decides when ads appear. The game never waits for one.
@MainActor
@Observable
final class AdManager {
    /// While this is true, taps and the space bar do not reach the game.
    private(set) var isShowingAd = false
    /// Nil when ads are turned off in `Support/Ads.xcconfig`.
    private let network: (any AdNetwork)?
    private let schedule = AdSchedule()

    init() {
        var kind = Bundle.main.object(forInfoDictionaryKey: "Ads") as? String
        #if DEBUG
            // `-sampleAds test` shows the stand-ins while ads are off.
            kind = UserDefaults.standard.string(forKey: "sampleAds") ?? kind
        #endif
        network = kind == "test" ? TestAds() : nil
    }

    var isOn: Bool { network != nil }
    var canEarnReward: Bool { network?.isReady(.reward) == true }

    func banner() -> AnyView? { network?.banner() }

    func finishRun() { schedule.finishRun() }

    /// Call this when the game-over screen appears. The result can be read first, and "Play again" works until
    /// the ad covers it. An ad that is not ready is skipped.
    func showBetweenRuns(if canInterrupt: () -> Bool) async {
        guard isOn, schedule.canShowAd(at: .now) else { return }
        try? await Task.sleep(for: .seconds(1.5))
        guard !Task.isCancelled, canInterrupt() else { return }
        if await show(.betweenRuns) != nil { schedule.showedAd(at: .now) }
    }

    /// True if the player watched the whole ad.
    func watchForReward() async -> Bool {
        await show(.reward) == true
    }

    /// Nil if no ad could be shown.
    private func show(_ kind: AdKind) async -> Bool? {
        guard let network, !isShowingAd, network.isReady(kind), let presenter = Self.topController() else { return nil }
        isShowingAd = true
        defer { isShowingAd = false }
        return await network.show(kind, over: presenter)
    }

    /// The screen in front, or nil while it is opening or closing.
    private static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.first { $0.activationState == .foregroundActive }?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        guard let front = top, !front.isBeingPresented, !front.isBeingDismissed else { return nil }
        return front
    }
}

/// The space for a banner ad. It keeps its size without an ad, so nothing around it ever moves.
struct AdBanner: View {
    static let size = CGSize(width: 320, height: 50)
    let ads: AdManager

    var body: some View {
        if ads.isOn {
            ZStack { ads.banner() }
                .frame(width: Self.size.width, height: Self.size.height)
                // Without this, a tap on the banner goes through it to the game and starts a run.
                .contentShape(.rect)
                .onTapGesture {}
        }
    }
}
