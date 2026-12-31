import MoonJellyRules
import UIKit

enum Palette {
    static let ink = UIColor(hex: 0x34122F)
    /// The edges and words of buttons, cards and scores.
    static let bark = UIColor(hex: 0x3B2219)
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

    /// Plain colors past the ends of the pictures. `inkFor` in `preview/art.js` works out those of the other styles.
    static func plain(_ reef: ReefStyle) -> (sky: UIColor, deepSand: UIColor, deepWall: UIColor) {
        switch reef {
        case .sunset: (UIColor(hex: 0xF58B73), UIColor(hex: 0x43163C), UIColor(hex: 0x3D143A))
        case .moonlight: (UIColor(hex: 0x85B0DE), UIColor(hex: 0x221C4A), UIColor(hex: 0x1F1945))
        case .kelp: (UIColor(hex: 0x80BD78), UIColor(hex: 0x103130), UIColor(hex: 0x0F2E2D))
        case .candy: (UIColor(hex: 0xF487B8), UIColor(hex: 0x3F1A58), UIColor(hex: 0x3B1853))
        }
    }

    static let crashedTentacle = UIColor(hex: 0xD8E2DF)

    static func tentacle(_ color: JellyColor) -> UIColor {
        switch color {
        case .turquoise: UIColor(hex: 0x8FF0DC)
        case .blue: UIColor(hex: 0xA6D0FF)
        case .lime: UIColor(hex: 0xE2F58D)
        case .violet: UIColor(hex: 0xA685F2)
        case .pink: UIColor(hex: 0xF782C2)
        case .pearl: UIColor(hex: 0xFBF6FF)
        // Premium jellies have arms of their own. See PremiumLook.
        default: crashedTentacle
        }
    }

    /// The jellies for 50, 75 and 100 points have tentacles with a second color at the end.
    static func tentacleTip(_ color: JellyColor) -> UIColor? {
        switch color {
        case .violet: UIColor(hex: 0xECDFFF)
        case .pink: UIColor(hex: 0xFFE6F4)
        case .pearl: UIColor(hex: 0xF6CF72)
        default: nil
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
