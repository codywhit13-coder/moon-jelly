import MoonJellyRules
import SwiftUI

/// Every rank, the score that earns it and the skin it unlocks.
struct RanksView: View {
    let model: GameModel

    var body: some View {
        MenuSheet(title: "Ranks") {
            ScrollView {
                VStack(spacing: 2) {
                    Text("Reach a score to earn its rank and skin. Tap one to wear it.")
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 8)
                    ForEach(Rank.allCases, id: \.self) { row($0) }
                }
                .padding(.horizontal)
                .padding(.bottom)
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
            HStack(spacing: 14) {
                picture(rank.seal, isEarned: isEarned)
                VStack(alignment: .leading, spacing: 2) {
                    Text(rank.name).font(.print(20, relativeTo: .headline))
                    Text(rank == .drifter ? "First rank" : "Score \(rank.score)" + (rank.color.isPremium ? ", premium skin" : ""))
                        .font(.print(15, relativeTo: .subheadline))
                }
                Spacer()
                picture("portrait-\(rank.color.rawValue)", isEarned: isEarned)
                Image(systemName: isWorn ? "checkmark.circle.fill" : isEarned ? "circle" : "lock.fill")
                    .font(.title3.bold())
                    .frame(width: 28)
            }
            .menuRow(isHighlighted: isWorn)
        }
        .buttonStyle(RowButtonStyle())
        .disabled(!isEarned)
        .accessibilityLabel(
            "\(rank.name), \(rank.color.name) jelly. "
                + (isEarned ? "Unlocked" : "Locked. Reach a score of \(rank.score)"))
        .accessibilityAddTraits(isWorn ? .isSelected : [])
    }

    private func picture(_ name: String, isEarned: Bool) -> some View {
        Image(uiImage: Art.image(name))
            .resizable()
            .frame(width: 56, height: 56)
            .grayscale(isEarned ? 0 : 1)
            .opacity(isEarned ? 1 : 0.5)
    }
}

/// Unlike the plain style, this keeps the text of locked ranks easy to read.
private struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}
