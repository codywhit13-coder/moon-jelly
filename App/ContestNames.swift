import Foundation

/// The made-up names players can pick from, in `assets/ContestNames.json`. The contest server accepts no others.
struct ContestNames: Decodable {
    private let first: [String]
    private let second: [String]

    private static let shared: ContestNames? = {
        guard let file = Bundle.main.url(forResource: "ContestNames", withExtension: "json"),
            let data = try? Data(contentsOf: file)
        else { return nil }
        return try? JSONDecoder().decode(ContestNames.self, from: data)
    }()

    /// For example "Coral Comet 27".
    static func random() -> String {
        guard let first = shared?.first.randomElement(), let second = shared?.second.randomElement(),
            let number = (1...99).filter({ $0 != 69 }).randomElement()
        else {
            assertionFailure("The contest names are missing")
            return ""
        }
        return "\(first) \(second) \(number)"
    }
}
