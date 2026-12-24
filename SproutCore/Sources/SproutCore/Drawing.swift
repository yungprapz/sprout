import Foundation

/// A small vector picture made of filled and stroked paths. Keeping artwork as
/// data means every client draws the same garden, and it can be rendered
/// without a Mac. The y axis points down; a plant stands on (0, 0) and is
/// roughly one unit tall.
public struct Drawing: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public var x: Double, y: Double
        public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    }

    public enum Segment: Equatable, Sendable {
        case move(Point)
        case line(Point)
        case quad(Point, control: Point)
        case close
    }

    public struct Shape: Equatable, Sendable {
        public var segments: [Segment]
        public var color: UInt32
        /// `nil` fills the shape.
        public var strokeWidth: Double?
    }

    public private(set) var shapes: [Shape] = []

    public init() {}

    mutating func fill(_ color: UInt32, _ segments: [Segment]) {
        shapes.append(Shape(segments: segments, color: color, strokeWidth: nil))
    }

    mutating func stroke(_ color: UInt32, _ width: Double, _ segments: [Segment]) {
        guard width > 0 else { return }
        shapes.append(Shape(segments: segments, color: color, strokeWidth: width))
    }

    mutating func ellipse(_ color: UInt32, _ center: Point, _ rx: Double, _ ry: Double) {
        guard rx > 0, ry > 0 else { return }
        // Eight quadratic arcs are indistinguishable from an ellipse at any size used here.
        let steps = 8, step = 2 * Double.pi / Double(steps), reach = 1 / cos(step / 2)
        func at(_ angle: Double, _ scale: Double = 1) -> Point {
            Point(center.x + cos(angle) * rx * scale, center.y + sin(angle) * ry * scale)
        }
        var segments: [Segment] = [.move(at(0))]
        for index in 0..<steps {
            let start = Double(index) * step
            segments.append(.quad(at(start + step), control: at(start + step / 2, reach)))
        }
        fill(color, segments + [.close])
    }

    /// Adds another drawing, scaled, turned (radians, clockwise) and then moved.
    public mutating func add(_ other: Drawing, at origin: Point = Point(0, 0), scale: Double = 1, turn: Double = 0) {
        guard scale > 0 else { return }
        func map(_ p: Point) -> Point {
            Point(origin.x + scale * (p.x * cos(turn) - p.y * sin(turn)),
                  origin.y + scale * (p.x * sin(turn) + p.y * cos(turn)))
        }
        for shape in other.shapes {
            shapes.append(Shape(segments: shape.segments.map {
                switch $0 {
                case .move(let p): return .move(map(p))
                case .line(let p): return .line(map(p))
                case .quad(let p, let c): return .quad(map(p), control: map(c))
                case .close: return .close
                }
            }, color: shape.color, strokeWidth: shape.strokeWidth.map { $0 * scale }))
        }
    }
}
