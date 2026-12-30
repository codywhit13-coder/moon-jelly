import MoonJellyRules
import SwiftUI

/// Jelly colors and reef styles. They only change how the game looks.
struct SkinsView: View {
    private enum Look: Equatable {
        case jelly(JellyColor)
        case reef(ReefStyle)
    }

    static let title = "Skins & themes"
    let model: GameModel
    /// A locked look that the player wants to see.
    @State private var wanted: Look?

    var body: some View {
        MenuSheet(title: Self.title) {
            VStack(spacing: 10) {
                // These stay in view while the choices scroll.
                mirror
                    .frame(maxHeight: 140)
                status
                    .frame(minHeight: 124, alignment: .top)
                    .padding(.horizontal)
                    // Larger text would leave no room for the choices.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                ScrollView {
                    VStack(spacing: 10) {
                        heading("Jelly colors")
                        grid(JellyColor.allCases.filter { !$0.isPremium }.map { .jelly($0) }, columns: 3)
                        heading("Earned premium skins")
                            .padding(.top, 6)
                        grid(JellyColor.allCases.filter { $0.isPremium && !$0.isForSale }.map { .jelly($0) }, columns: 3)
                        if model.showsPaidSkins {
                            heading("Shop skins")
                                .padding(.top, 6)
                            Text("Free to try in this test version. Nothing can be bought yet.")
                                .font(.print(15, relativeTo: .subheadline))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            grid(JellyColor.allCases.filter(\.isForSale).map { .jelly($0) }, columns: 3)
                        }
                        heading("Reef styles")
                            .padding(.top, 6)
                        grid(ReefStyle.allCases.map { .reef($0) }, columns: 2)
                    }
                    .padding([.horizontal, .bottom])
                }
            }
            .frame(maxWidth: 560)
        }
    }

    // MARK: The look being shown

    private var shownColor: JellyColor {
        if case .jelly(let color) = wanted { color } else { model.color }
    }

    private var shownReef: ReefStyle {
        if case .reef(let reef) = wanted { reef } else { model.reef }
    }

    /// The jelly in its reef, about as large as in the game.
    private var mirror: some View {
        Image(uiImage: Art.view(of: shownReef))
            .resizable()
            .aspectRatio(2, contentMode: .fit)
            .overlay {
                if shownColor.isPremium {
                    MovingJelly(color: shownColor)
                } else {
                    GeometryReader { area in
                        Image(uiImage: Art.image("portrait-\(shownColor.rawValue)"))
                            .resizable()
                            .frame(width: area.size.width * 0.22, height: area.size.width * 0.22)
                            .position(x: area.size.width * 0.33, y: area.size.height * 0.42)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color(uiColor: Palette.ink), lineWidth: 3)
            }
            .accessibilityHidden(true)
    }

    private var status: some View {
        VStack(spacing: 6) {
            Text(wanted.map { name($0) } ?? "\(name(.jelly(model.color))), \(name(.reef(model.reef)))")
                .font(.print(20, relativeTo: .headline))
            Text(detail).font(.print(15, relativeTo: .subheadline))
            if let wanted, canLend(wanted) {
                Button {
                    Task { await watchAd(for: wanted) }
                } label: {
                    Text("Watch an ad")
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(PlaqueButtonStyle(kind: .main))
                .disabled(!model.ads.canEarnReward)
                .opacity(model.ads.canEarnReward ? 1 : 0.5)
                .padding(.top, 4)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var detail: String {
        switch wanted {
        case .jelly(let color)?:
            let score = color.rank?.score ?? 0
            if !canLend(.jelly(color)) { return "Reach a score of \(score) to unlock it." }
            guard model.ads.canEarnReward else { return "No ad is ready. A score of \(score) also unlocks it." }
            return "Watch an ad to wear it for 24 hours, or reach a score of \(score) to keep it."
        case .reef?:
            guard model.ads.canEarnReward else { return "No ad is ready. Try again later." }
            return "Watch an ad to unlock it for good."
        case nil:
            if let end = model.trialEnd {
                return "This color is yours until \(end.formatted(date: .abbreviated, time: .shortened))."
            }
            return "Tap a color or a reef to try it."
        }
    }

    /// Whether an ad can unlock it. Premium skins are only earned or bought.
    private func canLend(_ look: Look) -> Bool {
        if case .jelly(let color) = look, color.isPremium { return false }
        return model.ads.isOn
    }

    private func watchAd(for look: Look) async {
        switch look {
        case .jelly(let color): guard await model.tryOn(color) else { return }
        case .reef(let reef): guard await model.unlock(reef) else { return }
        }
        if wanted == look { wanted = nil }
    }

    // MARK: Choices

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.print(20, relativeTo: .headline))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private func grid(_ looks: [Look], columns: Int) -> some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(Array(stride(from: 0, to: looks.count, by: columns)), id: \.self) { first in
                GridRow {
                    ForEach(first..<min(first + columns, looks.count), id: \.self) { tile(looks[$0]) }
                    // Keeps the last row's tiles as wide as the others.
                    ForEach(looks.count..<max(looks.count, first + columns), id: \.self) { _ in
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    }
                }
            }
        }
    }

    private func tile(_ look: Look) -> some View {
        let isLocked = !isUnlocked(look)
        let isWorn = look == .jelly(model.color) || look == .reef(model.reef)
        return Button {
            tap(look)
        } label: {
            VStack(spacing: 4) {
                picture(look)
                HStack(spacing: 5) {
                    if isLocked { Image(systemName: "lock.fill").font(.footnote) }
                    Text(shortName(look))
                }
                .font(.print(15, relativeTo: .subheadline))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            .padding(8)
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(uiColor: Palette.paleTurquoise).opacity(isWorn ? 1 : 0))
                    .strokeBorder(Color(uiColor: Palette.ink).opacity(isWorn || look == wanted ? 1 : 0), lineWidth: 2.5)
            }
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityLabel(name(look) + (isLocked ? ". Locked" : ""))
        .accessibilityAddTraits(isWorn ? .isSelected : [])
    }

    @ViewBuilder
    private func picture(_ look: Look) -> some View {
        switch look {
        case .jelly(let color):
            Image(uiImage: Art.image("portrait-\(color.rawValue)"))
                .resizable()
                .frame(width: 60, height: 60)
        case .reef(let reef):
            Image(uiImage: Art.view(of: reef))
                .resizable()
                .aspectRatio(2, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 8))
        }
    }

    private func tap(_ look: Look) {
        guard isUnlocked(look) else {
            wanted = look
            return
        }
        wanted = nil
        switch look {
        case .jelly(let color): model.wear(color)
        case .reef(let reef): model.choose(reef)
        }
    }

    private func isUnlocked(_ look: Look) -> Bool {
        switch look {
        case .jelly(let color): model.isUnlocked(color)
        case .reef(let reef): model.isUnlocked(reef)
        }
    }

    private func shortName(_ look: Look) -> String {
        switch look {
        case .jelly(let color): color.name
        case .reef(let reef): reef.name
        }
    }

    private func name(_ look: Look) -> String {
        switch look {
        case .jelly: "\(shortName(look)) jelly"
        case .reef: "\(shortName(look)) reef"
        }
    }
}
