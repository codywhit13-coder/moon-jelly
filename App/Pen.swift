import SpriteKit

/// Simple drawing in play-area units. y points up, as it does in the rules.
@MainActor
struct Pen {
    let context: CGContext

    /// Draws a picture at screen resolution. `scale` is pixels per unit.
    static func picture(width: Double, height: Double, scale: Double, draw: (Pen) -> Void) -> SKTexture {
        SKTexture(image: image(width: width, height: height, scale: scale, draw: draw))
    }

    static func image(width: Double, height: Double, scale: Double, draw: (Pen) -> Void) -> UIImage {
        let pixels = CGSize(width: (width * scale).rounded(.up), height: (height * scale).rounded(.up))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: pixels, format: format).image { renderer in
            let context = renderer.cgContext
            context.translateBy(x: 0, y: pixels.height)
            context.scaleBy(x: pixels.width / width, y: -pixels.height / height)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            draw(Pen(context: context))
        }
    }

    // MARK: Shapes

    func fill(_ color: UIColor, _ build: (CGMutablePath) -> Void) {
        let path = CGMutablePath()
        build(path)
        fill(color, path)
    }

    func fill(_ color: UIColor, _ path: CGPath) {
        context.setFillColor(color.cgColor)
        context.addPath(path)
        context.fillPath()
    }

    func stroke(_ color: UIColor, width: Double, _ build: (CGMutablePath) -> Void) {
        let path = CGMutablePath()
        build(path)
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(width)
        context.addPath(path)
        context.strokePath()
    }

    func rect(_ color: UIColor, x: Double, y: Double, width: Double, height: Double) {
        context.setFillColor(color.cgColor)
        context.fill(CGRect(x: x, y: y, width: width, height: height))
    }

    func roundedRect(
        _ color: UIColor, x: Double, y: Double, width: Double, height: Double, radius: Double
    ) {
        fill(color, Pen.roundedRect(x: x, y: y, width: width, height: height, radius: radius))
    }

    static func roundedRect(
        x: Double, y: Double, width: Double, height: Double, radius: Double
    ) -> CGPath {
        let corner = min(radius, width / 2, height / 2)
        return CGPath(
            roundedRect: CGRect(x: x, y: y, width: width, height: height),
            cornerWidth: corner, cornerHeight: corner, transform: nil)
    }

    func ellipse(_ color: UIColor, x: Double, y: Double, radiusX: Double, radiusY: Double) {
        context.setFillColor(color.cgColor)
        context.fillEllipse(
            in: CGRect(x: x - radiusX, y: y - radiusY, width: radiusX * 2, height: radiusY * 2))
    }

    func dot(_ color: UIColor, x: Double, y: Double, radius: Double) {
        ellipse(color, x: x, y: y, radiusX: radius, radiusY: radius)
    }

    func line(_ color: UIColor, from start: CGPoint, to end: CGPoint, width: Double) {
        stroke(color, width: width) { path in
            path.move(to: start)
            path.addLine(to: end)
        }
    }

    /// Everything drawn inside `draw` stays within `path`.
    func clipped(to path: CGPath, draw: () -> Void) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        draw()
        context.restoreGState()
    }

    // MARK: Gradients

    func verticalGradient(_ stops: [(color: UIColor, at: Double)], from start: Double, to end: Double) {
        guard let gradient = Pen.gradient(stops) else { return }
        context.drawLinearGradient(
            gradient, start: CGPoint(x: 0, y: start), end: CGPoint(x: 0, y: end),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    func glow(_ color: UIColor, at center: CGPoint, radius: Double, strength: Double) {
        let stops: [(color: UIColor, at: Double)] = [
            (color.withAlphaComponent(strength), 0), (color.withAlphaComponent(0), 1),
        ]
        guard let gradient = Pen.gradient(stops) else { return }
        context.drawRadialGradient(
            gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }

    private static func gradient(_ stops: [(color: UIColor, at: Double)]) -> CGGradient? {
        CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
            colors: stops.map { $0.color.cgColor } as CFArray,
            locations: stops.map { CGFloat($0.at) })
    }
}

extension CGPoint {
    /// The point `length` away. An angle of 0 is straight up, and positive angles lean right.
    func moved(_ length: Double, angle: Double) -> CGPoint {
        CGPoint(x: Double(x) + sin(angle) * length, y: Double(y) + cos(angle) * length)
    }
}

/// A tiny random generator, so the art looks the same on every launch and in the browser preview.
final class ArtRandom {
    private var seed: Int

    init(seed: Int) {
        self.seed = seed
    }

    func callAsFunction(_ low: Double, _ high: Double) -> Double {
        seed = seed * 16_807 % 2_147_483_647
        return low + (high - low) * Double(seed) / 2_147_483_647
    }
}
