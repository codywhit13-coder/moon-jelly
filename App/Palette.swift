import MoonJellyRules
import UIKit

enum Palette {
    static let ink = UIColor(hex: 0x34122F)
    static let paper = UIColor(hex: 0xFFF0D3)
    static let coral = UIColor(hex: 0xFF8F70)
    static let rose = UIColor(hex: 0xB8456A)
    static let apricot = UIColor(hex: 0xFFD9A3)
    static let turquoise = UIColor(hex: 0x45D3C4)
    static let paleTurquoise = UIColor(hex: 0xA4ECDC)
    static let closeCall = UIColor(hex: 0x8FF5DF)
    static let switchOn = UIColor(hex: 0x158F97)

    static let titleEdge = UIColor(hex: 0x38C5B6)
    static let titleStops: [(color: UIColor, location: Double)] = [
        (UIColor(hex: 0xFFF8E4), 0), (UIColor(hex: 0xFFE9BE), 0.5),
        (UIColor(hex: 0xFFB988), 0.78), (UIColor(hex: 0xFB8D74), 1),
    ]
    static let moon = UIColor(hex: 0xFFF3D6)
    static let crater = UIColor(hex: 0xFFBF92)

    /// Plain colors past the ends of the pictures.
    static let sky = UIColor(hex: 0xF58B73)
    static let deepSand = UIColor(hex: 0x43163C)
    static let deepWall = UIColor(hex: 0x3D143A)

    static let crashedTentacle = UIColor(hex: 0xD8E2DF)

    static func tentacle(_ color: JellyColor) -> UIColor {
        switch color {
        case .turquoise: UIColor(hex: 0x8FF0DC)
        case .blue: UIColor(hex: 0xA6D0FF)
        case .lime: UIColor(hex: 0xE2F58D)
        case .violet: UIColor(hex: 0xCBB4FF)
        case .pink: UIColor(hex: 0xFFAAD8)
        case .pearl: UIColor(hex: 0xFBF6FF)
        }
    }
}

extension UIColor {
    convenience init(hex: Int) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
