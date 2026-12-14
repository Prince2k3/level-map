import SwiftUI

/// Draws one ``TreeStyle`` tree standing on the bottom middle of a square frame.
struct TreeView: View {
    let style: TreeStyle
    let color: Color
    let size: CGFloat
    /// Which way the light falls across the tree: -1 from the left, 1 from the right.
    let light: CGFloat
    /// Picks this tree's lean, width and shade.
    let seed: UInt64

    var body: some View {
        Canvas { context, canvas in
            TreeDrawing(style: style, size: canvas, light: light, seed: seed).draw(in: &context, color: color)
        }
        .frame(width: size, height: size)
    }
}

/// The shapes of one tree, kept apart from the view so they can be tested.
struct TreeDrawing {
    let style: TreeStyle
    let size: CGSize
    let light: CGFloat
    let lean: Double
    let width: CGFloat
    /// Added to the leaves as white (above 0) or black (below 0) to vary the shade.
    let tone: Double

    init(style: TreeStyle, size: CGSize, light: CGFloat, seed: UInt64) {
        self.style = style
        self.size = size
        self.light = min(max(light, -1), 1)
        var random = SeededRandom(seed: seed)
        lean = random.value(in: -1...1) * style.lean
        width = 1 + CGFloat(random.value(in: -0.15...0.12) * style.variety)
        tone = random.value(in: -0.12...0.1) * style.variety
    }

    /// The trunk, if it shows.
    var trunk: Path? {
        let w = size.width, h = size.height
        switch style.shape {
        case .pine: return Path(CGRect(x: w * 0.45, y: h * 0.8, width: w * 0.1, height: h * 0.2))
        case .round: return Path(CGRect(x: w * 0.45, y: h * 0.6, width: w * 0.1, height: h * 0.4))
        case .bush: return nil
        }
    }

    /// The leaves.
    var crown: Path {
        let w = size.width * width, h = size.height
        let middle = size.width / 2
        switch style.shape {
        case .pine:
            return Path { path in
                let tiers: [(base: CGFloat, top: CGFloat, half: CGFloat)] = [
                    (0.86, 0.42, 0.36), (0.64, 0.2, 0.29), (0.42, 0.0, 0.21),
                ]
                for tier in tiers {
                    path.move(to: CGPoint(x: middle - w * tier.half, y: h * tier.base))
                    path.addLine(to: CGPoint(x: middle, y: h * tier.top))
                    path.addLine(to: CGPoint(x: middle + w * tier.half, y: h * tier.base))
                    path.closeSubpath()
                }
            }
        case .round:
            return Path { path in
                path.addEllipse(in: CGRect(x: middle - w * 0.34, y: h * 0.04, width: w * 0.68, height: h * 0.6))
                path.addEllipse(in: CGRect(x: middle - w * 0.42, y: h * 0.3, width: w * 0.4, height: h * 0.34))
                path.addEllipse(in: CGRect(x: middle + w * 0.02, y: h * 0.28, width: w * 0.4, height: h * 0.36))
            }
        case .bush:
            return Path { path in
                path.addEllipse(in: CGRect(x: middle - w * 0.46, y: h * 0.56, width: w * 0.5, height: h * 0.44))
                path.addEllipse(in: CGRect(x: middle - w * 0.04, y: h * 0.52, width: w * 0.5, height: h * 0.48))
                path.addEllipse(in: CGRect(x: middle - w * 0.26, y: h * 0.4, width: w * 0.52, height: h * 0.5))
            }
        }
    }

    /// The side of the crown turned away from the light.
    var shade: Path {
        let middle = size.width / 2
        switch style.shape {
        case .pine:
            // Split down the middle, like a cut-paper pine.
            let far = light < 0
                ? CGRect(x: middle, y: 0, width: size.width, height: size.height)
                : CGRect(x: middle - size.width, y: 0, width: size.width, height: size.height)
            return crown.intersection(Path(far))
        case .round, .bush:
            // The crown less a copy of itself moved toward the light leaves a crescent.
            return crown.subtracting(crown.offsetBy(dx: size.width * 0.2 * light, dy: 0))
        }
    }

    func draw(in context: inout GraphicsContext, color: Color) {
        // Leaning about the foot, so the tree stays planted where it stands.
        let foot = CGPoint(x: size.width / 2, y: size.height)
        context.translateBy(x: foot.x, y: foot.y)
        context.rotate(by: .degrees(lean))
        context.translateBy(x: -foot.x, y: -foot.y)

        if let trunk {
            context.fill(trunk, with: .color(style.trunk))
        }
        let crown = crown
        context.fill(crown, with: .color(color))
        if tone != 0 {
            context.fill(crown, with: .color(tone > 0 ? .white.opacity(tone) : .black.opacity(-tone)))
        }
        if light != 0 {
            context.fill(shade, with: .color(.black.opacity(0.22 * abs(Double(light)) + 0.04)))
        }
    }
}
