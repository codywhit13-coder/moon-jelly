import SwiftUI

/// A drawn panel or button that stretches in the middle, so its corners keep their shape.
struct Plaque: View {
    let picture: String
    /// Points per play-area unit.
    let unit: Double
    /// Size of each corner in units.
    var corner = 18.0

    /// Every frame picture is 72 wide with corners of 26, and `Art.image` has 360 pixels for it.
    var body: some View {
        let points = corner / 26 * 72 * unit
        let inset = corner * unit
        if let picture = Art.image(picture).cgImage {
            Image(
                uiImage: UIImage(cgImage: picture, scale: Double(picture.width) / points, orientation: .up)
            )
            .resizable(
                capInsets: EdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset))
            .interpolation(.high)
        }
    }
}

/// A button that sinks into its own shadow while it is pressed.
struct PlaqueButtonStyle: ButtonStyle {
    enum Kind: String {
        case main = "button-main"
        case plain = "button-plain"
    }

    var kind = Kind.plain
    var unit = 1.0
    var corner = 18.0
    /// Keeps the button down, for the chosen one of a group.
    var isHeld = false

    func makeBody(configuration: Configuration) -> some View {
        let isDown = configuration.isPressed || isHeld
        configuration.label
            .foregroundStyle(Color(uiColor: Palette.ink))
            // The lower edge is thicker than the upper one.
            .padding(.bottom, 5 * unit)
            .offset(y: isDown ? 3.2 * unit : 0)
            .background {
                Plaque(picture: kind.rawValue + (isDown ? "-pressed" : ""), unit: unit, corner: corner)
            }
            .contentShape(.rect)
            .hoverEffect(.highlight)
    }
}

extension Font {
    /// The game's font at a size that follows the player's preferred text size.
    static func print(_ size: Double, relativeTo style: TextStyle = .body) -> Font {
        .custom(Lettering.fontName, size: size, relativeTo: style)
    }
}
