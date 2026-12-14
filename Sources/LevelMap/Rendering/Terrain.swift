import CoreGraphics
import Foundation

/// The contour lines over one stretch of terrain, as line segments.
struct Contours: Sendable, Equatable {
    /// Segments as pairs of points: each even index starts one, the point after it ends it.
    var minor: [CGPoint] = []
    /// The thicker lines, as ``minor``.
    var major: [CGPoint] = []

    var isEmpty: Bool { minor.isEmpty && major.isEmpty }
}

/// The hills of a ``TerrainStyle``: a height at every point of the map, from about 0 to 1.
struct TerrainField: Sendable {
    let interval: Double
    let scale: CGFloat
    let seed: UInt64

    init(_ style: TerrainStyle) {
        interval = style.interval
        scale = style.scale
        seed = UInt64(bitPattern: Int64(style.seed))
    }

    /// The height the road is levelled to: halfway between two lines, so no line runs along it.
    var levelHeight: Double { ((0.5 / interval).rounded(.down) + 0.5) * interval }

    /// The height at a point in map coordinates, before any levelling for the road.
    func height(x: CGFloat, y: CGFloat) -> Double {
        let u = Double(x / scale), v = Double(y / scale)
        var total = 0.0, amplitude = 1.0, frequency = 1.0, weight = 0.0
        for octave in 0..<3 {
            total += amplitude * noise(u * frequency, v * frequency, octave: octave)
            weight += amplitude
            amplitude *= 0.5
            frequency *= 2
        }
        // Summed octaves bunch around the middle; spread them back out toward 0...1.
        return 0.5 + (total / weight - 0.5) * 1.8
    }

    /// Smoothly interpolated value noise, from 0 to 1.
    private func noise(_ x: Double, _ y: Double, octave: Int) -> Double {
        let x0 = x.rounded(.down), y0 = y.rounded(.down)
        let i = Int(x0), j = Int(y0)
        let fx = x - x0, fy = y - y0
        let sx = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
        let sy = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
        let a = lattice(i, j, octave), b = lattice(i + 1, j, octave)
        let c = lattice(i, j + 1, octave), d = lattice(i + 1, j + 1, octave)
        let top = a + (b - a) * sx
        let bottom = c + (d - c) * sx
        return top + (bottom - top) * sy
    }

    private func lattice(_ i: Int, _ j: Int, _ octave: Int) -> Double {
        var z = seed &+ UInt64(bitPattern: Int64(i)) &* 0x9E37_79B9_7F4A_7C15
            &+ UInt64(bitPattern: Int64(j)) &* 0xD1B5_4A32_D192_ED03
            &+ UInt64(octave) &* 0x8CB9_2BA7_2F3D_8DD7
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }
}

enum ContourTracer {
    /// The grid the heights are sampled on, in points. Fine enough for smooth lines at the
    /// default hill size, coarse enough to trace a chunk in a millisecond or two.
    static let cell: CGFloat = 12

    /// Traces the contour lines over a chunk.
    ///
    /// The grid is laid on the whole map, not the chunk, and every segment is cut at the chunk's
    /// ends, so a line leaving one chunk meets the same line entering the next.
    ///
    /// - Parameters:
    ///   - field: The hills.
    ///   - majorEvery: Which lines are drawn thicker, as in ``TerrainStyle/majorEvery``.
    ///   - across: The span across the map to cover, in route coordinates.
    ///   - origin: Where the chunk starts along the scroll axis.
    ///   - extent: The chunk's size along the scroll axis.
    ///   - road: The road near the chunk, with `y` measured from `origin`.
    ///   - level: How far either side of the road's middle the ground is level.
    ///   - flattening: How far beyond that the hills take to rise again; 0 for no levelling.
    static func contours(field: TerrainField, majorEvery: Int, across: ClosedRange<CGFloat>,
                         origin: CGFloat, extent: CGFloat, road: [CGPoint], level: CGFloat,
                         flattening: CGFloat) -> Contours {
        guard extent > 0 else { return Contours() }
        let firstColumn = Int((across.lowerBound / cell).rounded(.down))
        let lastColumn = Int((across.upperBound / cell).rounded(.up))
        let firstRow = Int((origin / cell).rounded(.down))
        let lastRow = Int(((origin + extent) / cell).rounded(.up))
        let columns = lastColumn - firstColumn + 1
        let rows = lastRow - firstRow + 1
        guard columns > 1, rows > 1 else { return Contours() }

        let levelling = RoadLevelling(road: road, level: level, flattening: flattening)
        let flat = field.levelHeight
        var heights = [Double](repeating: 0, count: columns * rows)
        for row in 0..<rows {
            let y = CGFloat(firstRow + row) * cell
            for column in 0..<columns {
                let x = CGFloat(firstColumn + column) * cell
                let raw = field.height(x: x, y: y)
                let rise = levelling.rise(at: CGPoint(x: x, y: y - origin))
                heights[row * columns + column] = flat + (raw - flat) * rise
            }
        }

        var contours = Contours()
        let interval = field.interval
        func add(_ a: CGPoint, _ b: CGPoint, line: Int) {
            guard let (a, b) = clip(a, b, to: 0...extent) else { return }
            if majorEvery > 0, line % majorEvery == 0 {
                contours.major.append(a)
                contours.major.append(b)
            } else {
                contours.minor.append(a)
                contours.minor.append(b)
            }
        }

        for row in 0..<(rows - 1) {
            let top = CGFloat(firstRow + row) * cell - origin
            let bottom = top + cell
            for column in 0..<(columns - 1) {
                let left = CGFloat(firstColumn + column) * cell
                let right = left + cell
                let a = heights[row * columns + column]
                let b = heights[row * columns + column + 1]
                let c = heights[(row + 1) * columns + column + 1]
                let d = heights[(row + 1) * columns + column]
                let low = min(a, b, c, d), high = max(a, b, c, d)
                let firstLine = Int((low / interval).rounded(.up))
                let lastLine = Int((high / interval).rounded(.down))
                guard firstLine <= lastLine else { continue }
                for line in firstLine...lastLine {
                    let height = Double(line) * interval
                    func cross(_ h1: Double, _ h2: Double) -> CGFloat {
                        h2 == h1 ? 0.5 : CGFloat((height - h1) / (h2 - h1))
                    }
                    let topEdge = CGPoint(x: left + cell * cross(a, b), y: top)
                    let rightEdge = CGPoint(x: right, y: top + cell * cross(b, c))
                    let bottomEdge = CGPoint(x: left + cell * cross(d, c), y: bottom)
                    let leftEdge = CGPoint(x: left, y: top + cell * cross(a, d))
                    let index = (a > height ? 8 : 0) | (b > height ? 4 : 0) | (c > height ? 2 : 0) | (d > height ? 1 : 0)
                    switch index {
                    case 1, 14: add(leftEdge, bottomEdge, line: line)
                    case 2, 13: add(bottomEdge, rightEdge, line: line)
                    case 3, 12: add(leftEdge, rightEdge, line: line)
                    case 4, 11: add(topEdge, rightEdge, line: line)
                    case 6, 9: add(topEdge, bottomEdge, line: line)
                    case 7, 8: add(leftEdge, topEdge, line: line)
                    case 5, 10:
                        // A saddle: the middle of the cell decides which corners join.
                        let middleAbove = (a + b + c + d) / 4 > height
                        if (index == 5) == middleAbove {
                            add(leftEdge, topEdge, line: line)
                            add(rightEdge, bottomEdge, line: line)
                        } else {
                            add(topEdge, rightEdge, line: line)
                            add(leftEdge, bottomEdge, line: line)
                        }
                    default: break
                    }
                }
            }
        }
        return contours
    }

    /// The part of a segment between two values of `y`, or `nil` when none of it is.
    static func clip(_ a: CGPoint, _ b: CGPoint, to range: ClosedRange<CGFloat>) -> (CGPoint, CGPoint)? {
        if a.y < range.lowerBound, b.y < range.lowerBound { return nil }
        if a.y > range.upperBound, b.y > range.upperBound { return nil }
        func at(_ y: CGFloat) -> CGPoint {
            let t = (y - a.y) / (b.y - a.y)
            return CGPoint(x: a.x + (b.x - a.x) * t, y: y)
        }
        var start = a, end = b
        if start.y < range.lowerBound { start = at(range.lowerBound) }
        if start.y > range.upperBound { start = at(range.upperBound) }
        if end.y < range.lowerBound { end = at(range.lowerBound) }
        if end.y > range.upperBound { end = at(range.upperBound) }
        return (start, end)
    }
}

/// How much of the hills' height to keep at each point: none beside the road, all of it once
/// clear of it.
private struct RoadLevelling {
    private let level: CGFloat
    private let flattening: CGFloat
    private let bucket: CGFloat
    private let buckets: [Int64: [CGPoint]]

    init(road: [CGPoint], level: CGFloat, flattening: CGFloat) {
        self.level = level
        self.flattening = flattening
        bucket = max(level + flattening, 1)
        var buckets: [Int64: [CGPoint]] = [:]
        if flattening > 0 {
            for point in road {
                buckets[Self.key(point, size: bucket), default: []].append(point)
            }
        }
        self.buckets = buckets
    }

    /// 0 on level ground, rising smoothly to 1 where the hills are left alone.
    func rise(at point: CGPoint) -> Double {
        guard flattening > 0 else { return 1 }
        let column = Int64((point.x / bucket).rounded(.down))
        let row = Int64((point.y / bucket).rounded(.down))
        var nearest = CGFloat.infinity
        for dx in -1...1 {
            for dy in -1...1 {
                guard let points = buckets[Self.key(column: column + Int64(dx), row: row + Int64(dy))] else { continue }
                for road in points {
                    let x = road.x - point.x, y = road.y - point.y
                    nearest = min(nearest, x * x + y * y)
                }
            }
        }
        guard nearest.isFinite else { return 1 }
        let t = Double(min(max((nearest.squareRoot() - level) / flattening, 0), 1))
        return t * t * (3 - 2 * t)
    }

    private static func key(_ point: CGPoint, size: CGFloat) -> Int64 {
        key(column: Int64((point.x / size).rounded(.down)), row: Int64((point.y / size).rounded(.down)))
    }

    private static func key(column: Int64, row: Int64) -> Int64 {
        (column & 0xFFFF_FFFF) << 32 | (row & 0xFFFF_FFFF)
    }
}
