/// The inks the reef is printed in. This never affects the rules.
public enum ReefStyle: String, CaseIterable, Sendable {
    case sunset, moonlight, kelp, candy

    public var name: String { rawValue.capitalized }
}
