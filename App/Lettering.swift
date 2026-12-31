import CoreText
import SwiftUI

/// The game's font, and outlined letters that stay readable over water and rock.
@MainActor
enum Lettering {
    nonisolated static let fontName = "PottaOne-Regular"

    enum Face {
        /// The game's own letters.
        case display
        /// Plain rounded letters that are easy to read when they are small.
        case words
        /// Heavy rounded digits that all have the same width, so a score does not wobble while it counts.
        case score
    }

    static func font(size: Double, face: Face = .display) -> UIFont {
        if face == .display, let font = UIFont(name: fontName, size: size) { return font }
        let system = UIFont.systemFont(ofSize: size, weight: face == .words ? .bold : .black).fontDescriptor
        var descriptor = system.withDesign(.rounded) ?? system
        if face == .score {
            descriptor = descriptor.addingAttributes([
                .featureSettings: [
                    [
                        UIFontDescriptor.FeatureKey.type: kNumberSpacingType,
                        UIFontDescriptor.FeatureKey.selector: kMonospacedNumbersSelector,
                    ]
                ]
            ])
        }
        return UIFont(descriptor: descriptor, size: size)
    }

    static func width(_ text: String, size: Double) -> Double {
        NSAttributedString(string: text, attributes: [.font: font(size: size)]).size().width
    }

    /// The shape of a line of text with y pointing up, centered on (0, 0).
    static func path(_ text: String, size: Double, face: Face = .display) -> CGPath {
        let font = Self.font(size: size, face: face)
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

/// Light letters with a dark outline, for menus.
struct OutlinedText: View {
    let text: String
    let size: Double
    var face = Lettering.Face.display
    var color = Palette.paper
    var edge = Palette.ink
    /// The thickness of the whole line. Half of it is hidden behind the letters.
    var outline: Double
    /// How far a solid shadow falls below the letters.
    var drop = 0.0

    var body: some View {
        let shape = Path(Lettering.path(text, size: size, face: face))
        let area = shape.boundingRect
        let flipped = shape.applying(
            CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -area.minX, ty: size * 0.6))
        let line = StrokeStyle(lineWidth: outline, lineJoin: .round)
        ZStack {
            if drop > 0 {
                flipped.stroke(Color(uiColor: edge), style: line).offset(y: drop)
                flipped.fill(Color(uiColor: edge)).offset(y: drop)
            }
            flipped.stroke(Color(uiColor: edge), style: line)
            flipped.fill(Color(uiColor: color))
        }
        .frame(width: area.width, height: size * 1.2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
    }
}
