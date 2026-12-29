import SwiftUI

/// The official rules. Opens from the home screen, the leaderboard and the entry form.
struct RulesView: View {
    static let title = "Official rules"
    let contest: Contest

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if OfficialRules.shared.isDraft {
                    Text("Draft. These rules are not final yet.")
                        .foregroundStyle(Color(uiColor: Palette.rose))
                }
                ForEach(OfficialRules.shared.sections, id: \.title) { section in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(section.title)
                            .font(.print(20, relativeTo: .title3))
                            .accessibilityAddTraits(.isHeader)
                        // Long text is easier to read in the system's font.
                        Text(OfficialRules.fill(section.text, for: contest))
                            .font(.body)
                    }
                }
            }
            .frame(maxWidth: 600, alignment: .leading)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .menuPage(Self.title)
    }
}
