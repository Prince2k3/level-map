import SwiftUI

/// Rolling ground drawn as a contour map: lines of equal height winding over seeded hills, with
/// the ground levelled beside the road so the lines bend around it like a path cut into a hillside.
///
/// ```swift
/// LevelMapTheme(background: .terrain(TerrainStyle(ground: [.green.opacity(0.35)],
///                                                 lines: .green.opacity(0.5))))
/// ```
///
/// The hills are worked out from where they are on the map, not from the chunk they are drawn
/// in, so the lines meet across chunks and an endless map never repeats.
public struct TerrainStyle: Sendable {
    /// The ground under the lines: one colour, or several for a gradient across the map.
    public var ground: [Color]
    /// The colour of the contour lines.
    public var lineColor: Color
    public var lineWidth: CGFloat
    /// Every this many lines, one is drawn thicker, as printed maps mark every fifth contour.
    /// 0 draws them all alike.
    public var majorEvery: Int
    public var majorLineWidth: CGFloat
    /// The height between lines, as a fraction of the hills' full height. Smaller draws more lines.
    public var interval: Double
    /// About how wide a hill is, in points.
    public var scale: CGFloat
    /// How far from the road the hills take to rise from the level ground beside it, in points.
    /// 0 leaves the hills running under the road.
    public var roadFlattening: CGFloat
    /// Changes the hills. The same seed always gives the same terrain.
    public var seed: Int

    public init(
        ground: [Color],
        lines: Color,
        lineWidth: CGFloat = 1,
        majorEvery: Int = 5,
        majorLineWidth: CGFloat = 2,
        interval: Double = 0.07,
        scale: CGFloat = 260,
        roadFlattening: CGFloat = 50,
        seed: Int = 0
    ) {
        self.ground = ground
        self.lineColor = lines
        self.lineWidth = max(lineWidth, 0)
        self.majorEvery = max(majorEvery, 0)
        self.majorLineWidth = max(majorLineWidth, 0)
        self.interval = max(interval, 0.01)
        self.scale = max(scale, 20)
        self.roadFlattening = max(roadFlattening, 0)
        self.seed = seed
    }

    /// Pale green hills with darker green lines.
    public static let meadow = TerrainStyle(
        ground: [Color(red: 0.74, green: 0.84, blue: 0.62), Color(red: 0.68, green: 0.80, blue: 0.56)],
        lines: Color(red: 0.36, green: 0.52, blue: 0.30).opacity(0.45))

    /// Sandy hills with brown lines.
    public static let dunes = TerrainStyle(
        ground: [Color(red: 0.93, green: 0.84, blue: 0.66), Color(red: 0.90, green: 0.79, blue: 0.60)],
        lines: Color(red: 0.58, green: 0.42, blue: 0.26).opacity(0.4),
        interval: 0.06, scale: 320)
}
