import MoonJellyRules
import SwiftUI

/// The home, paused and game-over menus. Taps outside the buttons reach the game underneath.
struct MenuOverlay: View {
    let model: GameModel
    /// Follows the player's preferred text size.
    @ScaledMetric private var textSize = 1.0

    var body: some View {
        GeometryReader { screen in
            let layout = PlayAreaLayout(
                screenWidth: screen.size.width, screenHeight: screen.size.height)
            menu(unit: layout.scale)
                .frame(width: Config.playWidth * layout.scale, height: Config.playHeight * layout.scale)
                .position(x: screen.size.width / 2, y: screen.size.height / 2)
        }
    }

    /// `unit` is one play-area unit, so menus match the scenery on every screen.
    @ViewBuilder
    private func menu(unit: Double) -> some View {
        switch model.screen {
        case .playing:
            EmptyView()
        case .paused:
            layOut(unit: unit) {
                panel(["Paused", "Tap to continue"], unit: unit)
            } buttons: {
                EmptyView()
            }
        case .home:
            layOut(unit: unit) {
                Text("Moon Jelly")
                    .font(font(46, unit: unit, weight: .heavy))
                    .foregroundStyle(Color(uiColor: Palette.text))
                    .accessibilityAddTraits(.isHeader)
                panel([bestText, targetText, "Tap to swim"], unit: unit)
            } buttons: {
                leaderboardButton(unit: unit)
            }
        case .gameOver:
            layOut(unit: unit) {
                panel([model.isNewBest ? "New best!" : bestText, targetText, "Tap to play again"], unit: unit)
                    .accessibilityLabel(
                        ["Score \(model.score)", model.isNewBest ? "New best!" : bestText, targetText]
                            .compactMap { $0 }.joined(separator: ". "))
                    .accessibilityHint("Tap outside the buttons to play again")
            } buttons: {
                leaderboardButton(unit: unit)
            }
        }
    }

    private var bestText: String? {
        model.best > 0 ? "Best \(model.best)" : nil
    }

    private var targetText: String? {
        model.target.map { "Next: \($0.text)" }
    }

    // MARK: Pieces

    private func layOut(
        unit: Double, @ViewBuilder text: () -> some View,
        @ViewBuilder buttons: () -> some View
    ) -> some View {
        VStack(spacing: 10 * unit) {
            VStack(spacing: 10 * unit, content: text)
                .allowsHitTesting(false)
            Spacer()
            buttons()
        }
        .padding(.top, 84 * unit)
        .padding(.bottom, 74 * unit)
    }

    /// The last line is the largest, because it says what to do.
    private func panel(_ lines: [String?], unit: Double) -> some View {
        let shown = lines.compactMap { $0 }
        return VStack(spacing: 4 * unit) {
            ForEach(Array(shown.enumerated()), id: \.offset) { index, line in
                Text(line)
                    .font(font(index == shown.count - 1 ? 22 : 18, unit: unit, weight: .bold))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(Color(uiColor: Palette.text))
        .padding(.horizontal, 18 * unit)
        .padding(.vertical, 11 * unit)
        .background(Color(uiColor: Palette.panel), in: .rect(cornerRadius: 16 * unit))
        .padding(.horizontal, 16 * unit)
        .accessibilityElement(children: .combine)
    }

    private func leaderboardButton(unit: Double) -> some View {
        Button {
            model.isShowingLeaderboard = true
        } label: {
            Label("Leaderboard", systemImage: "trophy.fill")
                .font(font(17, unit: unit, weight: .bold))
                .foregroundStyle(Color(uiColor: Palette.sun))
                .padding(.horizontal, 20 * unit)
                .frame(minHeight: max(44, 44 * unit))
                .background(Color(uiColor: Palette.text), in: .capsule)
        }
        .buttonStyle(.plain)
    }

    private func font(_ size: Double, unit: Double, weight: Font.Weight) -> Font {
        .system(size: size * unit * min(textSize, 1.25), weight: weight, design: .rounded)
    }
}
