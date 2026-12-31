import SwiftUI

/// The frame shared by the screens that open over the game.
struct MenuSheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .menuPage(title)
                .toolbar { done }
        }
        .font(.words())
        .foregroundStyle(Color(uiColor: Palette.bark))
        .tint(Color(uiColor: Palette.bark))
        // The colors are chosen for a light background.
        .preferredColorScheme(.light)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .roomyOnPad()
    }

    @ToolbarContentBuilder
    private var done: some ToolbarContent {
        if #available(iOS 26.0, *) {
            // The button has a shape of its own, so it needs no glass behind it.
            ToolbarItem(placement: .topBarTrailing) { doneButton }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarTrailing) { doneButton }
        }
    }

    private var doneButton: some View {
        Button {
            dismiss()
        } label: {
            Text("Done")
                .font(.print(16))
                .padding(.horizontal, 14)
                .frame(minHeight: 33)
        }
        .buttonStyle(PlaqueButtonStyle(corner: 13))
        // The bar has no room for larger words.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

extension View {
    /// A large page on iPad instead of a small floating window.
    @ViewBuilder
    fileprivate func roomyOnPad() -> some View {
        if #available(iOS 18.0, *) { presentationSizing(.page) } else { self }
    }

    /// The background and title of a sheet, or of a page inside one.
    func menuPage(_ title: String) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: Palette.paper))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.print(24, relativeTo: .title2))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }

    /// One row of a list. The highlighted row stands out like a printed label.
    func menuRow(isHighlighted: Bool = false) -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 9)
            // The empty space between the words and pictures can be tapped too.
            .contentShape(.rect)
            .background {
                if isHighlighted {
                    Plaque(paint: .mint, lip: 0)
                }
            }
    }
}
