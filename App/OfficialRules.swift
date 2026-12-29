import Foundation

/// The contest's official rules, from `assets/OfficialRules.json`.
struct OfficialRules: Decodable {
    struct Section: Decodable {
        let title: String
        let text: String
    }

    let version: String
    /// Shows a note until the rules have been checked and approved.
    let isDraft: Bool
    let sections: [Section]

    static let shared: OfficialRules = {
        guard let file = Bundle.main.url(forResource: "OfficialRules", withExtension: "json"),
            let data = try? Data(contentsOf: file),
            let rules = try? JSONDecoder().decode(OfficialRules.self, from: data)
        else {
            assertionFailure("The official rules are missing")
            return OfficialRules(version: "", isDraft: true, sections: [])
        }
        return rules
    }()

    /// Fills in the details that can change without a new version of the game.
    @MainActor
    static func fill(_ text: String, for contest: Contest) -> String {
        let details = [
            "{launch}": contest.schedule?.launchDay ?? "a date still to be announced",
            "{prize}": contest.prize,
            "{sponsor}": contest.page?.sponsor ?? "the developer named on this game's App Store page",
            "{contact}": contest.page?.contact.map { "Write to \($0)." }
                ?? "Use the support link on this game's App Store page.",
        ]
        return details.reduce(text) { $0.replacingOccurrences(of: $1.key, with: $1.value) }
    }
}
