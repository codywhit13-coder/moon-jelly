import MoonJellyRules
import SwiftUI

/// The home, paused and game-over menus. Taps outside the buttons reach the game underneath.
/// `preview/style.css` has the same sizes.
struct MenuOverlay: View {
    let model: GameModel
    /// Parts of the screen that the system uses, such as for the camera and the Home indicator.
    let insets: EdgeInsets
    /// Follows the player's preferred text size.
    @ScaledMetric private var textSize = 1.0
    @Environment(\.accessibilityReduceMotion) private var isCalm

    var body: some View {
        GeometryReader { screen in
            let layout = PlayAreaLayout(
                screenWidth: screen.size.width, screenHeight: screen.size.height)
            let isHome = model.screen == .home
            menu(unit: layout.scale, margin: layout.originY)
                .foregroundStyle(Color(uiColor: Palette.bark))
                // The home menu uses the whole height, to leave the middle to the jelly.
                .frame(
                    width: Config.playWidth * layout.scale,
                    height: isHome ? screen.size.height : Config.playHeight * layout.scale)
                .position(x: screen.size.width / 2, y: screen.size.height / 2)
        }
        .overlay(alignment: .bottom) {
            if model.screen == .home { AdBanner(ads: model.ads).padding(.bottom, bannerBottom) }
        }
    }

    // MARK: The banner ad on the sea floor

    private var bannerBottom: Double { max(6, insets.bottom) }

    /// The room under the home menu, in points. The buttons end just above the banner.
    private var homeBottom: Double {
        model.ads.isOn ? bannerBottom + AdBanner.size.height + 14 : max(20, insets.bottom + 6)
    }

    /// `unit` is one play-area unit, so menus match the scenery on every screen. `margin` is the scenery above and
    /// below the play area, in points.
    @ViewBuilder
    private func menu(unit: Double, margin: Double) -> some View {
        switch model.screen {
        case .playing: playing(unit: unit)
        case .paused: paused(unit: unit)
        case .home: home(unit: unit, margin: margin)
        case .gameOver: gameOver(unit: unit)
        }
    }

    // MARK: Screens

    private func home(unit: Double, margin: Double) -> some View {
        VStack(spacing: 0) {
            TitleView(name: GameName.text, unit: unit)
                .frame(height: TitleView.letterHeight(of: GameName.text) * unit)
                .allowsHitTesting(false)
            if model.contest.isOn {
                contestButtons(unit: unit)
                    .padding(.top, 6 * unit)
            }
            Spacer(minLength: 0)
            HStack(spacing: 10 * unit) {
                rankButton(unit: unit)
                settingsButton(width: 52, height: 53, unit: unit)
            }
            HStack(spacing: 10 * unit) {
                button("Leaderboard", kind: .highlight, opens: .leaderboard, unit: unit)
                button(SkinsView.title, opens: .skins, unit: unit)
            }
            .padding(.top, 10 * unit)
        }
        .padding(.horizontal, 24 * unit)
        .padding(.top, max(8, insets.top) + 2 * unit)
        .padding(.bottom, homeBottom)
        .overlay(alignment: .top) {
            // Under the jelly, in the open water between the two groups.
            prompt(unit: unit)
                .frame(height: 0)
                .offset(y: margin + (Config.playHeight - Jelly.startY + 70) * unit)
        }
    }

    /// Swells gently, unless the player prefers less motion.
    private func prompt(unit: Double) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isCalm || model.isCovered)) { moment in
            let wave = isCalm ? 0 : sin(moment.date.timeIntervalSinceReferenceDate * 3.6)
            OutlinedText(text: "Tap to swim", size: 27 * unit, outline: 7 * unit)
                .scaleEffect(1.03 + 0.03 * wave)
        }
        .allowsHitTesting(false)
    }

    private func playing(unit: Double) -> some View {
        VStack {
            HStack {
                pauseButton(unit: unit)
                Spacer()
            }
            Spacer()
        }
        .padding(8 * unit)
    }

    /// The left side stays clear, so the player can see where the jelly is before swimming on.
    private func paused(unit: Double) -> some View {
        VStack(spacing: 10 * unit) {
            Text("Paused")
                .font(font(30, unit: unit))
                .frame(width: 180 * unit, height: 62 * unit)
                .padding(.bottom, Plaque.lip * unit)
                .background { Plaque(paint: .card, unit: unit) }
                .allowsHitTesting(false)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 92 * unit)
            Spacer(minLength: 0)
            mainButton("Keep swimming", unit: unit)
            HStack(spacing: 10 * unit) {
                button("Home", unit: unit) { model.goHome() }
                button("Settings", opens: .settings, unit: unit)
            }
        }
        .padding(.horizontal, 24 * unit)
        .padding(.bottom, 56 * unit)
    }

    private func gameOver(unit: Double) -> some View {
        VStack(spacing: 10 * unit) {
            ResultCard(model: model, unit: unit, textSize: min(textSize, 1.25))
                .allowsHitTesting(false)
                .padding(.top, 62 * unit)
                .padding(.bottom, 6 * unit)
            mainButton("Play again", unit: unit)
            HStack(spacing: 10 * unit) {
                button("Leaderboard", kind: .highlight, opens: .leaderboard, unit: unit)
                button(SkinsView.title, opens: .skins, unit: unit)
            }
            HStack(spacing: 10 * unit) {
                button("Ranks", opens: .ranks, unit: unit)
                button("Home", unit: unit) { model.goHome() }
            }
            if let note = model.contest.lastRunNote {
                OutlinedText(text: note, size: 14 * unit, face: .words, outline: 4.5 * unit)
                    .allowsHitTesting(false)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24 * unit)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Out of the way of the grid of buttons, across from where the pause button was.
        .overlay(alignment: .topTrailing) {
            settingsButton(width: 42, height: 37, unit: unit)
                .padding(8 * unit)
        }
    }

    // MARK: Buttons

    /// The contest's clock, which opens the leaderboard, and a link to its rules.
    /// The link is on the right, away from the jelly.
    private func contestButtons(unit: Double) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Button {
                model.open(.leaderboard)
            } label: {
                ContestBanner(
                    contest: model.contest, unit: unit, textSize: min(textSize, 1.15), announcesPrize: true)
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityIdentifier("contest")
            Button {
                model.open(.rules)
            } label: {
                OutlinedText(text: "Official rules", size: 14 * unit, face: .words, outline: 4.5 * unit)
                    .padding(.horizontal, 6 * unit)
                    .frame(height: 36 * unit)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Official rules")
        }
    }

    /// Shows the player's rank and opens the list of ranks.
    private func rankButton(unit: Double) -> some View {
        let rank = Rank.earned(by: model.best)
        let best = model.best > 0 ? "Best \(model.best)" : nil
        let next = model.target.map { "Next: \($0.text)" }
        return Button {
            model.open(.ranks)
        } label: {
            HStack(spacing: 10 * unit) {
                Image(uiImage: Art.image(rank.seal))
                    .resizable()
                    .frame(width: 48 * unit, height: 48 * unit)
                VStack(alignment: .leading, spacing: 1 * unit) {
                    HStack(alignment: .firstTextBaseline, spacing: 9 * unit) {
                        Text(rank.name).font(font(20, unit: unit))
                        if let best { Text(best).font(words(14, unit: unit)) }
                    }
                    if let next { Text(next).font(words(14, unit: unit)) }
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
            }
            .padding(.leading, 12 * unit)
            .padding(.trailing, 10 * unit)
            .frame(height: 53 * unit)
        }
        .buttonStyle(PlaqueButtonStyle(unit: unit))
        .accessibilityLabel(["Ranks", rank.name, best, next].compactMap { $0 }.joined(separator: ". "))
        .accessibilityIdentifier("ranks")
    }

    /// Does the same as a tap on the water.
    private func mainButton(_ title: String, unit: Double) -> some View {
        Button {
            model.play()
        } label: {
            label(title, size: 22, height: 50, unit: unit)
        }
        .buttonStyle(PlaqueButtonStyle(kind: .main, unit: unit))
    }

    private func button(
        _ title: String, kind: PlaqueButtonStyle.Kind = .plain, opens sheet: GameModel.Sheet, unit: Double
    ) -> some View {
        button(title, kind: kind, unit: unit) { model.open(sheet) }
    }

    private func button(
        _ title: String, kind: PlaqueButtonStyle.Kind = .plain, unit: Double, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            label(title, size: 17, height: 42, unit: unit)
        }
        .buttonStyle(PlaqueButtonStyle(kind: kind, unit: unit))
    }

    private func label(_ title: String, size: Double, height: Double, unit: Double) -> some View {
        Text(title)
            .font(font(size, unit: unit))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 10 * unit)
            .frame(maxWidth: .infinity)
            .frame(height: height * unit)
    }

    private func settingsButton(width: Double, height: Double, unit: Double) -> some View {
        Button {
            model.open(.settings)
        } label: {
            Image(systemName: "gearshape.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 23 * unit, height: 23 * unit)
                .frame(width: width * unit, height: height * unit)
        }
        .buttonStyle(PlaqueButtonStyle(unit: unit))
        .accessibilityLabel("Settings")
    }

    private func pauseButton(unit: Double) -> some View {
        Button {
            model.pauseRun()
        } label: {
            HStack(spacing: 4 * unit) {
                ForEach(0..<2, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1.5 * unit)
                        .frame(width: 5 * unit, height: 15 * unit)
                }
            }
            .frame(width: 42 * unit, height: 37 * unit)
        }
        .buttonStyle(PlaqueButtonStyle(unit: unit))
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel("Pause")
    }

    private func font(_ size: Double, unit: Double) -> Font {
        .custom(Lettering.fontName, fixedSize: size * unit * min(textSize, 1.25))
    }

    private func words(_ size: Double, unit: Double) -> Font {
        .words(fixedSize: size * unit * min(textSize, 1.25))
    }
}

/// The score of the last run, stamped with the rank it reached.
private struct ResultCard: View {
    let model: GameModel
    let unit: Double
    let textSize: Double
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @State private var hasLanded = false
    @State private var isStamped = false

    var body: some View {
        VStack(spacing: 0) {
            OutlinedText(
                text: "\(model.score)", size: 70 * unit, face: .score, color: .white, edge: Palette.bark,
                outline: 6 * unit, drop: 5 * unit
            )
            .frame(height: 62 * unit)
            Group {
                if isBetter {
                    Text(result)
                        .font(.custom(Lettering.fontName, fixedSize: 21 * unit * textSize))
                        .foregroundStyle(Color(uiColor: Palette.rose))
                } else {
                    Text(result).font(words(18))
                }
            }
            .padding(.top, 14 * unit)
            if let target = model.target {
                meter(progress: Double(model.best) / Double(max(1, target.score)))
                    .padding(.top, 14 * unit)
                    .padding(.bottom, 9 * unit)
                Text("Next: \(target.text)")
                    .font(words(15.5))
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        // The lower half of the seal is on the card.
        .padding(.top, 58 * unit)
        .padding(.bottom, (20 + Plaque.lip) * unit)
        .padding(.horizontal, 24 * unit)
        .frame(width: 272 * unit)
        .background { Plaque(paint: .card, unit: unit) }
        .overlay(alignment: .top) {
            Image(uiImage: Art.image(Rank.earned(by: model.score).seal))
                .resizable()
                .frame(width: 92 * unit, height: 92 * unit)
                .scaleEffect(isStamped ? 1 : 1.9)
                .rotationEffect(.degrees(isStamped ? 0 : -14))
                .opacity(isStamped ? 1 : 0)
                .offset(y: -46 * unit)
        }
        .rotationEffect(.degrees(hasLanded ? 0 : -2))
        .offset(y: hasLanded ? 0 : -60 * unit)
        .opacity(hasLanded ? 1 : 0)
        .onAppear(perform: enter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            ["Score \(model.score)", result, model.target.map { "Next: \($0.text)" }]
                .compactMap { $0 }.joined(separator: ". "))
        .accessibilityAddTraits(.isStaticText)
    }

    private func enter() {
        guard !isCalm else {
            hasLanded = true
            isStamped = true
            return
        }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.62)) { hasLanded = true }
        withAnimation(.spring(response: 0.26, dampingFraction: 0.6).delay(0.24)) { isStamped = true }
    }

    private var isBetter: Bool { model.newRank != nil || model.isNewBest }

    private var result: String {
        if let rank = model.newRank { return "New rank: \(rank.name)" }
        return model.isNewBest ? "New best!" : "Best \(model.best)"
    }

    /// How close the best score is to the next target.
    private func meter(progress: Double) -> some View {
        GeometryReader { area in
            RoundedRectangle(cornerRadius: 5 * unit)
                .fill(Color(uiColor: Palette.turquoise))
                .overlay(alignment: .top) {
                    Color(uiColor: Palette.paleTurquoise).frame(height: 2 * unit)
                }
                .clipShape(.rect(cornerRadius: 5 * unit))
                .frame(width: max(9 * unit, Double(area.size.width) * min(1, progress)))
        }
        .padding(3 * unit)
        .frame(height: 15 * unit)
        .background(Color(uiColor: Palette.bark), in: .rect(cornerRadius: 8 * unit))
    }

    private func words(_ size: Double) -> Font {
        .words(fixedSize: size * unit * textSize)
    }
}

extension Rank {
    /// The picture of this rank's seal.
    var seal: String { "seal-\(name.lowercased())" }
}
