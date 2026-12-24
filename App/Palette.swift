import UIKit

enum Palette {
    static let waterTop = UIColor(hex: 0xFFE6C9)
    static let waterHigh = UIColor(hex: 0xFEC6A1)
    static let waterLow = UIColor(hex: 0xF3927F)
    static let waterDeep = UIColor(hex: 0xCF6A7C)
    static let sun = UIColor(hex: 0xFFF6E3)
    static let surface = UIColor(hex: 0xFFF0DC)
    static let foam = UIColor(hex: 0xFFFAEE)

    static let farReef = UIColor(hex: 0xF0A18C)
    static let midReef = UIColor(hex: 0xDE8180)
    static let nearReef = UIColor(hex: 0xBF6176)

    static let rock = UIColor(hex: 0x48223F)
    static let rockShade = UIColor(hex: 0x381830)
    static let rockLight = UIColor(hex: 0x653257)
    static let turquoise = UIColor(hex: 0x3FD0C4)
    static let paleTurquoise = UIColor(hex: 0xA5F2E7)
    static let coral = UIColor(hex: 0xF58D7D)

    static let sandTop = UIColor(hex: 0xA65A70)
    static let sandDeep = UIColor(hex: 0x5F2B47)
    static let sandLine = UIColor(hex: 0xC67A86)
    static let pebble = UIColor(hex: 0x7C3C58)
    /// From the play area outward.
    static let walls = [0xB25A6E, 0x944863, 0x753654, 0x572643].map { UIColor(hex: $0) }

    static let bellTop = UIColor(hex: 0x8FF0E6)
    static let bellBottom = UIColor(hex: 0x2FB3B6)
    static let bellLine = UIColor(hex: 0xE6FFFB)
    static let tentacle = UIColor(hex: 0x5FD9D2)
    static let cheek = UIColor(hex: 0xFF9D92)
    static let face = UIColor(hex: 0x2D1330)
    static let crashedBellTop = UIColor(hex: 0xDFECEB)
    static let crashedBellBottom = UIColor(hex: 0x8EAAB0)
    static let crashedTentacle = UIColor(hex: 0xA9C3C6)

    static let text = UIColor(hex: 0x48223F)
    static let panel = UIColor(hex: 0xFFF0E0, alpha: 0.95)
    static let closePanel = UIColor(hex: 0xA5F2E7, alpha: 0.97)
}

extension UIColor {
    convenience init(hex: Int, alpha: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
