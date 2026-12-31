import MoonJellyRules
import SwiftUI

/// Every rank, the score that earns it and the skin it unlocks.
struct RanksView: View {
    let model: GameModel
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        MenuSheet(title: "Ranks") {
            ScrollView {
                VStack(spacing: 10) {
                    Text("Reach a score to earn its rank and skin.")
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 4)
                    ForEach(Rank.allCases.filter { !$0.color.isPremium }, id: \.self) { row($0) }
                    Text("Premium ranks")
                        .font(.print(20, relativeTo: .headline))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(Rank.allCases.filter(\.color.isPremium), id: \.self) { row($0) }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func row(_ rank: Rank) -> some View {
        let isEarned = rank.isEarned(by: model.best)
        let isWorn = rank.color == model.color
        return Button {
            model.wear(rank.color)
        } label: {
            HStack(spacing: 10) {
                picture(rank.seal, isEarned: isEarned)
                VStack(alignment: .leading, spacing: 2) {
                    Text(rank.name)
                        .font(.print(18, relativeTo: .headline))
                    Text(rank == .drifter ? "First rank" : "Score \(rank.score)")
                        .font(.words(.footnote))
                    // Large text needs the whole width.
                    if textSize.isAccessibilitySize { pill(rank, isEarned: isEarned, isWorn: isWorn) }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                picture("portrait-\(rank.color.rawValue)", isEarned: isEarned)
                if !textSize.isAccessibilitySize {
                    pill(rank, isEarned: isEarned, isWorn: isWorn)
                        .frame(minWidth: 92, alignment: .trailing)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 9)
            .padding(.bottom, 9 + 4)
            .contentShape(.rect)
            .background { Plaque(paint: isWorn ? .mint : isEarned ? .card : .dim, lip: 4) }
        }
        .buttonStyle(RowButtonStyle())
        .disabled(!isEarned)
        .accessibilityLabel(
            "\(rank.name), \(rank.color.name) jelly. "
                + (isEarned ? "Unlocked" : "Locked. Reach a score of \(rank.score)"))
        .accessibilityAddTraits(isWorn ? .isSelected : [])
    }

    private func pill(_ rank: Rank, isEarned: Bool, isWorn: Bool) -> some View {
        if isWorn { return StatusPill(text: "Equipped", icon: "checkmark", paint: .teal) }
        if isEarned { return StatusPill(text: "Equip", paint: .gold) }
        return StatusPill(text: "\(rank.score)", icon: "lock.fill", paint: .sand)
    }

    private func picture(_ name: String, isEarned: Bool) -> some View {
        Image(uiImage: Art.image(name))
            .resizable()
            .frame(width: 46, height: 46)
            .grayscale(isEarned ? 0 : 1)
            .opacity(isEarned ? 1 : 0.55)
    }
}

/// Unlike the plain style, this keeps the text of locked ranks easy to read.
private struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 2 : 0)
            .hoverEffect(.highlight)
    }
}
