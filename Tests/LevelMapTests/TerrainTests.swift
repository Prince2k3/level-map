import CoreGraphics
import Testing
@testable import LevelMap

@Suite struct TerrainTests {
    let style = TerrainStyle(ground: [.green], lines: .black, seed: 7)

    private func trace(_ style: TerrainStyle, origin: CGFloat, extent: CGFloat, road: [CGPoint] = [],
                       level: CGFloat = 0, flattening: CGFloat = 0) -> Contours {
        ContourTracer.contours(field: TerrainField(style), majorEvery: style.majorEvery, across: -40...440,
                               origin: origin, extent: extent, road: road, level: level, flattening: flattening)
    }

    @Test func sameSeedGivesTheSameLines() {
        let first = trace(style, origin: 0, extent: 600)
        #expect(!first.isEmpty)
        #expect(first == trace(style, origin: 0, extent: 600))
        var other = style
        other.seed = 8
        #expect(first != trace(other, origin: 0, extent: 600))
    }

    @Test func majorLinesAreSplitOut() {
        let contours = trace(style, origin: 0, extent: 2000)
        #expect(!contours.major.isEmpty)
        var plain = style
        plain.majorEvery = 0
        #expect(trace(plain, origin: 0, extent: 2000).major.isEmpty)
    }

    /// Where a line leaves one chunk it enters the next, at the same point, even deep into an
    /// endless map and when the seam falls inside a grid cell.
    @Test(arguments: [0.0, 5_000.0, 1_000_003.0])
    func linesMeetAcrossChunks(_ origin: Double) {
        let seam = CGFloat(origin) + 517
        let before = trace(style, origin: CGFloat(origin), extent: seam - CGFloat(origin))
        let after = trace(style, origin: seam, extent: 600)
        let leaving = ends(of: before, atY: seam - CGFloat(origin))
        let entering = ends(of: after, atY: 0)
        #expect(!leaving.isEmpty)
        #expect(leaving.count == entering.count)
        for (a, b) in zip(leaving, entering) {
            #expect(abs(a - b) < 0.01)
        }
    }

    @Test func linesStayInsideTheChunk() {
        let contours = trace(style, origin: 300, extent: 400)
        for point in contours.minor + contours.major {
            #expect(point.y >= 0 && point.y <= 400)
        }
    }

    @Test func noLineCrossesTheLevelledRoad() {
        let road = stride(from: -100.0, through: 700.0, by: 6.0).map { CGPoint(x: 200 + 60 * sin($0 / 90), y: $0) }
        let level: CGFloat = 24
        let contours = trace(style, origin: 0, extent: 600, road: road, level: level, flattening: 50)
        #expect(!contours.isEmpty)
        // Lines are traced on a grid, so one may cut a cell's corner into the band, never deeper.
        let allowed = level - ContourTracer.cell
        for point in contours.minor + contours.major {
            let nearest = road.map { hypot($0.x - point.x, $0.y - point.y) }.min() ?? .infinity
            #expect(nearest >= allowed)
        }
        // Without levelling, the hills run under the road.
        let unlevelled = trace(style, origin: 0, extent: 600)
        let crossing = (unlevelled.minor + unlevelled.major).contains { point in
            road.contains { hypot($0.x - point.x, $0.y - point.y) < allowed }
        }
        #expect(crossing)
    }

    @Test func onlyTheGroundSceneTracesTerrain() {
        let layout = ChunkLayout(road: LevelRoute.serpentine().resolved(width: 390, spacing: 110),
                                 dataCount: 40, chunkSize: 10)
        let plan = ThemePlan(base: LevelMapTheme(background: .terrain(style)), chapters: nil, transition: .cut)
        let ground = ChunkScene(layout: layout, chunk: layout.chunk(1), plan: plan, crossSize: 390,
                                scenery: false, terrain: true)
        #expect(ground.ground.first?.contours?.isEmpty == false)
        let sprites = ChunkScene(layout: layout, chunk: layout.chunk(1), plan: plan, crossSize: 390)
        #expect(sprites.ground.allSatisfy { $0.contours == nil })
    }

    /// Lines past the start of the road join the chunk's own lines where they meet.
    @Test func endGroundLinesMeetTheChunk() {
        let layout = ChunkLayout(road: LevelRoute.serpentine().resolved(width: 390, spacing: 110),
                                 dataCount: 40, chunkSize: 10)
        let plan = ThemePlan(base: LevelMapTheme(background: .terrain(style)), chapters: nil, transition: .cut)
        let scene = ChunkScene(layout: layout, chunk: layout.chunk(0), plan: plan, crossSize: 390,
                               scenery: false, terrain: true, groundBefore: 400)
        let end = try! #require(scene.ends.first?.contours)
        let ground = try! #require(scene.ground.first?.contours)
        #expect(!end.isEmpty)
        let leaving = ends(of: end, atY: 400)
        let entering = ends(of: ground, atY: 0)
        #expect(!leaving.isEmpty)
        #expect(leaving.count == entering.count)
        for (a, b) in zip(leaving, entering) {
            #expect(abs(a - b) < 0.01)
        }
    }

    @Test func otherGroundsTraceNothing() {
        let layout = ChunkLayout(road: LevelRoute.serpentine().resolved(width: 390, spacing: 110),
                                 dataCount: 40, chunkSize: 10)
        let plan = ThemePlan(base: LevelMapTheme(background: .color(.green)), chapters: nil, transition: .cut)
        let ground = ChunkScene(layout: layout, chunk: layout.chunk(0), plan: plan, crossSize: 390,
                                scenery: false, terrain: true)
        #expect(ground.ground.allSatisfy { $0.contours == nil })
    }

    /// The `x` of each end of a segment lying on `y`, sorted.
    private func ends(of contours: Contours, atY y: CGFloat) -> [CGFloat] {
        (contours.minor + contours.major).filter { abs($0.y - y) < 0.0001 }.map(\.x).sorted()
    }
}
