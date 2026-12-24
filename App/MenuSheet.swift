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
                .background(Color(uiColor: Palette.panel))
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .fontDesign(.rounded)
        .foregroundStyle(Color(uiColor: Palette.text))
        .tint(Color(uiColor: Palette.text))
        // The colors are chosen for a light background.
        .preferredColorScheme(.light)
    }
}

extension View {
    /// The rounded background behind each row of a menu.
    func menuRow(isHighlighted: Bool = false) -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                Color(uiColor: isHighlighted ? Palette.paleTurquoise : Palette.waterTop),
                in: .rect(cornerRadius: 12))
    }
}
