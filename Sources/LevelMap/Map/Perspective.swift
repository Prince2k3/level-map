import SwiftUI

/// How a vertical ``LevelMap`` is viewed: flat from above, or tilted away like a board seen from
/// across the table, with its nodes, scenery and avatar standing upright on it.
///
/// ```swift
/// LevelMap(levels, route: .serpentine(), startsAtEnd: true, current: reached) { context in
///     LevelNode(number: context.index + 1, state: context.state)
/// }
/// .levelMapPerspective(.tilted(degrees: 45))
/// ```
///
/// Only vertical maps tilt; horizontal maps ignore the perspective.
public struct LevelMapPerspective: Sendable, Equatable {
    /// How far the far end of the map leans away, in degrees: 0 is flat, 90 would be edge on.
    public var tilt: Double
    /// How far the eye is from the map, as a multiple of the map's height. Nearer exaggerates
    /// the perspective; farther flattens it.
    public var distance: Double
    /// How strongly the far end of the map fades into a haze, from 0 (none) to 1.
    public var haze: Double
    /// How dark the soft shadow each node, piece of scenery and mark casts on the ground is,
    /// from 0 (none) to 1.
    public var shadow: Double

    public init(tilt: Double, distance: Double = 1.5, haze: Double = 0.35, shadow: Double = 0.3) {
        self.tilt = tilt
        self.distance = distance
        self.haze = haze
        self.shadow = shadow
    }

    /// Seen from straight above.
    public static let flat = LevelMapPerspective(tilt: 0)

    /// Tilted away by `degrees`, with the eye `distance` map heights away.
    public static func tilted(degrees: Double = 45, distance: Double = 1.5, haze: Double = 0.35,
                              shadow: Double = 0.3) -> Self {
        LevelMapPerspective(tilt: degrees, distance: distance, haze: haze, shadow: shadow)
    }
}

extension EnvironmentValues {
    @Entry var levelMapPerspective: LevelMapPerspective = .flat
    /// The tilted ground the map's sprites stand on, while one is shown.
    @Entry var levelMapPlane: PlaneProjection? = nil
}

extension View {
    /// Views a vertical map in perspective, tilted away toward the top of the screen, with nodes,
    /// scenery and the avatar standing upright on the ground. Defaults to ``LevelMapPerspective/flat``.
    public func levelMapPerspective(_ perspective: LevelMapPerspective) -> some View {
        environment(\.levelMapPerspective, perspective)
    }

    /// Stands a view drawn in a ``LevelMapLayerPlacement/aboveNodes`` layer upright on a tilted
    /// map, as the map's own nodes and scenery do: moved to where the ground puts it, drawn
    /// smaller the farther off it is, and casting a shadow. On a flat map it does nothing.
    ///
    /// Apply it to the view itself, before positioning it:
    ///
    /// ```swift
    /// .levelMapLayer(.aboveNodes) { map in
    ///     if let point = map.point(atLevel: 12) {
    ///         GoalFlag()
    ///             .levelMapStanding(anchor: .bottom)
    ///             .position(point)
    ///     }
    /// }
    /// ```
    /// - Parameters:
    ///   - anchor: The point of the view that rests on the ground: `.bottom` for something
    ///     standing on a base, `.center` for a marker centred on its spot, as level nodes are.
    ///   - castsShadow: Whether the view casts a shadow on the ground.
    public func levelMapStanding(anchor: UnitPoint = .bottom, castsShadow: Bool = true) -> some View {
        modifier(LevelMapStanding(anchor: anchor, castsShadow: castsShadow))
    }
}

private struct LevelMapStanding: ViewModifier {
    @Environment(\.levelMapPlane) private var plane
    let anchor: UnitPoint
    let castsShadow: Bool

    func body(content: Content) -> some View {
        // A layer is mirrored back the right way up, so its views never run up the plane.
        content.modifier(StandOnPlane(plane: plane, flipY: false, anchor: anchor,
                                      shadow: castsShadow ? ContactShadow() : nil))
    }
}

/// The ground of a tilted map: a plane, `size` points, hinged at its bottom edge and leaned back,
/// seen by an eye level with the middle of the screen.
///
/// The plane is the scroll view itself, made taller than the screen (so chunks load out to the
/// horizon) and wider by `sideMargin` each side (so the ground still fills the screen where the
/// far end narrows). Its bottom edge sits on the bottom of the screen, where it is drawn at full
/// size.
///
/// Points are in the plane's own coordinates, `y` down, before the tilt. The transform maps them
/// to where they are drawn, still in the plane's frame; ``screenPoint(fromPlane:)`` goes on to
/// the map's frame.
struct PlaneProjection: Equatable, Sendable {
    /// The size of the plane.
    let size: CGSize
    /// The height of the map on screen.
    let screenHeight: CGFloat
    /// How much wider the plane is than the map on each side.
    let sideMargin: CGFloat
    let haze: Double
    /// How dark the shadows sprites cast on the ground are.
    let shadow: Double
    let transform: ProjectionTransform
    let inverse: ProjectionTransform
    private let eyeDistance: CGFloat
    private let sine: CGFloat
    private let cosine: CGFloat

    /// The coordinate space of the untilted plane, in which sprites measure where they stand.
    static let space = "LevelMapPlane"

    init?(_ perspective: LevelMapPerspective, screen: CGSize) {
        let tilt = min(max(perspective.tilt, 0), 80) * .pi / 180
        guard tilt > 0.001, screen.width > 0, screen.height > 0 else { return nil }
        let h = screen.height
        let s = sin(tilt), c = cos(tilt)
        let d = max(perspective.distance, 0.5) * h

        // How far back from the bottom edge the ground reaches the top of the screen. Leaned so
        // far that the horizon shows, the ground stops at a few screens and the sky shows above.
        let reach = c * d - h * s / 2 > 0 ? h * d / (c * d - h * s / 2) : .infinity
        let visible = min(reach, 4 * h)
        // A little more, so chunks are built before they come into view.
        let height = (min(reach * 1.08, 4 * h)).rounded(.up)
        // At the top of the screen the ground is drawn smaller, so it is made wider to still
        // reach both sides.
        let topScale = d / (d + visible * s)
        let margin = (screen.width * (1 / topScale - 1) / 2).rounded(.up)
        let width = screen.width + 2 * margin

        // The eye is centred on the map: across the plane, and at the middle of the screen.
        let cx = width / 2
        let cy = height - h / 2
        var m = ProjectionTransform()
        m.m11 = d
        m.m21 = -cx * s
        m.m31 = cx * height * s
        m.m12 = 0
        m.m22 = d * c - cy * s
        m.m32 = cy * height * s + d * height * (1 - c)
        m.m13 = 0
        m.m23 = -s
        m.m33 = d + height * s

        size = CGSize(width: width, height: height)
        screenHeight = h
        sideMargin = margin
        haze = min(max(perspective.haze, 0), 1)
        shadow = min(max(perspective.shadow, 0), 1)
        transform = m.normalized
        inverse = m.inverted().normalized
        eyeDistance = d
        sine = s
        cosine = c
    }

    /// Where a point of the plane is drawn, in the plane's frame.
    func project(_ point: CGPoint) -> CGPoint { point.applying(transform) }

    /// How much smaller than full size something standing at `y` on the plane is drawn.
    func depthScale(atY y: CGFloat) -> CGFloat {
        eyeDistance / (eyeDistance + max(size.height - y, -eyeDistance / 2 / max(sine, 0.01)) * sine)
    }

    /// How tall a point of ground at `y` is drawn, down the middle of the map: shorter than it is
    /// wide, the more so the more the plane leans.
    func groundHeightScale(atY y: CGFloat) -> CGFloat {
        let x = size.width / 2
        return max(project(CGPoint(x: x, y: y + 0.5)).y - project(CGPoint(x: x, y: y - 0.5)).y, 0)
    }

    /// Where a point of the plane is drawn, in the map's frame.
    func screenPoint(fromPlane point: CGPoint) -> CGPoint {
        let drawn = project(point)
        return CGPoint(x: drawn.x - sideMargin, y: drawn.y - (size.height - screenHeight))
    }

    /// The point of the plane drawn at `point` in the map's frame.
    func planePoint(fromScreen point: CGPoint) -> CGPoint {
        CGPoint(x: point.x + sideMargin, y: point.y + size.height - screenHeight).applying(inverse)
    }

    /// The plane `y`, down the middle of the map, drawn at `y` on screen.
    func planeY(forScreenY y: CGFloat) -> CGFloat {
        planePoint(fromScreen: CGPoint(x: size.width / 2 - sideMargin, y: y)).y
    }

    /// The screen `y` at which the middle of the map at plane `y` is drawn.
    func screenY(forPlaneY y: CGFloat) -> CGFloat {
        screenPoint(fromPlane: CGPoint(x: size.width / 2, y: y)).y
    }

    /// The plane length to leave before the far end of the map so that, with the far end drawn
    /// at the top of the screen, a margin of `screenMargin` is left above it and the first `room`
    /// points of the map are drawn as tall as something standing there.
    func farMargin(screenMargin: CGFloat, room: CGFloat) -> CGFloat {
        let floor = max(planeY(forScreenY: screenMargin), 0)
        guard room > 0 else { return floor }
        // Below the far end, the ground drawn over `room` grows faster than what stands on it,
        // so the first plane `y` with room enough is found by halving.
        func fits(_ y: CGFloat) -> Bool { screenY(forPlaneY: y) >= screenMargin + room * depthScale(atY: y) }
        var low = floor + room, high = size.height
        guard !fits(low) else { return floor }
        guard fits(high) else { return max(high - room, floor) }
        for _ in 0..<40 {
            let mid = (low + high) / 2
            if fits(mid) { high = mid } else { low = mid }
        }
        return high - room
    }

    /// The transform, in a view's own coordinates, that maps it onto itself in its own frame.
    private func local(frame: CGRect, size: CGSize, flipY: Bool) -> ProjectionTransform {
        var local = ProjectionTransform()
        local.m11 = frame.width / size.width
        local.m22 = (flipY ? -1 : 1) * frame.height / size.height
        local.m31 = frame.minX
        local.m32 = flipY ? frame.maxY : frame.minY
        return local
    }

    /// How to lay a flat view, the ground or the road, on the tilted plane, so that each of its
    /// points is drawn where ``project(_:)`` puts it.
    ///
    /// This is a 3D rotation rather than a projection transform: a visual effect drops the
    /// perspective of a projection transform, but not of a 3D rotation. A rotation puts the eye
    /// over the hinge, where the plane's eye is half a screen above it; the same picture comes
    /// from rotating about the hinge with the eye at the same distance, then stretching the
    /// result up from the hinge.
    ///
    /// - Parameters:
    ///   - frame: The view's frame in the plane's ``space``.
    ///   - size: The view's size in its own coordinates.
    ///   - flipY: Whether the view's own coordinates run up the plane (a mirrored map).
    func tilt(frame: CGRect, size: CGSize, flipY: Bool) -> PlaneLean {
        guard size.width > 0, size.height > 0, frame.width > 0, frame.height > 0,
              frame.minY.isFinite, frame.maxY.isFinite else { return .none }
        // Ground that runs on below the screen toward the eye is drawn fine, but a view lying
        // wholly that far down is never on screen, and isn't drawn.
        guard eyeDistance + (self.size.height - frame.minY) * sine > eyeDistance / 4 else { return .hidden }
        // The hinge, under the eye, in the view's own coordinates.
        let hingeX = (self.size.width / 2 - frame.minX) * size.width / frame.width
        let hingeY = (flipY ? frame.maxY - self.size.height : self.size.height - frame.minY) * size.height / frame.height
        let eyeAboveHinge = screenHeight / 2
        return PlaneLean(angle: .radians(Double(flipY ? -1 : 1) * asin(Double(sine))),
                         anchor: UnitPoint(x: hingeX / size.width, y: hingeY / size.height),
                         perspective: max(size.width, size.height) / eyeDistance,
                         stretch: 1 + eyeAboveHinge * sine / (eyeDistance * cosine),
                         isHidden: false)
    }

    /// The transform that stands a sprite upright on the tilted plane: moved to where the plane
    /// draws the point it stands on, and drawn smaller the farther away that is, but still
    /// facing the screen.
    ///
    /// - Parameters:
    ///   - frame: The sprite's frame in the plane's ``space``.
    ///   - size: The sprite's size in its own coordinates.
    ///   - flipY: Whether the sprite's own coordinates run up the plane (a mirrored map).
    ///   - anchor: The point of the sprite, as it appears on screen, that stays on the ground.
    func standing(frame: CGRect, size: CGSize, flipY: Bool, anchor: UnitPoint) -> ProjectionTransform {
        guard size.width > 0, size.height > 0, frame.width > 0, frame.height > 0,
              frame.minY.isFinite, frame.maxY.isFinite else { return ProjectionTransform() }
        let foot = CGPoint(x: frame.minX + anchor.x * frame.width, y: frame.minY + anchor.y * frame.height)
        guard eyeDistance + (self.size.height - foot.y) * sine > eyeDistance / 4 else { return Self.hidden }
        let scale = depthScale(atY: foot.y)
        let drawn = project(foot)
        var upright = ProjectionTransform()
        upright.m11 = scale
        upright.m22 = scale
        upright.m31 = drawn.x - scale * foot.x
        upright.m32 = drawn.y - scale * foot.y
        let local = local(frame: frame, size: size, flipY: flipY)
        return local.concatenating(upright).concatenating(local.inverted())
    }

    /// The transform that lays a sprite's shadow on the ground under it: a view centred on the
    /// sprite's frame, moved so its centre is `drop` points (at full size) below where the sprite
    /// meets the ground, and flattened as the ground there is.
    ///
    /// - Parameters:
    ///   - frame: The sprite's frame in the plane's ``space``.
    ///   - size: The shadow's size in its own coordinates.
    ///   - flipY: Whether the shadow's own coordinates run up the plane (a mirrored map).
    ///   - anchor: The point of the sprite, as it appears on screen, that stays on the ground.
    ///   - drop: How far below that point the sprite's foot is drawn, at full size.
    func lying(frame: CGRect, size: CGSize, flipY: Bool, anchor: UnitPoint, drop: CGFloat) -> ProjectionTransform {
        guard size.width > 0, size.height > 0, frame.width > 0, frame.height > 0,
              frame.minY.isFinite, frame.maxY.isFinite else { return ProjectionTransform() }
        let foot = CGPoint(x: frame.minX + anchor.x * frame.width, y: frame.minY + anchor.y * frame.height)
        guard eyeDistance + (self.size.height - foot.y) * sine > eyeDistance / 4 else { return Self.hidden }
        let scale = depthScale(atY: foot.y)
        let height = groundHeightScale(atY: foot.y)
        let drawn = project(foot)
        var flat = ProjectionTransform()
        flat.m11 = scale
        flat.m22 = height
        flat.m31 = drawn.x - scale * frame.midX
        flat.m32 = drawn.y + drop * scale - height * frame.midY
        let local = local(frame: frame, size: size, flipY: flipY)
        return local.concatenating(flat).concatenating(local.inverted())
    }

    private static let hidden = ProjectionTransform(CGAffineTransform(scaleX: 0.0001, y: 0.0001))
}

/// A tilt onto the plane, as a 3D rotation about the hinge and a stretch up from it.
struct PlaneLean: Equatable, Sendable {
    var angle: Angle
    var anchor: UnitPoint
    var perspective: CGFloat
    var stretch: CGFloat
    var isHidden: Bool

    static let none = PlaneLean(angle: .zero, anchor: .center, perspective: 1, stretch: 1, isHidden: false)
    static let hidden = PlaneLean(angle: .zero, anchor: .center, perspective: 1, stretch: 1, isHidden: true)
}

extension VisualEffect {
    func planeTilt(_ tilt: PlaneLean) -> some VisualEffect {
        rotation3DEffect(tilt.angle, axis: (x: 1, y: 0, z: 0), anchor: tilt.anchor, perspective: tilt.perspective)
            .scaleEffect(x: tilt.isHidden ? 0.0001 : 1, y: tilt.isHidden ? 0.0001 : tilt.stretch, anchor: tilt.anchor)
    }
}

extension ProjectionTransform {
    /// The same transform, scaled so its last entry is ±1. Scaling by a positive number keeps
    /// the sign of w, which points in front of the eye need.
    var normalized: ProjectionTransform {
        let k = abs(m33)
        guard k > 0, k.isFinite else { return self }
        var t = self
        t.m11 /= k; t.m12 /= k; t.m13 /= k
        t.m21 /= k; t.m22 /= k; t.m23 /= k
        t.m31 /= k; t.m32 /= k; t.m33 /= k
        return t
    }
}

/// The soft shadow a sprite standing on a tilted map casts on the ground under it.
struct ContactShadow: Equatable, Sendable {
    /// The shadow's width, as a fraction of the sprite's shorter side.
    var width: CGFloat = 0.9
    /// How much the sprite is drawn scaled, so the shadow matches what is seen.
    var scale: CGFloat = 1
}

/// Stands a sprite on the map upright, where the tilted ground puts it, when the map is tilted,
/// with a shadow under it on the ground.
struct StandOnPlane: ViewModifier {
    let plane: PlaneProjection?
    let flipY: Bool
    let anchor: UnitPoint
    var shadow: ContactShadow? = nil

    func body(content: Content) -> some View {
        if let plane {
            content
                .visualEffect { [flipY, anchor] effect, proxy in
                    effect.transformEffect(plane.standing(frame: proxy.frame(in: .named(PlaneProjection.space)),
                                                          size: proxy.size, flipY: flipY, anchor: anchor))
                }
                .background {
                    if let shadow, plane.shadow > 0 {
                        ShadowSpot(opacity: plane.shadow)
                            .aspectRatio(1, contentMode: .fit)
                            .scaleEffect(shadow.width * shadow.scale)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            // At the sprite's foot: its bottom edge as it is drawn.
                            .visualEffect { [flipY, anchor] effect, proxy in
                                let frame = proxy.frame(in: .named(PlaneProjection.space))
                                return effect.transformEffect(plane.lying(
                                    frame: frame, size: proxy.size, flipY: flipY, anchor: anchor,
                                    drop: (1 - anchor.y) * frame.height * shadow.scale))
                            }
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
        } else {
            content
        }
    }
}

/// A round, soft-edged shadow filling its frame.
private struct ShadowSpot: View {
    let opacity: Double

    var body: some View {
        Circle().fill(EllipticalGradient(
            stops: [.init(color: .black.opacity(opacity), location: 0),
                    .init(color: .black.opacity(opacity * 0.6), location: 0.55),
                    .init(color: .black.opacity(0), location: 1)],
            center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
    }
}

/// Lays the ground or the road on the tilted plane, when the map is tilted.
struct TiltOnPlane: ViewModifier {
    let plane: PlaneProjection?
    let flipY: Bool

    func body(content: Content) -> some View {
        if let plane {
            content.visualEffect { [flipY] effect, proxy in
                effect.planeTilt(plane.tilt(frame: proxy.frame(in: .named(PlaneProjection.space)),
                                            size: proxy.size, flipY: flipY))
            }
        } else {
            content
        }
    }
}

/// Makes the map's scroll view the plane, when it has one, and fits it to the map's frame. The
/// scroll view itself isn't tilted: the ground and road in it are, and its sprites stand on them.
struct PlaneTilt: ViewModifier {
    let plane: PlaneProjection?
    let mapSize: CGSize
    let safeArea: EdgeInsets

    func body(content: Content) -> some View {
        if let plane {
            content
                .coordinateSpace(.named(PlaneProjection.space))
                .frame(width: plane.size.width, height: plane.size.height)
                // The bottom edge of the plane on the bottom of the map; the rest reaches up
                // past the top, and is drawn smaller the farther it is.
                .frame(width: mapSize.width, height: mapSize.height, alignment: .bottom)
                .overlay {
                    if plane.haze > 0 {
                        LinearGradient(stops: [.init(color: .white.opacity(plane.haze), location: 0),
                                               .init(color: .white.opacity(0), location: 0.45)],
                                       startPoint: .top, endPoint: .bottom)
                            .ignoresSafeArea(edges: .top)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .clipShape(PlaneClip(safeArea: safeArea))
                .contentShape(PlaneClip(safeArea: safeArea))
        } else {
            content
        }
    }
}

/// The map's frame, plus the safe area above and below it, where the scroll view draws too.
private struct PlaneClip: Shape {
    let safeArea: EdgeInsets

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY - safeArea.top,
                    width: rect.width, height: rect.height + safeArea.top + safeArea.bottom))
    }
}
