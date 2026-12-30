/// Where in the sea a run has come to. It only changes the background.
public enum Place: Int, CaseIterable, Sendable {
    case shallows, kelpForest, sunkenGates, moonlitDeep

    public var name: String {
        switch self {
        case .shallows: "The shallows"
        case .kelpForest: "Kelp forest"
        case .sunkenGates: "Sunken gates"
        case .moonlitDeep: "Moonlit deep"
        }
    }

    public static func reached(by score: Int) -> Place {
        allCases.last { Config.placeScores[$0.rawValue] <= score } ?? .shallows
    }
}
