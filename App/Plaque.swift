import SwiftUI

/// A raised card with a thick lower lip, like a key on an arcade machine. `preview/style.css` draws the same one.
struct Plaque: View {
    enum Paint {
        case teal, gold, sand, card, mint, dim, night

        fileprivate var face: UIColor {
            switch self {
            case .teal: UIColor(hex: 0x35D6C3)
            case .gold: UIColor(hex: 0xFFC14A)
            case .sand: UIColor(hex: 0xFFE8C0)
            case .card: UIColor(hex: 0xFFF6E3)
            case .mint: UIColor(hex: 0xBDF3E6)
            case .dim: UIColor(hex: 0xF0DDBB)
            case .night: Palette.ink
            }
        }

        fileprivate var lip: UIColor {
            switch self {
            case .teal: UIColor(hex: 0x14887F)
            case .gold: UIColor(hex: 0xE8703F)
            case .sand, .card: UIColor(hex: 0xD6A56B)
            case .mint: UIColor(hex: 0x4FBFAE)
            case .dim: UIColor(hex: 0xC3A47A)
            case .night: UIColor(hex: 0x17040F)
            }
        }
    }

    let paint: Paint
    /// Points per play-area unit.
    var unit = 1.0
    var corner = 16.0
    var lip = Plaque.lip
    var isDown = false

    static let lip = 5.0
    static let edge = 2.0
    /// How much of its lip a pressed button sinks into.
    static let sink = 0.7

    var body: some View {
        let edge = Self.edge * unit
        let sunk = isDown ? lip * Self.sink * unit : 0
        let face = RoundedRectangle(cornerRadius: max(0, corner - Self.edge) * unit, style: .continuous)
        RoundedRectangle(cornerRadius: corner * unit, style: .continuous)
            .fill(Color(uiColor: paint.lip))
            .strokeBorder(Color(uiColor: Palette.bark), lineWidth: edge)
            .shadow(
                color: Color(uiColor: Palette.bark).opacity(0.3), radius: 1.5 * unit,
                y: (isDown ? 1 : 0.5 * lip) * unit)
            .overlay {
                face
                    .fill(Color(uiColor: paint.face))
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(paint == .night ? 0.22 : 0.7), .white.opacity(0)],
                            startPoint: .top, endPoint: .center),
                        lineWidth: 1.5 * unit)
                    .padding([.horizontal, .top], edge)
                    .padding(.bottom, edge + lip * unit - sunk)
            }
            .padding(.top, sunk)
    }
}

/// A button that sinks into its own lip while it is pressed.
struct PlaqueButtonStyle: ButtonStyle {
    enum Kind {
        case main, highlight, plain

        fileprivate var paint: Plaque.Paint {
            switch self {
            case .main: .teal
            case .highlight: .gold
            case .plain: .sand
            }
        }
    }

    var kind = Kind.plain
    var unit = 1.0
    var corner = 16.0
    /// Keeps the button down, for the chosen one of a group.
    var isHeld = false

    func makeBody(configuration: Configuration) -> some View {
        let isDown = configuration.isPressed || isHeld
        configuration.label
            .font(.print(17))
            .foregroundStyle(Color(uiColor: Palette.bark))
            .offset(y: isDown ? Plaque.lip * Plaque.sink * unit : 0)
            .padding(.bottom, Plaque.lip * unit)
            .background { Plaque(paint: kind.paint, unit: unit, corner: corner, isDown: isDown) }
            .contentShape(.rect)
            .contentShape(.hoverEffect, .rect(cornerRadius: corner * unit))
            .hoverEffect(.highlight)
    }
}

/// Tells at a glance whether a rank's skin is worn, ready or locked.
struct StatusPill: View {
    let text: String
    var icon: String?
    let paint: Plaque.Paint

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).imageScale(.small) }
            Text(text).monospacedDigit()
        }
        .font(.words(.footnote))
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 11)
        .padding(.top, 6)
        .padding(.bottom, 9)
        .background { Plaque(paint: paint, corner: 14, lip: 3) }
    }
}

extension Font {
    /// The game's own letters, for headers and buttons, at a size that follows the player's preferred text size.
    static func print(_ size: Double, relativeTo style: TextStyle = .body) -> Font {
        .custom(Lettering.fontName, size: size, relativeTo: style)
    }

    /// Plain rounded letters for everything that has to be read rather than seen.
    static func words(_ style: TextStyle = .body) -> Font {
        .system(style, design: .rounded, weight: style == .body ? .semibold : .bold)
    }

    /// The same letters at an exact size, for menus that grow with the screen.
    static func words(fixedSize: Double) -> Font {
        .system(size: fixedSize, weight: .bold, design: .rounded)
    }
}
