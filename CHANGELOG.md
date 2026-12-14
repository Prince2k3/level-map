# Changelog

## 0.6.2 (2026-12-13)

### Changed

- The ground, its contour lines and its decorations carry on past both ends of a finite map,
  through the room left for the content margins, so a panel over the start or the goal sits on
  the outdoors rather than a plain background. The chunks' own lines and scenery are unchanged.

### Fixed

- A tilted map with no horizon no longer draws its `levelMapSky` behind the status bar, where
  it showed in the top corners beside the far edge of the ground.

## 0.6.1 (2026-12-13)

### Changed

- On a tilted map, nodes, decorations, marks, the avatar and `.aboveNodes` layers are drawn
  above the haze rather than under it, and fade with distance by their own opacity. Something
  standing at the horizon is no longer cut in half where the line crosses it.

### Fixed

- Only the ground is cut off at the horizon now, a point below the line and under solid haze,
  so no sliver of it shows against the sky.

## 0.6.0 (2026-12-13)

### Added

- `MapBackground.terrain(_:)` and `TerrainStyle` draw the ground as contour lines over seeded
  hills, levelled beside the road. `.meadow` and `.dunes` are ready to use. The lines meet across
  chunks and never repeat on an endless map.
- `Decoration.tree(_:color:trunk:size:weight:)` and `TreeStyle` draw stylised pines, round trees
  and bushes with a lit and a shaded side. Each tree leans and shades a little differently.
- `LevelMapLight` on `LevelMapPerspective` sets where light comes from. Shadows fall away from
  it, longer when it is low, and fade out once it sets. Trees are lit on the side facing it.
- `LevelMapHorizon` ends the tilted ground a few screens up the map, and
  `levelMapSky(_:)` draws a sky above it, given the horizon through `LevelMapSkyProxy`.
- `hazeColor` tints the haze at the far end of a tilted map. With a horizon, the haze is solid
  on the horizon line, so the ground dissolves into a sky whose lowest colour matches it.
- The demo app has an Outdoors look: contour terrain, a mixed wood, and a sun that crosses the
  sky with a time-of-day slider in 3D. `-hour 17.5` sets the starting time.

## 0.5.0 (2026-12-13)

### Added

- `levelMapPerspective(_:)` and `LevelMapPerspective`, for viewing a vertical map in 3D, leaning
  away toward the top of the screen. `.tilted(degrees:distance:haze:shadow:)` sets the lean, how
  strong the perspective is, a haze at the far end and how dark shadows are. Maps stay `.flat`
  unless you opt in, and horizontal maps ignore it.
- On a tilted map only the ground and the road tilt. Nodes, scenery, marks and the avatar stand
  upright where they meet the ground and get smaller farther off. Nodes, scenery and marks cast a
  soft shadow on the ground under them.
- `.belowRoad` and `.aboveRoad` layers lie on the tilted ground with the road.
- `levelMapStanding(anchor:castsShadow:)` stands a view in an `.aboveNodes` layer upright on the
  tilted ground, as the map's own nodes stand. It does nothing on a flat map.
- The demo app has a 3D switch and a `-perspective` launch argument. Its World map has friend
  and chest marks, and the Trail and Lessons samples stand their pennant and banners upright.

## 0.4.0 (2026-11-22)

### Breaking pre-release cleanup

- Node content uses a single `LevelMapNodeContext`; removed three-argument `node:` and
  four-argument `placedNode:` initializers, including their collection overloads.
- Removed `levelSpacing(_:)`; use `levelMapSpacing(_:)`.
- Removed the follow, recenter-trigger and focus-offset modifiers. Camera control uses
  `LevelMapCameraPosition` through `position:`; the built-in recenter button remains available.
- Maps without an external binding use an internal automatic camera with the same ownership
  rules. Manually scrolling stops tracking until recentered.
- Migrated the demo, editor, docs and tests to the canonical API; added a migration guide.

### Added and fixed

- Collection identity, context-based node content, bound camera framing and explicit RTL placement.
- Type-erased arrays use uniform slot identities instead of mixing model IDs and offsets,
  preventing collisions in heterogeneous data. Use explicit `id:` for stable model identity.
- Explicit caller animations survive `disablesAnimations`; disabled transactions prevent fallback
  insertion. Camera input includes accessibility paging and macOS 14 wheel observation.
- Content-margin documentation matches environment precedence. Very large negative geometry
  positions clamp safely to the road start rather than trapping during integer conversion.
- The camera eases to its new framing when the level count, content margins or spacing change,
  instead of jumping, so paging or extending a trail doesn't interrupt a progress glide.
- Minimum iOS version is 18; macOS 14 and visionOS 1 remain supported.

## 0.3.0 (2026-11-21)

### Added

- `levelMapRecenterButton(alignment:)` and `levelMapRecenterButton(alignment:_:)`, a "Back to
  you" button that appears while the avatar is off screen and the camera isn't following it.
- `levelMapContentMargins(_:_:)`, for panels that float over the map. The current level rests
  in the middle of what is left uncovered, and the avatar counts as off screen once it is under
  a panel.
- `levelMapMarks(_:at:placement:content:)` and `LevelMapMarkPlacement`, for views placed along
  the road that take touches, such as collectibles.
- A Lessons sample in the demo app: a course path in the style of language-learning apps, with no
  visible road, unit banners across the map and illustrations beside the path.
- The demo's `-clean` launch argument hides its controls, for screenshots.
- An examples gallery in the README.

### Changed

- The Trail demo uses `levelMapRecenterButton` in place of its own overlay.
- Faster updates while scrolling: distance checks against the road use an index, the avatar's
  visibility is worked out without redrawing the layers, and chunk scenes are reused within an
  update instead of being rebuilt for every visible chunk.

### Fixed

- When following stops, the zoom out and the scroll back to the avatar run as one animation
  instead of two that pull against each other.
- With content margins set, a level near either end of the map can scroll clear of the panel
  covering that edge, as `contentMargins` lets a list do.

## 0.2.0 (2026-11-18)

### Added

- `levelMapLayer(_:content:)`, which draws your own views under the road, over it or over the
  nodes. The closure gets a `LevelMapGeometry` with `point(atLevel:)`, `heading(atLevel:)`,
  `roadPath(from:to:)`, `distanceToRoad(from:)` and `placement(ofLevel:)`.
- A `LevelMap` init whose node closure also gets a `LevelPlacement`: how far across the map the
  level is, which side it is on, and the road's heading.
- `RoadStyle` options: `lineCap`, `dash`, `completedWidth` and `completedGlow`, and the
  `.dotted(_:completed:dotSize:gap:completedWidth:glow:)` preset.
- `levelMapFollowsAvatar(_:zoom:anchor:scalesMarkers:)`, a camera that zooms in on the avatar
  and follows it, and `EnvironmentValues.levelMapZoom`.
- `onLevelMapAvatarVisibilityChange(_:)`, `levelMapRecenter(on:)` and `levelMapFocusOffset(_:)`.
- A "Layers, placement and the camera" DocC article.
- A Trail sample in the demo app that uses all of these. It runs bottom-up and follows the walker as it climbs.

### Fixed

- Scrolling to a level deep in an endless map no longer stalls for seconds while every earlier
  chunk is built. This was the freeze and snap seen each time a walk arrived at a level.
- While the avatar walks, the map glides along with it instead of waiting and catching up on
  arrival. It only does this while the avatar is on screen, so a player who has scrolled away
  isn't pulled back.
- Deep in long maps, `onLevelMapAvatarVisibilityChange(_:)` reported the avatar as off screen
  while it was in view.
- A walk no longer pauses on arriving at a level: each step moves at the same pace, and the
  camera aims at how far the avatar has walked rather than the level it is heading to.
- A finite map is exactly as long as its road, so it no longer scrolls on past its last level.
- While the camera follows the avatar, the magnified map no longer takes touches meant for the
  views around it. In the Trail demo, this made Stop and every other control stop working
  during a walk.
- Layers are given a steady size, so an `Equatable` layer isn't redrawn on every frame while
  the map glides.
- In the demo, the walker sits on the road instead of floating above it, and the Trail sample is
  endless. Its terrain is drawn with paths, so it covers every chunk that pages in.

## 0.1.0 (2026-11-17)

The first release.

### LevelMap

- `LevelMap`, a scrolling level map for any data source: arrays, ranges, `EndlessLevels` or your
  own `LevelMapDataSource`. It works vertically or horizontally, from either end.
- `LevelRoute`, a result builder with these segments:
  - `Start`
  - `Straight`
  - `Serpentine`
  - `Zigzag`
  - `Detour`
  - `Spline`
  - `Polyline`
  - `Repeat`
  - your own `RouteSegment` types
- Ready-made routes: `.serpentine`, `.zigzag`, `.straight`, `.spline` and `.points`.
- `ResolvedRoute`, which measures a route and finds level positions without drawing it.
- The map is built in chunks only as they come into view, and endless maps page.
- `LevelMapTheme`:
  - backgrounds;
  - `RoadStyle`, with an outline, a centre line and an optional shader;
  - seeded `Decoration` scenery that stays clear of the road;
  - a new theme every chapter, with transitions.
- Progress: `LevelState`, a completed road that grows, an avatar that walks, and
  `levelMapUnlockAnimation`. Reduce Motion is respected.
- `levelMapProgress(toNext:)`, which places the avatar and the completed road part of the way to
  the next level, and `ResolvedRoute.distance(ofLevel:progress:)`.
- VoiceOver: nodes are read in road order with their state, and there is a "Current level" rotor.
- `RouteJSON`, a Codable form of built-in routes.
- DocC guides:
  - Quick start
  - Designing routes
  - Themes and decorations
  - Endless maps and paging

### Fixes found by the UI tests

- On arriving at a level while walking, the avatar is placed from the progress it held rather
  than the new level's progress, so it can't briefly run back along the leg it just walked. This
  is defensive: the demo's walk didn't reproduce the back-run.
- The road is drawn in one layer behind every chunk's levels. Each chunk used to draw its own
  road, so a later chunk's road could cover the last levels of the chunk before it. This was
  most visible when a walk arrived at a level and the chunks redrew.
- `levelMapEdgeInset(_:)` sets how close levels may come to the map's edges. It is
  `RouteContext.edgeInset` and `resolved(width:spacing:edgeInset:)` in the route API, and
  defaults to half the spacing. Routes that stray inside it are scaled in across the map. The
  first and last levels get at least that margin along the scroll axis too, so the start node no
  longer clips at the edge.

### LevelMapEditor

- `LevelMapEditor`, a debug view for designing a route on a live map. You can drag handles, edit
  segments, set the look and chapters, and export to Swift or JSON.
