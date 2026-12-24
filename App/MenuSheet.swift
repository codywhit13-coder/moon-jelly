import SwiftUI

/// The frame shared by the leaderboard, ranks and settings screens.
struct MenuSheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: Palette.paper))
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text(title)
                            .font(.print(24, relativeTo: .title2))
                            .accessibilityAddTraits(.isHeader)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                            .font(.print(17))
                    }
                }
        }
        .font(.print(17))
        .foregroundStyle(Color(uiColor: Palette.ink))
        .tint(Color(uiColor: Palette.ink))
        // The colors are chosen for a light background.
        .preferredColorScheme(.light)
    }
}

extension View {
    /// One row of a list. The highlighted row stands out like a printed label.
    func menuRow(isHighlighted: Bool = false) -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 9)
            // The empty space between the words and pictures can be tapped too.
            .contentShape(.rect)
            .background {
                if isHighlighted {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(uiColor: Palette.paleTurquoise))
                        .strokeBorder(Color(uiColor: Palette.ink), lineWidth: 2.5)
                }
            }
    }
}
