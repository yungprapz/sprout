import Foundation

/// What a finished session adds to the garden. Longer sessions grow larger
/// plants. The match is fixed and shown in advance, never a surprise draw.
public enum Plant: String, CaseIterable, Codable, Sendable {
    case clover, daisy, tulip, lavender, sunflower, blossom

    public init(duration: TimeInterval) {
        switch duration / 60 {
        case ..<30: self = .clover
        case ..<60: self = .daisy
        case ..<120: self = .tulip
        case ..<180: self = .lavender
        case ..<240: self = .sunflower
        default: self = .blossom
        }
    }

    public var name: String {
        self == .blossom ? "blossom tree" : rawValue
    }

    /// Height relative to the others when planted side by side.
    public var stature: Double {
        switch self {
        case .clover: return 0.5
        case .daisy: return 0.62
        case .tulip: return 0.72
        case .lavender: return 0.82
        case .sunflower: return 1.05
        case .blossom: return 1.35
        }
    }

    /// The plant part-way through growing, from a seed at 0 to full bloom at 1.
    public func drawing(growth: Double) -> Drawing {
        let growth = min(1, max(0, growth))
        var art = Drawing()
        if growth < 1 { art.add(Self.seedling, scale: Self.phase(growth, 0, 0.12) * (1 - Self.phase(growth, 0.12, 0.3))) }
        let height = Self.phase(growth, 0.05, 0.75)
        let bloom = Self.phase(growth, 0.6, 1)
        switch self {
        case .clover: clover(&art, height, bloom)
        case .daisy: daisy(&art, height, bloom)
        case .tulip: tulip(&art, height, bloom)
        case .lavender: lavender(&art, height, bloom)
        case .sunflower: sunflower(&art, height, bloom)
        case .blossom: blossom(&art, height, bloom)
        }
        return art
    }

    // MARK: Parts

    private enum Ink {
        static let deep: UInt32 = 0x344C40, stem: UInt32 = 0x4E6B55, leaf: UInt32 = 0x64845F, leafShade: UInt32 = 0x4F6F52
        static let fresh: UInt32 = 0x8AA873, freshShade: UInt32 = 0x73935F
        static let white: UInt32 = 0xFFFDF7, whiteShade: UInt32 = 0xEBE3D3
        static let butter: UInt32 = 0xF1CF73, butterShade: UInt32 = 0xDDAF4B
        static let rose: UInt32 = 0xE2A9A0, roseShade: UInt32 = 0xCB857B, roseLight: UInt32 = 0xF2CDC5
        static let terracotta: UInt32 = 0xC98268, terracottaShade: UInt32 = 0xA9634B
        static let violet: UInt32 = 0x9C8DBB, violetShade: UInt32 = 0x7B6B9E
        static let bark: UInt32 = 0x80604E, barkShade: UInt32 = 0x664A3B, seed: UInt32 = 0x6B4B3A
    }

    /// Smooth progress through one part of the growth, from 0 to 1.
    private static func phase(_ growth: Double, _ start: Double, _ end: Double) -> Double {
        let t = min(1, max(0, (growth - start) / (end - start)))
        return t * t * (3 - 2 * t)
    }

    private static let seedling: Drawing = {
        var art = Drawing()
        art.add(leaf(Ink.fresh, Ink.freshShade), scale: 0.13, turn: -0.9)
        art.add(leaf(Ink.fresh, Ink.freshShade), scale: 0.13, turn: 0.9)
        return art
    }()

    /// A leaf one unit long pointing up, lit from the left.
    private static func leaf(_ light: UInt32, _ shade: UInt32, width: Double = 0.34) -> Drawing {
        typealias P = Drawing.Point
        var art = Drawing()
        art.fill(light, [.move(P(0, 0)), .quad(P(0, -1), control: P(-width * 1.5, -0.55)),
                         .quad(P(0, 0), control: P(width * 1.5, -0.55)), .close])
        art.fill(shade, [.move(P(0, 0)), .quad(P(0, -1), control: P(width * 0.15, -0.5)),
                         .quad(P(0, 0), control: P(width * 1.5, -0.55)), .close])
        return art
    }

    private static func petal(_ light: UInt32, _ shade: UInt32, width: Double) -> Drawing {
        typealias P = Drawing.Point
        var art = Drawing()
        art.fill(light, [.move(P(0, 0)), .quad(P(-width * 0.75, -0.72), control: P(-width * 0.8, -0.3)),
                         .quad(P(0, -1), control: P(-width * 0.6, -1)), .quad(P(width * 0.75, -0.72), control: P(width * 0.6, -1)),
                         .quad(P(0, 0), control: P(width * 0.8, -0.3)), .close])
        art.fill(shade, [.move(P(0, 0)), .quad(P(0, -0.55), control: P(-width * 0.3, -0.3)),
                         .quad(P(0, 0), control: P(width * 0.3, -0.3)), .close])
        return art
    }

    /// Draws a curved stem and returns a function giving points along it.
    private func stem(_ art: inout Drawing, height: Double, bend: Double, width: Double = 0.028,
                      color: UInt32 = Ink.stem) -> (Double) -> Drawing.Point {
        typealias P = Drawing.Point
        let control = P(bend, -height * 0.5), tip = P(bend * 0.25, -height)
        if height > 0.01 { art.stroke(color, width * min(1, height * 4), [.move(P(0, 0)), .quad(tip, control: control)]) }
        return { t in
            P(2 * (1 - t) * t * control.x + t * t * tip.x, 2 * (1 - t) * t * control.y + t * t * tip.y)
        }
    }

    // MARK: Species

    private func clover(_ art: inout Drawing, _ height: Double, _ bloom: Double) {
        for (bend, tall, turn) in [(-0.16, 0.52, -0.42), (0.17, 0.46, 0.5), (0.02, 0.8, 0.04)] {
            var stalk = Drawing()
            let at = stem(&stalk, height: tall * height, bend: bend * 0.4, width: 0.026)
            let size = (0.22 + 0.1 * tall) * Self.phase(height, 0.15, 0.9)
            for angle in [-1.75, 0, 1.75] {
                stalk.add(Self.leaf(Ink.fresh, Ink.freshShade, width: 0.52), at: at(1), scale: size, turn: angle)
            }
            art.add(stalk, turn: turn)
        }
        // One round flower between the leaves.
        var flower = Drawing()
        let at = stem(&flower, height: 0.86 * height, bend: 0.05, width: 0.022)
        for ring in 0..<3 {
            for index in 0..<(9 - ring * 2) {
                let spread = (Double(index) / Double(8 - ring * 2) - 0.5) * (2.9 - Double(ring) * 0.5)
                flower.add(Self.petal(ring == 0 ? Ink.rose : Ink.roseLight, Ink.roseShade, width: 0.3),
                           at: at(1), scale: bloom * (0.17 - Double(ring) * 0.03), turn: spread)
            }
        }
        art.add(flower, turn: 0.26)
    }

    private func daisy(_ art: inout Drawing, _ height: Double, _ bloom: Double) {
        for (index, turn) in [-1.15, -0.6, 0.65, 1.2].enumerated() {
            art.add(Self.leaf(Ink.leaf, Ink.leafShade, width: 0.3), scale: (index % 3 == 0 ? 0.28 : 0.36) * height, turn: turn)
        }
        for (tall, turn, size) in [(0.6, -0.36, 0.17), (0.66, 0.34, 0.18), (0.88, 0.0, 0.25)] {
            var stalk = Drawing()
            let at = stem(&stalk, height: tall * height, bend: turn * 0.12, width: 0.024)
            for index in 0..<13 {
                stalk.add(Self.petal(Ink.white, Ink.whiteShade, width: 0.26), at: at(1),
                          scale: size * bloom, turn: Double(index) * 2 * .pi / 13)
            }
            let eye = size * (0.12 + 0.24 * bloom) * Self.phase(height, 0.3, 1), centre = at(1)
            stalk.ellipse(Ink.butterShade, centre, eye, eye)
            stalk.ellipse(Ink.butter, .init(centre.x - eye * 0.14, centre.y - eye * 0.16), eye * 0.8, eye * 0.78)
            art.add(stalk, turn: turn)
        }
    }

    private func tulip(_ art: inout Drawing, _ height: Double, _ bloom: Double) {
        typealias P = Drawing.Point
        let at = stem(&art, height: 0.72 * height, bend: 0.03, width: 0.036)
        let top = at(1), size = 0.34 * (0.25 * Self.phase(height, 0.4, 1) + 0.75 * bloom)
        let open = 0.1 + 0.2 * bloom
        art.add(Self.leaf(Ink.roseShade, Ink.terracottaShade, width: 0.6), at: top, scale: size, turn: open * 0.5)
        art.add(Self.leaf(Ink.roseShade, Ink.terracottaShade, width: 0.6), at: top, scale: size, turn: -open * 0.5)
        art.add(Self.leaf(Ink.terracotta, Ink.terracottaShade, width: 0.56), at: top, scale: size * 0.98, turn: open)
        art.add(Self.leaf(Ink.rose, Ink.terracotta, width: 0.56), at: top, scale: size * 0.98, turn: -open)
        art.add(Self.leaf(Ink.roseLight, Ink.rose, width: 0.5), at: P(top.x, top.y + 0.004), scale: size * 0.86)
        art.add(Self.leaf(Ink.leaf, Ink.leafShade, width: 0.2), scale: 0.66 * height, turn: -0.36)
        art.add(Self.leaf(Ink.fresh, Ink.freshShade, width: 0.2), scale: 0.52 * height, turn: 0.42)
    }

    private func lavender(_ art: inout Drawing, _ height: Double, _ bloom: Double) {
        for turn in [-0.85, -0.55, 0.6, 0.9] {
            art.add(Self.leaf(Ink.fresh, Ink.freshShade, width: 0.13), scale: 0.4 * height, turn: turn)
        }
        for (tall, turn) in [(0.72, -0.42), (0.76, 0.4), (0.9, -0.2), (0.88, 0.2), (1.0, 0.0)] {
            var stalk = Drawing()
            let at = stem(&stalk, height: tall * height, bend: turn * 0.15, width: 0.018)
            let shown = Self.phase(height, 0.5, 1) * 0.35 + 0.65 * bloom
            for row in 0..<8 {
                let along = 1 - Double(row) * 0.062, centre = at(along)
                let size = shown * (0.052 + 0.004 * Double(min(row, 5)))
                for side in [-1.0, 1.0] {
                    stalk.add(Self.leaf(side < 0 ? Ink.violet : Ink.violetShade, Ink.violetShade, width: 0.62),
                              at: centre, scale: size * 1.25, turn: side * (0.75 + 0.05 * Double(row % 2)))
                }
            }
            stalk.add(Self.leaf(Ink.violet, Ink.violetShade, width: 0.5), at: at(1), scale: shown * 0.085)
            art.add(stalk, turn: turn)
        }
    }

    private func sunflower(_ art: inout Drawing, _ height: Double, _ bloom: Double) {
        let at = stem(&art, height: 0.76 * height, bend: 0.05, width: 0.042)
        for (along, turn, size) in [(0.22, -1.1, 0.34), (0.38, 1.05, 0.33), (0.6, -0.95, 0.25)] {
            art.add(Self.leaf(Ink.leaf, Ink.leafShade, width: 0.42), at: at(along),
                    scale: size * Self.phase(height, along * 0.7, along * 0.7 + 0.4), turn: turn)
        }
        let top = at(1), size = 0.27 * bloom
        for index in 0..<16 {
            art.add(Self.leaf(Ink.butterShade, Ink.butterShade, width: 0.3), at: top, scale: size, turn: (Double(index) + 0.5) * .pi / 8)
        }
        for index in 0..<16 {
            art.add(Self.leaf(Ink.butter, Ink.butterShade, width: 0.28), at: top, scale: size * 0.94, turn: Double(index) * .pi / 8)
        }
        let eye = 0.04 * Self.phase(height, 0.4, 1) + 0.075 * bloom
        art.ellipse(Ink.barkShade, top, eye, eye)
        art.ellipse(Ink.bark, .init(top.x - eye * 0.1, top.y - eye * 0.1), eye * 0.8, eye * 0.8)
        for index in 0..<14 {
            let angle = Double(index) * 2.4, reach = eye * 0.68 * (Double(index + 1) / 14).squareRoot()
            art.ellipse(Ink.butterShade, .init(top.x + cos(angle) * reach, top.y + sin(angle) * reach), eye * 0.07, eye * 0.07)
        }
    }

    private func blossom(_ art: inout Drawing, _ height: Double, _ bloom: Double) {
        typealias P = Drawing.Point
        let tall = 0.62 * height, wide = 0.055 * height
        art.fill(Ink.bark, [.move(P(-wide * 1.7, 0)), .quad(P(-wide * 0.6, -tall), control: P(-wide * 0.5, -tall * 0.35)),
                            .line(P(wide * 0.6, -tall)), .quad(P(wide * 1.7, 0), control: P(wide * 0.6, -tall * 0.35)), .close])
        art.fill(Ink.barkShade, [.move(P(wide * 0.3, 0)), .quad(P(wide * 0.1, -tall), control: P(wide * 0.1, -tall * 0.35)),
                                 .line(P(wide * 0.6, -tall)), .quad(P(wide * 1.7, 0), control: P(wide * 0.6, -tall * 0.35)), .close])
        art.stroke(Ink.bark, wide * 0.7, [.move(P(0, -tall * 0.6)), .quad(P(-0.2 * height, -tall * 1.05), control: P(-0.12 * height, -tall * 0.75))])
        art.stroke(Ink.barkShade, wide * 0.7, [.move(P(0, -tall * 0.68)), .quad(P(0.2 * height, -tall * 1.08), control: P(0.12 * height, -tall * 0.82))])
        let canopy: [(Double, Double, Double)] = [(-0.21, 0.62, 0.15), (0.21, 0.64, 0.15), (0.0, 0.62, 0.17), (-0.13, 0.78, 0.16), (0.13, 0.79, 0.155), (0, 0.87, 0.13)]
        let leafy = Self.phase(height, 0.45, 1)
        for (x, y, radius) in canopy {
            art.ellipse(Ink.leafShade, P(x * height, -y * height), radius * leafy, radius * leafy * 0.92)
        }
        for (x, y, radius) in canopy {
            art.ellipse(Ink.roseShade, P(x + 0.012, -y + 0.016), radius * bloom, radius * bloom * 0.92)
        }
        for (x, y, radius) in canopy {
            art.ellipse(Ink.rose, P(x - 0.012, -y - 0.012), radius * bloom * 0.9, radius * bloom * 0.82)
            art.ellipse(Ink.roseLight, P(x - 0.04, -y - 0.045), radius * bloom * 0.5, radius * bloom * 0.4)
        }
        for index in 0..<18 {
            let spot = canopy[index % canopy.count], angle = Double(index) * 2.4
            let centre = P(spot.0 + cos(angle) * spot.2 * 0.62, -spot.1 + sin(angle) * spot.2 * 0.55)
            for petal in 0..<5 {
                art.add(Self.petal(Ink.white, Ink.roseLight, width: 0.4), at: centre, scale: 0.027 * bloom, turn: Double(petal) * 2 * .pi / 5)
            }
        }
    }
}
