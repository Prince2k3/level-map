import CoreGraphics

/// Everything a chunk draws apart from its level nodes, worked out from the layout and theme plan.
/// Coordinates are route coordinates relative to the chunk's origin.
struct ChunkScene: Sendable {
    /// A stretch of road drawn in one chapter's style.
    struct RoadPiece: Sendable {
        let chapter: Int
        let distances: ClosedRange<CGFloat>
        let points: [CGPoint]

        /// How much of this piece (0...1, by length) is completed when the completed road ends at `distance`.
        func completedFraction(upTo distance: CGFloat) -> CGFloat {
            let length = distances.upperBound - distances.lowerBound
            guard length > 0 else { return distance >= distances.upperBound ? 1 : 0 }
            return min(max((distance - distances.lowerBound) / length, 0), 1)
        }
    }

    /// One chapter's ground. Every layer after the first fades in over the one before.
    struct GroundLayer: Sendable, Equatable {
        let chapter: Int
        /// Where the fade begins and ends along the scroll axis; `nil` for the bottom layer.
        let fade: ClosedRange<CGFloat>?
        /// The contour lines of a ``MapBackground/terrain(_:)`` ground, when traced.
        var contours: Contours? = nil
    }

    /// One chapter's decorations.
    struct DecorationGroup: Sendable {
        let chapter: Int
        let decorations: [PlacedDecoration]
    }

    /// Ground past an end of the road, in the content margins beyond the first or last chunk, so
    /// the outdoors carries on behind whatever covers that end of the map.
    struct EndGround: Sendable, Equatable {
        let chapter: Int
        /// Where it begins along the scroll axis, relative to the chunk's origin.
        let start: CGFloat
        let extent: CGFloat
        /// The contour lines of a ``MapBackground/terrain(_:)`` ground, relative to `start`.
        var contours: Contours? = nil
    }

    let road: [RoadPiece]
    let ground: [GroundLayer]
    let decorations: [DecorationGroup]
    let ends: [EndGround]

    /// - Parameters:
    ///   - overlap: How far each chunk's road reaches into its neighbours, so no seam shows.
    ///   - scenery: Whether to scatter decorations (the ground layer has no use for them).
    ///   - terrain: Whether to trace the contour lines of terrain ground (only the ground layer
    ///     draws them).
    ///   - sceneryMargin: How far past each side of the map to scatter decorations and trace
    ///     terrain too, for a tilted map whose far end shows more ground than its width.
    ///   - groundBefore: How much ground to add before the chunk's start, past the start of the road.
    ///   - groundAfter: How much ground to add after the chunk's end, past the end of the road.
    init(layout: ChunkLayout, chunk: ChunkLayout.Chunk, plan: ThemePlan, crossSize: CGFloat,
         overlap: CGFloat = 1, scenery: Bool = true, terrain: Bool = false, sceneryMargin: CGFloat = 0,
         groundBefore: CGFloat = 0, groundAfter: CGFloat = 0) {
        let first = chunk.levels.lowerBound

        // Road, split where chapters change.
        let start = max(chunk.distances.lowerBound - overlap, 0)
        let end = chunk.distances.upperBound + overlap
        let roadSpans = plan.spans(coveringDistances: start...end, near: first, in: layout)
        road = roadSpans.indices.map { index in
            let from = index == 0 ? start : roadSpans[index].startDistance
            let to = index + 1 < roadSpans.count ? roadSpans[index + 1].startDistance + 0.5 : end
            return RoadPiece(chapter: roadSpans[index].chapter, distances: from...max(from, to),
                             points: layout.roadPoints(from: from, to: to, origin: chunk.origin))
        }

        // Ground: the chapter in force just before the chunk, then each chapter fading in.
        let half = max(plan.transition.length, 0.5) / 2
        let groundSpans = plan.spans(coveringY: (chunk.origin - half)...(chunk.origin + chunk.extent + half),
                                     near: first, in: layout)
        // The road in this chunk and its neighbours (the road can run close to a chunk edge),
        // which decorations keep clear of and terrain is levelled beside.
        var nearbyRoad: [CGPoint]?
        func roadNearby() -> [CGPoint] {
            if let nearbyRoad { return nearbyRoad }
            let size = layout.chunkSize
            let reachStart = layout.boundaryDistance(beforeLevel: max(first - size, 0))
            let lastLevel = chunk.levels.upperBound + size
            let reachEnd = layout.boundaryDistance(beforeLevel: layout.levelCount.map { min(lastLevel, $0) } ?? lastLevel)
            let points = layout.roadPoints(from: reachStart, to: reachEnd, step: 6, origin: chunk.origin)
            nearbyRoad = points
            return points
        }

        func contours(chapter: Int, start: CGFloat, extent: CGFloat) -> Contours? {
            guard terrain, case let .terrain(style) = plan.theme(forChapter: chapter).background else { return nil }
            let road = plan.theme(forChapter: chapter).road
            let edge = road.width / 2 + (road.outline == nil ? 0 : road.outlineWidth)
            return ContourTracer.contours(
                field: TerrainField(style), majorEvery: style.majorEvery,
                across: -sceneryMargin...(crossSize + sceneryMargin),
                origin: chunk.origin + start, extent: extent,
                road: start == 0 ? roadNearby() : roadNearby().map { CGPoint(x: $0.x, y: $0.y - start) },
                level: edge + 8, flattening: style.roadFlattening)
        }

        let layers = groundSpans.enumerated().map { index, span in
            let center = span.startY - chunk.origin
            var layer = GroundLayer(chapter: span.chapter, fade: index == 0 ? nil : (center - half)...(center + half))
            layer.contours = contours(chapter: span.chapter, start: 0, extent: chunk.extent)
            return layer
        }
        ground = layers

        // Past the ends the chapter at that end of the chunk carries on.
        var reaches: [EndGround] = []
        if groundBefore > 0 {
            reaches.append(EndGround(chapter: layers.first?.chapter ?? 0, start: -groundBefore, extent: groundBefore))
        }
        if groundAfter > 0 {
            reaches.append(EndGround(chapter: layers.last?.chapter ?? 0, start: chunk.extent, extent: groundAfter))
        }
        let endGround = reaches.map { end in
            var end = end
            end.contours = contours(chapter: end.chapter, start: end.start, extent: end.extent)
            return end
        }
        ends = endGround

        guard scenery else {
            decorations = []
            return
        }

        // Decorations: scattered per chapter inside the chunk, clear of the road.
        let keepOutRoad = roadNearby()
        let zoneSpans = plan.spans(coveringY: chunk.origin...(chunk.origin + chunk.extent), near: first, in: layout)
        decorations = zoneSpans.indices.compactMap { index in
            let span = zoneSpans[index]
            let theme = plan.theme(forChapter: span.chapter)
            guard !theme.decorations.isEmpty else { return nil }
            let top = max(span.startY - chunk.origin, 0)
            let bottom = index + 1 < zoneSpans.count ? zoneSpans[index + 1].startY - chunk.origin : chunk.extent
            let area = CGRect(x: -sceneryMargin, y: top, width: crossSize + 2 * sceneryMargin, height: max(min(bottom, chunk.extent) - top, 0))
            let placed = Scenery.scatter(theme.decorations, density: theme.decorationDensity, in: area,
                                         avoiding: keepOutRoad, keepOut: theme.road.width / 2 + theme.roadClearance,
                                         seed: SeededRandom.seed(theme.seed, chunk.index, span.chapter))
            return DecorationGroup(chapter: span.chapter, decorations: placed)
        }
        .merging(endGround.enumerated().compactMap { index, end in
            let theme = plan.theme(forChapter: end.chapter)
            guard !theme.decorations.isEmpty else { return nil }
            let area = CGRect(x: -sceneryMargin, y: end.start, width: crossSize + 2 * sceneryMargin, height: end.extent)
            // Seeded apart from the chunk's own scatter, which stays as it was without the ends.
            let placed = Scenery.scatter(theme.decorations, density: theme.decorationDensity, in: area,
                                         avoiding: keepOutRoad, keepOut: theme.road.width / 2 + theme.roadClearance,
                                         seed: SeededRandom.seed(theme.seed, chunk.index, end.chapter, -1 - index))
            return DecorationGroup(chapter: end.chapter, decorations: placed)
        })
    }
}

private extension [ChunkScene.DecorationGroup] {
    /// Adds each group's decorations to the group of the same chapter, as views tell groups apart
    /// by chapter.
    func merging(_ others: [ChunkScene.DecorationGroup]) -> [ChunkScene.DecorationGroup] {
        var groups = self
        for other in others {
            if let index = groups.firstIndex(where: { $0.chapter == other.chapter }) {
                groups[index] = ChunkScene.DecorationGroup(chapter: other.chapter,
                                                           decorations: groups[index].decorations + other.decorations)
            } else {
                groups.append(other)
            }
        }
        return groups
    }
}
