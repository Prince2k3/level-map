import CoreGraphics

/// The chunk scenes worked out for one update of the map.
///
/// The ground and road behind the chunks are redrawn whenever a chunk scrolls in or out, and each
/// redraw used to sample the road again for every chunk on screen. A cache made with the layout
/// and theme plan of one update is only shared by the views built from that same update, so it
/// never hands out a scene from an older layout, and needs no way to compare layouts.
@MainActor
final class ChunkSceneCache {
    private struct Key: Hashable {
        let index: Int
        let scenery: Bool
    }

    private let layout: ChunkLayout
    private let plan: ThemePlan
    private let crossSize: CGFloat
    private let sceneryMargin: CGFloat
    private let groundBefore: CGFloat
    private let groundAfter: CGFloat
    private var scenes: [Key: ChunkScene] = [:]

    /// - Parameters:
    ///   - groundBefore: How much ground the first chunk adds before the start of the road.
    ///   - groundAfter: How much ground the last chunk of a finite map adds after the end of the road.
    init(layout: ChunkLayout, plan: ThemePlan, crossSize: CGFloat, sceneryMargin: CGFloat = 0,
         groundBefore: CGFloat = 0, groundAfter: CGFloat = 0) {
        self.layout = layout
        self.sceneryMargin = sceneryMargin
        self.groundBefore = groundBefore
        self.groundAfter = groundAfter
        self.plan = plan
        self.crossSize = crossSize
    }

    /// The scene for the chunk at `index`, with or without its scattered decorations.
    func scene(forChunk index: Int, scenery: Bool) -> ChunkScene {
        let key = Key(index: index, scenery: scenery)
        if let scene = scenes[key] { return scene }
        // The scene without scenery is the one the ground is drawn from.
        let scene = ChunkScene(layout: layout, chunk: layout.chunk(index), plan: plan, crossSize: crossSize,
                               scenery: scenery, terrain: !scenery, sceneryMargin: sceneryMargin,
                               groundBefore: index == 0 ? groundBefore : 0,
                               groundAfter: index == (layout.chunkCount ?? 0) - 1 ? groundAfter : 0)
        scenes[key] = scene
        return scene
    }
}
