import Accessibility
import MoonJellyRules
import SwiftUI

/// Jelly colors and reef styles. They only change how the game looks.
struct SkinsView: View {
    private enum Look: Equatable {
        case jelly(JellyColor)
        case reef(ReefStyle)
    }

    static let title = "Skins & themes"
    private static let unreachable = "The shop can't be reached. Try again later."
    let model: GameModel
    @Environment(\.dynamicTypeSize) private var textSize
    /// A locked look that the player wants to see.
    @State private var wanted: Look?

    var body: some View {
        MenuSheet(title: Self.title) {
            VStack(spacing: 10) {
                // These stay in view while the choices scroll.
                mirror
                    .frame(maxHeight: 140)
                status
                    .frame(minHeight: 124, alignment: wanted == nil ? .center : .top)
                    .padding(.horizontal)
                    // Larger text would leave no room for the choices.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                ScrollView {
                    VStack(spacing: 12) {
                        heading("Jelly colors")
                        grid(JellyColor.allCases.filter { !$0.isPremium }.map { .jelly($0) }, columns: jellyColumns)
                        heading("Earned premium skins")
                            .padding(.top, 12)
                        grid(JellyColor.allCases.filter { $0.isPremium && !$0.isForSale }.map { .jelly($0) }, columns: jellyColumns)
                        if model.shop.isOpen || model.lendsShopSkins { shopSkins }
                        heading("Reef styles")
                            .padding(.top, 12)
                        grid(ReefStyle.allCases.map { .reef($0) }, columns: textSize.isAccessibilitySize ? 1 : 2)
                    }
                    .padding([.horizontal, .bottom])
                }
            }
            .frame(maxWidth: 560)
        }
        .task { await model.shop.loadPrices() }
        .onAppear {
            // An answer that came after this screen was closed is old news by now.
            if !model.shop.isBusy { model.shop.note = nil }
        }
        .onChange(of: model.shop.owned) {
            // Bought now, or approved on another device while this screen was open.
            if case .jelly(let color) = wanted, model.shop.owned.contains(color) { wanted = nil }
        }
        .onChange(of: wanted) { if wanted != nil { announceDetail() } }
        .onChange(of: model.shop.note) { if model.shop.note != nil { announceDetail() } }
        .onDisappear { model.shop.note = nil }
    }

    /// Larger names need wider tiles.
    private var jellyColumns: Int {
        textSize.isAccessibilitySize ? 1 : textSize >= .xxLarge ? 2 : 3
    }

    /// The words change far from the button that was tapped, so VoiceOver would not notice them.
    private func announceDetail() {
        AccessibilityNotification.Announcement(detail).post()
    }

    // MARK: The shop

    @ViewBuilder
    private var shopSkins: some View {
        heading("Shop skins")
            .padding(.top, 12)
        Text(
            model.shop.isOpen
                ? "Bought once and kept for good. They only change how the jelly looks."
                : "Free to try in this test version. Nothing can be bought yet."
        )
        .font(.words(.subheadline))
        .frame(maxWidth: .infinity, alignment: .leading)
        grid(JellyColor.allCases.filter(\.isForSale).map { .jelly($0) }, columns: jellyColumns)
        if model.shop.isOpen {
            Button {
                wanted = nil
                Task { await model.shop.restore() }
            } label: {
                Text("Restore purchases")
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(PlaqueButtonStyle())
            .disabled(model.shop.isBusy)
            .opacity(model.shop.isBusy ? 0.5 : 1)
        }
    }

    /// The shop skin that the player wants to see, if it has to be bought first.
    private var offer: JellyColor? {
        if case .jelly(let color) = wanted, color.isForSale, model.shop.isOpen { color } else { nil }
    }

    /// Apple's own window asks for a confirmation before anything is bought.
    private func buyButton(_ skin: JellyColor, price: String) -> some View {
        mainButton(model.shop.isBusy ? "One moment…" : "Buy for \(price)", isReady: !model.shop.isBusy) {
            Task { await model.buy(skin) }
        }
    }

    private func words(for note: Shop.Note) -> String {
        switch note {
        case .bought: "It's yours to keep. Thank you!"
        case .waiting: "This purchase needs approval first. The skin unlocks as soon as it's approved."
        case .failed: "That didn't work. If you were charged, tap Restore purchases."
        case .unreachable: Self.unreachable
        case .restoreFailed: "Your purchases couldn't be restored. Check your internet connection and try again."
        case .restored: "Your skins are back."
        case .nothingToRestore: "There are no purchases to restore on this Apple Account."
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
            .clipShape(.rect(cornerRadius: 14, style: .continuous))
            .padding(Plaque.edge)
            .padding(.bottom, Plaque.lip)
            .background { Plaque(paint: .sand) }
            .accessibilityHidden(true)
    }

    private var status: some View {
        VStack(spacing: 6) {
            Text(wanted.map { name($0) } ?? "\(name(.jelly(model.color))), \(name(.reef(model.reef)))")
                .font(.print(20, relativeTo: .headline))
            Text(detail).font(.words(.subheadline))
            if let offer {
                if model.shop.canBuy, model.shop.note != .waiting, let price = model.shop.prices[offer] {
                    buyButton(offer, price: price)
                }
            } else if let wanted, canLend(wanted) {
                mainButton("Watch an ad", isReady: model.ads.canEarnReward) {
                    Task { await watchAd(for: wanted) }
                }
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func mainButton(_ title: String, isReady: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(PlaqueButtonStyle(kind: .main))
        .disabled(!isReady)
        .opacity(isReady ? 1 : 0.5)
        .padding(.top, 4)
    }

    private var detail: String {
        if let note = model.shop.note { return words(for: note) }
        // The Buy button says so itself.
        if model.shop.isBusy, offer == nil { return "One moment…" }
        if let offer {
            if !model.shop.canBuy { return "Purchases are turned off on this device." }
            if model.shop.prices[offer] != nil { return "Bought once and yours to keep." }
            return model.shop.isLoadingPrices ? "Asking for the price…" : Self.unreachable
        }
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
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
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
            VStack(spacing: 6) {
                picture(look)
                    .overlay(alignment: .topTrailing) {
                        if isLocked {
                            Image(systemName: "lock.fill")
                                .font(.footnote)
                                .padding(5)
                                .background(Color(uiColor: Palette.paper), in: .circle)
                                .offset(x: 5, y: -3)
                        }
                    }
                namePill(look, isWorn: isWorn)
                if let price = shopText(for: look, isLocked: isLocked) {
                    Text(price).font(.words(.footnote))
                }
            }
            .padding(.horizontal, 7)
            .padding(.top, 9)
            .padding(.bottom, 8 + 4)
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
            .background { Plaque(paint: isWorn ? .mint : .card, lip: 4) }
        }
        .buttonStyle(.plain)
        .contentShape(.hoverEffect, .rect(cornerRadius: 16))
        .hoverEffect(.highlight)
        .accessibilityLabel(name(look) + (isLocked ? ". Locked" + (price(of: look).map { ". \($0)" } ?? "") : ""))
        .accessibilityAddTraits(isWorn ? .isSelected : [])
    }

    /// As wide as the picture's card, so the names line up with the grid. Teal is worn, and gold is being looked at.
    private func namePill(_ look: Look, isWorn: Bool) -> some View {
        Text(shortName(look))
            .font(.words(.footnote))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 6)
            .padding(.top, 5)
            .padding(.bottom, 5 + 2)
            .frame(maxWidth: .infinity)
            .background {
                Plaque(paint: look == wanted ? .gold : isWorn ? .teal : .sand, corner: 14, lip: 2)
            }
    }

    @ViewBuilder
    private func picture(_ look: Look) -> some View {
        switch look {
        case .jelly(let color):
            Image(uiImage: Art.image("portrait-\(color.rawValue)"))
                .resizable()
                .frame(width: 62, height: 62)
        case .reef(let reef):
            Image(uiImage: Art.view(of: reef))
                .resizable()
                .aspectRatio(2, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 10))
        }
    }

    /// The line under a shop skin. Nil for everything else.
    private func shopText(for look: Look, isLocked: Bool) -> String? {
        guard model.shop.isOpen, case .jelly(let color) = look, color.isForSale else { return nil }
        return isLocked ? price(of: look) ?? "Not bought" : "Yours"
    }

    /// Nil if it is not in the shop.
    private func price(of look: Look) -> String? {
        guard model.shop.isOpen, case .jelly(let color) = look else { return nil }
        return model.shop.prices[color]
    }

    private func tap(_ look: Look) {
        // The answer from Apple belongs to the skin that is being bought.
        guard !model.shop.isBusy else { return }
        model.shop.note = nil
        guard isUnlocked(look) else {
            wanted = look
            if offer != nil { Task { await model.shop.loadPrices() } }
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
