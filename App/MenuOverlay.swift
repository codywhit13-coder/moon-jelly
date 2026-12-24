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
            VStack {
                HStack {
                    pauseButton(unit: unit)
                    Spacer()
                }
                Spacer()
            }
            .padding(6 * unit)
        case .paused:
            layOut(unit: unit) {
                panel(["Paused", "Tap to continue"], unit: unit)
            } buttons: {
                homeAndSettings(unit: unit)
            }
        case .home:
            layOut(unit: unit) {
                Text("Moon Jelly")
                    .font(font(46, unit: unit, weight: .heavy))
                    .foregroundStyle(Color(uiColor: Palette.text))
                    .accessibilityAddTraits(.isHeader)
                panel([homeText, targetText, "Tap to swim"], unit: unit)
            } buttons: {
                VStack(spacing: 10 * unit) {
                    button("Leaderboard", icon: "trophy.fill", opens: .leaderboard, unit: unit)
                    HStack(spacing: 10 * unit) {
                        button("Ranks", icon: "star.fill", opens: .ranks, unit: unit)
                        button("Settings", icon: "gearshape.fill", opens: .settings, unit: unit)
                    }
                }
            }
        case .gameOver:
            layOut(unit: unit) {
                panel([resultText, rankText, targetText, "Tap to play again"], unit: unit)
                    .accessibilityLabel(
                        ["Score \(model.score)", resultText, rankText, targetText]
                            .compactMap { $0 }.joined(separator: ". "))
                    .accessibilityHint("Tap outside the buttons to play again")
            } buttons: {
                VStack(spacing: 10 * unit) {
                    HStack(spacing: 10 * unit) {
                        button("Leaderboard", icon: "trophy.fill", opens: .leaderboard, unit: unit)
                        button("Ranks", icon: "star.fill", opens: .ranks, unit: unit)
                    }
                    homeAndSettings(unit: unit)
                }
            }
        }
    }

    private var bestText: String? {
        model.best > 0 ? "Best \(model.best)" : nil
    }

    private var homeText: String? {
        bestText.map { "\(Rank.earned(by: model.best).name) · \($0)" }
    }

    private var resultText: String? {
        model.isNewBest ? "New best!" : bestText
    }

    private var rankText: String? {
        model.newRank.map { "New rank: \($0.name)" }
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

    private func homeAndSettings(unit: Double) -> some View {
        HStack(spacing: 10 * unit) {
            button("Home", icon: "house.fill", unit: unit) { model.goHome() }
            button("Settings", icon: "gearshape.fill", opens: .settings, unit: unit)
        }
    }

    /// Small and see-through, so it never hides a rock.
    private func pauseButton(unit: Double) -> some View {
        Button {
            model.pauseRun()
        } label: {
            Image(systemName: "pause.fill")
                .font(font(16, unit: unit, weight: .bold))
                .foregroundStyle(Color(uiColor: Palette.sun))
                .frame(width: 32 * unit, height: 32 * unit)
                .background(Color(uiColor: Palette.text).opacity(0.55), in: .circle)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Pause")
    }

    private func button(
        _ title: String, icon: String, opens sheet: GameModel.Sheet, unit: Double
    ) -> some View {
        button(title, icon: icon, unit: unit) { model.sheet = sheet }
    }

    private func button(
        _ title: String, icon: String, unit: Double, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(font(17, unit: unit, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Color(uiColor: Palette.sun))
                .padding(.horizontal, 16 * unit)
                .frame(minHeight: max(44, 44 * unit))
                .background(Color(uiColor: Palette.text), in: .capsule)
                // Keeps the edge visible in front of a rock.
                .overlay {
                    Capsule().strokeBorder(Color(uiColor: Palette.sun).opacity(0.7), lineWidth: 1.5 * unit)
                }
        }
        .buttonStyle(.plain)
    }

    private func font(_ size: Double, unit: Double, weight: Font.Weight) -> Font {
        .system(size: size * unit * min(textSize, 1.25), weight: weight, design: .rounded)
    }
}
