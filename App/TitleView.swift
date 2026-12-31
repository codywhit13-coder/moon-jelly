import SwiftUI

/// The game's name. It comes from `Support/Name.xcconfig`, the only place to change it.
enum GameName {
    static let text = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""
}

/// The name as a title, cut and printed letter by letter. `preview/title.js` draws the same one.
/// The letters climb like an elevator, and the last o is the moon.
struct TitleView: View {
    let name: String
    /// Points for each play-area unit.
    let unit: Double

    private static let width = 330.0
    private static let height = 200.0
    /// The letters are drawn at this size and then made smaller until the name fits.
    private static let fullSize = 88.0

    /// Room for the letters without the empty space above and below them, in units.
    static func letterHeight(of name: String) -> Double {
        name.contains(" ") ? height : 124
    }

    private struct Letter: Identifiable {
        let id: Int
        let shape: Path
        /// Holes in the moon. Nil for ordinary letters.
        let craters: Path?
        let top: CGPoint
        let bottom: CGPoint
    }

    var body: some View {
        let letters = makeLetters()
        let all = letters.reduce(into: Path()) { $0.addPath($1.shape) }
        ZStack {
            outline(all, color: Palette.ink, width: 16).offset(y: 5 * unit)
            outline(all, color: Palette.ink, width: 16)
            outline(all, color: Palette.titleEdge, width: 5).offset(y: unit)
            ForEach(letters) { face($0) }
        }
        .frame(width: Self.width * unit, height: Self.height * unit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("title")
    }

    private func outline(_ path: Path, color: UIColor, width: Double) -> some View {
        path.stroke(Color(uiColor: color), style: StrokeStyle(lineWidth: width * unit, lineJoin: .round))
    }

    @ViewBuilder
    private func face(_ letter: Letter) -> some View {
        if let craters = letter.craters {
            letter.shape.fill(Color(uiColor: Palette.moon))
            craters.fill(Color(uiColor: Palette.crater))
        } else {
            letter.shape.fill(
                LinearGradient(
                    stops: Palette.titleStops.map { stop in
                        Gradient.Stop(color: Color(uiColor: stop.color), location: stop.location)
                    },
                    startPoint: unitPoint(letter.top), endPoint: unitPoint(letter.bottom)))
        }
    }

    /// Gradients are placed relative to the whole title.
    private func unitPoint(_ point: CGPoint) -> UnitPoint {
        UnitPoint(x: point.x / (Self.width * unit), y: point.y / (Self.height * unit))
    }

    // MARK: Layout

    private func makeLetters() -> [Letter] {
        let lines = name.split(separator: " ").map { $0.map { String($0) } }
        guard !lines.isEmpty else { return [] }
        let capHeight = Lettering.font(size: Self.fullSize).capHeight
        let advances = lines.map { $0.map { Lettering.width($0, size: Self.fullSize) * 0.98 } }
        let widest = advances.map { $0.reduce(0, +) }.max() ?? 1
        let rows = Double(lines.count)
        let size = min(Self.fullSize, 292 * Self.fullSize / max(widest, 1), 150 / (0.9 * rows))
        let shrink = size / Self.fullSize
        let moonIndex = Array(lines.joined()).lastIndex(of: "o")
        let turns = [0.05, -0.04, 0.03, -0.03]

        var letters: [Letter] = []
        for (row, line) in lines.enumerated() {
            var x = (Self.width - advances[row].reduce(0, +) * shrink) / 2
            let middle = Self.height / 2 + (Double(row) - (rows - 1) / 2) * size * 0.9
            for (column, text) in line.enumerated() {
                let advance = advances[row][column] * shrink
                let along = line.count > 1 ? Double(column) / Double(line.count - 1) : 0.5
                let index = letters.count
                let isMoon = index == moonIndex
                // Letter shapes have y pointing up.
                let place = CGAffineTransform(scaleX: unit, y: unit)
                    .translatedBy(x: x + advance / 2, y: middle + 30 / rows * (0.5 - along))
                    .rotated(by: turns[index % turns.count])
                    .scaledBy(x: shrink, y: -shrink)
                let moon = CGPoint(x: 0, y: 30 - capHeight / 2)
                let shape = isMoon ? circle(moon, radius: 25) : Path(Lettering.path(text, size: Self.fullSize))
                letters.append(
                    Letter(
                        id: index,
                        shape: shape.applying(place),
                        craters: isMoon ? craters(around: moon).applying(place) : nil,
                        top: CGPoint(x: 0, y: 66 - capHeight / 2).applying(place),
                        bottom: CGPoint(x: 0, y: -14 - capHeight / 2).applying(place)))
                x += advance
            }
        }
        return letters
    }

    private func craters(around moon: CGPoint) -> Path {
        var path = Path()
        for (x, y, radius) in [(-8.0, -8.0, 6.0), (9, 3, 7), (-6, 11, 4.4), (6, -14, 3.4)] {
            path.addPath(circle(CGPoint(x: moon.x + x, y: moon.y + y), radius: radius, squash: 0.88))
        }
        return path
    }

    private func circle(_ center: CGPoint, radius: Double, squash: Double = 1) -> Path {
        Path(
            ellipseIn: CGRect(
                x: center.x - radius, y: center.y - radius * squash,
                width: radius * 2, height: radius * 2 * squash))
    }
}
