import CoreText
import SwiftUI

/// The game's font, and outlined letters that stay readable over water and rock.
@MainActor
enum Lettering {
    nonisolated static let fontName = "PottaOne-Regular"

    static func font(size: Double) -> UIFont {
        UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size, weight: .heavy)
    }

    static func width(_ text: String, size: Double) -> Double {
        NSAttributedString(string: text, attributes: [.font: font(size: size)]).size().width
    }

    /// The shape of a line of text with y pointing up, centered on (0, 0).
    static func path(_ text: String, size: Double) -> CGPath {
        let font = Self.font(size: size)
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: text, attributes: [.font: font]))
        let path = CGMutablePath()
        let left = -CTLineGetTypographicBounds(line, nil, nil, nil) / 2
        // Letters missing from the font, such as in a player's name, come from a system font.
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = attributes[kCTFontAttributeName as String] as! CTFont
            for (glyph, position) in zip(glyphs, positions) {
                guard let shape = CTFontCreatePathForGlyph(runFont, glyph, nil) else { continue }
                path.addPath(
                    shape,
                    transform: CGAffineTransform(
                        translationX: left + position.x, y: position.y - font.capHeight / 2))
            }
        }
        return path
    }
}

/// Paper-colored letters with an ink outline, for menus.
struct OutlinedText: View {
    let text: String
    let size: Double
    var color = Palette.paper
    var outline: Double

    var body: some View {
        let shape = Path(Lettering.path(text, size: size))
        let area = shape.boundingRect
        let flipped = shape.applying(
            CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -area.minX, ty: size * 0.6))
        ZStack {
            flipped.stroke(
                Color(uiColor: Palette.ink), style: StrokeStyle(lineWidth: outline, lineJoin: .round))
            flipped.fill(Color(uiColor: color))
        }
        .frame(width: area.width, height: size * 1.2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
    }
}
