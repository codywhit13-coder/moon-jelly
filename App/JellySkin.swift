import MoonJellyRules
import UIKit

/// The paint for one jelly color.
struct JellySkin {
    let bellTop: UIColor
    let bellBottom: UIColor
    let line: UIColor
    let tentacle: UIColor

    private init(_ bellTop: Int, _ bellBottom: Int, line: Int, tentacle: Int) {
        self.bellTop = UIColor(hex: bellTop)
        self.bellBottom = UIColor(hex: bellBottom)
        self.line = UIColor(hex: line)
        self.tentacle = UIColor(hex: tentacle)
    }

    init(_ color: JellyColor) {
        switch color {
        case .turquoise: self.init(0x8FF0E6, 0x2FB3B6, line: 0xE6FFFB, tentacle: 0x5FD9D2)
        case .blue: self.init(0xA9D6FF, 0x3A78DC, line: 0xECF5FF, tentacle: 0x69A5EE)
        case .lime: self.init(0xEEF7A0, 0x86BD3C, line: 0xFBFFE6, tentacle: 0xB0D95F)
        case .violet: self.init(0xD3C0FF, 0x7A55D8, line: 0xF4EEFF, tentacle: 0xA287EE)
        case .pink: self.init(0xFFB3E0, 0xD63A94, line: 0xFFEEF8, tentacle: 0xF070B8)
        case .pearl: self.init(0xFFFFFF, 0xAAA3E6, line: 0xC4BDF2, tentacle: 0xB9B2F0)
        }
    }

    static let crashed = JellySkin(0xDFECEB, 0x8EAAB0, line: 0xE6FFFB, tentacle: 0xA9C3C6)
}
