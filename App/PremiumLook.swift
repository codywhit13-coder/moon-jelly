import MoonJellyRules
import UIKit

/// The colors of one premium jelly. `preview/premium.js` has the same list.
struct PremiumLook {
    /// From the top of the arms to the bottom.
    let arms: [UIColor]
    /// A dark halo keeps the light readable against a bright sunset.
    let halo: UIColor
    let glow: UIColor
    /// The light that runs down each arm.
    let bead: UIColor
    /// The ring left behind by each pulse.
    let ring: UIColor
    /// What the jelly leaves behind. The first kind also flies out with every pulse.
    let dust: [PremiumTrail.Dust]
    /// Dust that goes up. Other dust sinks.
    var isRising = false
    var hasRays = false
    /// A bright bell needs a dark face.
    var isPale = false
    /// How much light gathers at the bottom of the bell.
    let skirt: Float

    /// Nil for a color that is not premium.
    init?(_ color: JellyColor) {
        switch color {
        case .turquoise, .blue, .lime, .violet, .pink, .pearl:
            return nil
        case .tempest:
            self.init(
                arms: [0x8FB4FF, 0x4A6CFF, 0xE6F6FF], halo: 0x0A1240, glow: 0x4A7DFF, bead: 0xF2FBFF,
                ring: 0xA8CCFF, dust: [.bolt, .drop], skirt: 0.5)
        case .leviathan:
            self.init(
                arms: [0xFFD66B, 0x22C79A, 0x0F8F96], halo: 0x052A2C, glow: 0x1FD6A4, bead: 0xFFF0A8,
                ring: 0x7DFFD2, dust: [.scale, .bubble], skirt: 0.25)
            isRising = true
        case .eclipse:
            self.init(
                arms: [0xFFF0B8, 0xFF8A2A, 0x8C1530], halo: 0x26040F, glow: 0xFF8A30, bead: 0xFFFBE0,
                ring: 0xFFD070, dust: [.flare, .ember], skirt: 0.4)
            hasRays = true
        case .midnight:
            self.init(
                arms: [0xFF4FA8, 0x8A4DFF, 0x35E4FF], halo: 0x140430, glow: 0x7828FF, bead: 0xC8F8FF,
                ring: 0xC9A2FF, dust: [.glint, .star], skirt: 0.6)
        case .dragonfire:
            self.init(
                arms: [0xFFE27A, 0xFF6A1A, 0xB3180F], halo: 0x300604, glow: 0xFF5210, bead: 0xFFF6C0,
                ring: 0xFFB050, dust: [.flame, .ember], skirt: 0.25)
            isRising = true
        case .koi:
            self.init(
                arms: [0xFFFFFF, 0xFF7A4A, 0x27B3B8], halo: 0x04283A, glow: 0x38D8D8, bead: 0xFFFFFF,
                ring: 0xC8FFF8, dust: [.petal, .bubble], skirt: 0.2)
        case .kintsugi:
            self.init(
                arms: [0xFFFFFF, 0xC8D6F4, 0xE0A430], halo: 0x3A2A10, glow: 0xFFCF60, bead: 0xFFF2B0,
                ring: 0xFFE39A, dust: [.leaf, .glint], skirt: 0.12)
            isPale = true
        case .aurora:
            self.init(
                arms: [0x9DFFD0, 0x2FD6B0, 0x9A5CFF], halo: 0x04182E, glow: 0x38F0B0, bead: 0xE8FFF8,
                ring: 0xA8FFE0, dust: [.snow, .star], skirt: 0.25)
        }
    }

    private init(
        arms: [Int], halo: Int, glow: Int, bead: Int, ring: Int, dust: [PremiumTrail.Dust], skirt: Float
    ) {
        self.arms = arms.map { UIColor(hex: $0) }
        self.halo = UIColor(hex: halo)
        self.glow = UIColor(hex: glow)
        self.bead = UIColor(hex: bead)
        self.ring = UIColor(hex: ring)
        self.dust = dust
        self.skirt = skirt
    }

    /// The color of an arm, from 0 at the top to 1 at the bottom.
    func arm(at along: Double) -> UIColor {
        let place = along * Double(arms.count - 1)
        let index = min(arms.count - 2, Int(place))
        return arms[index].mixed(with: arms[index + 1], by: place - Double(index))
    }
}

extension UIColor {
    /// 0 keeps this color and 1 gives the other one.
    func mixed(with other: UIColor, by amount: Double) -> UIColor {
        var mine: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var its: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        getRed(&mine.0, green: &mine.1, blue: &mine.2, alpha: &mine.3)
        other.getRed(&its.0, green: &its.1, blue: &its.2, alpha: &its.3)
        return UIColor(
            red: mine.0 + (its.0 - mine.0) * amount, green: mine.1 + (its.1 - mine.1) * amount,
            blue: mine.2 + (its.2 - mine.2) * amount, alpha: mine.3 + (its.3 - mine.3) * amount)
    }
}
