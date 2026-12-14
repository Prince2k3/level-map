import LevelMap
import SwiftUI

struct MapDemo: View {
    enum Sample: String, CaseIterable, Identifiable {
        case world = "World", serpentine = "Wave", zigzag = "Zigzag", spline = "Spline"
        /// Made in the editor tab and pasted in as `ExportedWorld.swift`.
        case exported = "Exported"
        /// A hiking trail built from layers, placements and the follow camera. See `TrailDemo.swift`.
        case trail = "Trail"
        /// A course path with unit banners and no visible road. See `LessonsDemo.swift`.
        case lessons = "Lessons"
        var id: Self { self }

        var route: LevelRoute {
            switch self {
            case .world:
                LevelRoute {
                    Start(x: 0.5)
                    Straight(levels: 2)
                    Serpentine(levels: 10, amplitude: 0.32)
                    Detour(around: .leading, levels: 3)
                    Zigzag(levels: 6, amplitude: 0.25, halfWaves: 2)
                    Repeat { Serpentine(levels: 6, halfWaves: 2) }
                }
            case .serpentine, .trail: .serpentine(amplitude: 0.35)
            case .lessons: .lessons
            case .zigzag: .zigzag()
            case .spline:
                .spline([.init(x: 0.5, y: 0), .init(x: 0.15, y: 0.35), .init(x: 0.85, y: 0.7), .init(x: 0.5, y: 1)],
                        levelsPerRepeat: 7)
            case .exported: .tidewater
            }
        }

        var nodeSize: CGFloat { 52 }
    }

    enum Look: String, CaseIterable, Identifiable {
        case meadow = "Meadow", desert = "Desert", snow = "Snow", outdoors = "Outdoors", chapters = "Chapters"
        var id: Self { self }
    }

    /// Launch with `-sample Exported` (any segment title) to open on that sample.
    @State private var sample = Sample(rawValue: UserDefaults.standard.string(forKey: "sample") ?? "") ?? .world
    /// Launch with `-look Meadow` (any theme title) to open with that look.
    @State private var look = Look(rawValue: UserDefaults.standard.string(forKey: "look") ?? "") ?? .chapters
    /// `-current 0` on launch opens on that level.
    /// Already within the sample's levels, so the map's first scroll lands on it.
    @State private var current = Self.clamped(UserDefaults.standard.string(forKey: "current").flatMap(Int.init) ?? 4_999,
                                              for: Sample(rawValue: UserDefaults.standard.string(forKey: "sample") ?? "") ?? .world)
    /// `-topDown` on launch puts level 1 at the top.
    @State private var startsAtEnd = !ProcessInfo.processInfo.arguments.contains("-topDown")
    // `-horizontal` on launch starts the demo in horizontal mode (handy for UI checks).
    @State private var horizontal = ProcessInfo.processInfo.arguments.contains("-horizontal")
    // `-perspective` on launch starts the demo tilted.
    @State private var tilted = ProcessInfo.processInfo.arguments.contains("-perspective")
    /// The hour the Outdoors sun is drawn for. `-hour 18.5` on launch sets it; otherwise now.
    @State private var hour: Double = {
        let hour = UserDefaults.standard.double(forKey: "hour")
        if hour > 0 { return hour }
        let now = Calendar.current.dateComponents([.hour, .minute], from: .now)
        return Double(now.hour ?? 12) + Double(now.minute ?? 0) / 60
    }()
    // A simulated walk to the next level, as if each level were a place to reach on foot.
    // `-walk` on launch starts walking.
    @State private var walking = ProcessInfo.processInfo.arguments.contains("-walk")
    @State private var metresLeft = Self.legLength
    private static let legLength = 120.0

    /// The trail and the lessons open near their start.
    private static func clamped(_ level: Int, for sample: Sample) -> Int {
        switch sample {
        case .trail: min(level, 3)
        case .lessons: min(level, 11)
        default: level
        }
    }
    /// Metres walked per simulated location update. `-walkStep 5` on launch changes it.
    private static let walkStep: Double = {
        let step = UserDefaults.standard.double(forKey: "walkStep")
        return step > 0 ? step : 10
    }()
    /// `-uitest` on launch shows where the avatar is, for the UI tests. The library hides the
    /// avatar from accessibility, since VoiceOver already announces the current level.
    /// `-clean` on launch hides the controls, for README screenshots.
    private static let clean = ProcessInfo.processInfo.arguments.contains("-clean")
    private static let probing = ProcessInfo.processInfo.arguments.contains("-uitest")
    @State private var probe = AvatarProbe()
    @State private var position: LevelMapCameraPosition = .automatic
    /// The friends the player has waved at, by tapping their marks.
    @State private var waved: Set<String> = []

    var body: some View {
        VStack(spacing: 0) {
            if !Self.clean { controls }
            Group {
                if sample == .lessons {
                    LessonsMap(position: $position, completed: current)
                } else if sample == .trail {
                    TrailMap(current: current, progress: 1 - metresLeft / Self.legLength, walking: walking,
                             startsAtEnd: startsAtEnd)
                } else if sample == .exported {
                    // Exactly what the editor's usage comment says to write.
                    map.tidewaterLook()
                } else {
                    themed(map.levelMapSpacing(horizontal ? 90 : 110))
                }
            }
            // Room for the avatar, which stands above its level's node, at every edge of the map.
            .levelMapEdgeInset(sample.nodeSize / 2 + 46)
            .levelMapPerspective(perspective)
            .levelMapSky { sky in OutdoorSky(sun: DemoSun(hour: hour), sky: sky) }
            // Rebuild the map when its shape changes, so it reopens on the current level.
            .id("\(sample)-\(startsAtEnd)-\(horizontal)-\(tilted)")
        }
        .onChange(of: sample, initial: true) {
            current = Self.clamped(current, for: sample)
            position = .automatic
        }
        .onChange(of: startsAtEnd) { position = .automatic }
        .onChange(of: horizontal) { position = .automatic }
        .task {
            // `-autoplay` completes a few levels on its own, for recording the README GIFs.
            guard ProcessInfo.processInfo.arguments.contains("-autoplay") else { return }
            for _ in 0..<4 {
                try? await Task.sleep(for: .seconds(1.6))
                current += 1
            }
        }
        .onChange(of: current, initial: true) { probe.current = current }
        .task(id: walking) {
            // Pretend location updates: `walkStep` metres every half second.
            while walking, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.5))
                guard walking else { break }
                withAnimation(.linear(duration: 0.5)) {
                    metresLeft -= Self.walkStep
                    if metresLeft <= 0 {
                        // Arrived: the next level becomes current and the next leg begins.
                        current += 1
                        metresLeft = Self.legLength
                    }
                }
            }
        }
    }

    /// Outdoors, the map leans a little further to show the sky, lit by the sun.
    private var perspective: LevelMapPerspective {
        guard tilted else { return .flat }
        guard look == .outdoors, sample != .lessons, sample != .trail, sample != .exported else {
            return .tilted(degrees: 45)
        }
        let sun = DemoSun(hour: hour)
        return .tilted(degrees: 50, hazeColor: sun.haze, light: sun.light, horizon: .atDistance(2))
    }

    private var map: some View {
        LevelMap(EndlessLevels(), route: sample.route,
                 axis: horizontal ? .horizontal : .vertical,
                 startsAtEnd: startsAtEnd, current: current, position: $position) { [probe] context in
            LevelNode(number: context.index + 1, state: context.state, size: sample.nodeSize)
                .background {
                    if Self.probing {
                        Color.clear.onGeometryChange(for: CGPoint.self) { proxy in
                            let frame = proxy.frame(in: .global)
                            return CGPoint(x: frame.midX, y: frame.midY)
                        } action: { probe.nodes[context.index] = $0 }
                    }
                }
        }
        .levelMapAvatar { [probe] in
            ZStack {
                if Self.probing {
                    // Sits on the road where the avatar stands, before the image is lifted.
                    Color.clear.frame(width: 1, height: 1)
                        .onGeometryChange(for: CGPoint.self) { proxy in
                            let frame = proxy.frame(in: .global)
                            return CGPoint(x: frame.midX.rounded(), y: frame.midY.rounded())
                        } action: { probe.position = $0 }
                }
                Image(systemName: "figure.walk.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white, .indigo)
                    .shadow(color: .black.opacity(0.3), radius: 2, y: 2)
                    // Lifted clear of the node while standing at one, and down on the road
                    // between levels, at the end of the completed road.
                    .offset(y: -(sample.nodeSize / 2 + 22) * CGFloat(nodeNearness))
            }
        }
        // Friends beside the road where they have got to, and chests on it between levels.
        .levelMapMarks(FriendMark.near(current), at: \.level, placement: .outside(spacing: sample.nodeSize / 2 + 6)) { friend in
            FriendBubble(friend: friend, hasWaved: waved.contains(friend.id)) {
                waved.formSymmetricDifference([friend.id])
            }
        }
        .levelMapMarks(ChestMark.near(current), at: \.level) { _ in
            Image(systemName: "shippingbox.fill")
                .font(.system(size: 18))
                .foregroundStyle(.brown)
                .padding(6)
                .background(.yellow, in: .circle)
                .accessibilityHidden(true)
        }
        .levelMapProgress(toNext: 1 - metresLeft / Self.legLength)
        .levelMapRecenterButton { recenter in
            Button("Back to you", systemImage: "location.fill", action: recenter)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("backToYou")
        }
    }

    /// 1 while the avatar stands at a level, falling to 0 a short way along the road.
    private var nodeNearness: Double {
        let progress = 1 - metresLeft / Self.legLength
        return max(0, 1 - min(progress, 1 - progress) / 0.15)
    }

    @ViewBuilder
    private func themed(_ map: some View) -> some View {
        switch look {
        case .meadow: map.levelMapTheme(.meadow)
        case .desert: map.levelMapTheme(.desert)
        case .snow: map.levelMapTheme(.snow)
        case .outdoors: map.levelMapTheme(.outdoors)
        case .chapters:
            // A new look every 20 levels; level 5,001 starts chapter 250.
            map.levelMapChapters(every: 20) { chapter in
                [LevelMapTheme.meadow, .desert, .snow][chapter % 3]
            }
            .levelMapChapterTransition(.fade(length: 260))
        }
    }

    private var controls: some View {
        VStack(spacing: 8) {
            Picker("Route", selection: $sample) {
                ForEach(Sample.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            Picker("Theme", selection: $look) {
                ForEach(Look.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            HStack {
                Toggle("Bottom-up", isOn: $startsAtEnd)
                Toggle("Horizontal", isOn: $horizontal)
                // Only vertical maps tilt.
                Toggle("3D", isOn: $tilted)
                    .disabled(horizontal)
            }
            if look == .outdoors && tilted && !horizontal {
                HStack {
                    Image(systemName: "sun.horizon")
                    Slider(value: $hour, in: 0...24)
                        .accessibilityLabel("Time of day")
                        .accessibilityValue(Text(verbatim: String(format: "%02d:%02d", Int(hour) % 24, Int(hour * 60) % 60)))
                    Text(verbatim: String(format: "%02d:%02d", Int(hour) % 24, Int(hour * 60) % 60))
                        .monospacedDigit()
                }
            }
            HStack {
                Button("Complete level") { current += 1; metresLeft = Self.legLength }
                Spacer()
                VStack {
                    Text("Level \(current + 1)")
                        .accessibilityIdentifier("levelLabel")
                    if walking || metresLeft < Self.legLength {
                        Text("\(Int(metresLeft)) m to go").foregroundStyle(.secondary)
                            .accessibilityIdentifier("metresLabel")
                    }
                    if Self.probing {
                        AvatarProbeLabel(probe: probe)
                    }
                }
                .monospacedDigit()
                Spacer()
                Button(walking ? "Stop" : "Walk") { walking.toggle() }
                Button("Go to 1") { current = 0; metresLeft = Self.legLength; position = .automatic }
            }
        }
        .font(.footnote)
        .padding()
    }
}

/// Where the avatar is on screen. Only `AvatarProbeLabel` reads it, so the map isn't rebuilt
/// on every frame of the avatar's walk.
@MainActor @Observable
final class AvatarProbe {
    var position: CGPoint?
    /// The centres of the loaded nodes, by index, measured in the same frames as `position`, so
    /// the gap between the avatar and a node holds while the map scrolls.
    var nodes: [Int: CGPoint] = [:]
    /// The current level, set by the demo.
    var current = 0

    /// How far the avatar is from the current level's node.
    var gap: CGFloat? {
        guard let position, let node = nodes[current] else { return nil }
        return hypot(position.x - node.x, position.y - node.y)
    }
}

struct AvatarProbeLabel: View {
    let probe: AvatarProbe

    var body: some View {
        Text(probe.position.map { "\(Int($0.x)),\(Int($0.y))" } ?? "none")
            .font(.system(size: 8))
            .accessibilityIdentifier("avatarProbe")
        // As "level:points", tagged with the level it was measured against.
        Text(verbatim: probe.gap.map { "\(probe.current + 1):\(Int($0.rounded()))" } ?? "none")
            .font(.system(size: 8))
            .accessibilityIdentifier("avatarGap")
    }
}

struct LevelNode: View {
    let number: Int
    let state: LevelState
    var size: CGFloat = 52

    var body: some View {
        Text("\(number)")
            .font(.system(size: (number > 999 ? 13 : 16) * size / 52, weight: .bold).monospacedDigit())
            .foregroundStyle(state == .locked ? Color(white: 0.45) : .white)
            .frame(width: size, height: size)
            .background {
                Circle()
                    .fill(fill)
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 2)
            }
            .overlay {
                if state == .current {
                    Circle().stroke(.white, lineWidth: 4 * size / 52).padding(-6 * size / 52)
                }
            }
    }

    private var fill: Color {
        switch state {
        case .completed: .orange
        case .current: .pink
        case .locked: Color(white: 0.9)
        }
    }
}

// MARK: - Themes (SF Symbols and gradients only)

extension LevelMapTheme {
    static let meadow = LevelMapTheme(
        background: .gradient([Color(red: 0.47, green: 0.74, blue: 0.38),
                               Color(red: 0.58, green: 0.82, blue: 0.45),
                               Color(red: 0.47, green: 0.74, blue: 0.38)]),
        road: RoadStyle(width: 28,
                        color: Color(red: 0.94, green: 0.87, blue: 0.66),
                        completedColor: Color(red: 0.99, green: 0.74, blue: 0.32),
                        outline: Color(red: 0.62, green: 0.48, blue: 0.30), outlineWidth: 3),
        decorations: [
            .symbol("tree.fill", color: Color(red: 0.18, green: 0.48, blue: 0.24), size: 30...46, weight: 3),
            .symbol("leaf.fill", color: Color(red: 0.30, green: 0.60, blue: 0.28), size: 14...20, weight: 2),
            .symbol("camera.macro", color: Color(red: 0.96, green: 0.45, blue: 0.62), size: 14...20, weight: 2),
        ],
        decorationDensity: 0.7, seed: 1)

    static let desert = LevelMapTheme(
        background: .gradient([Color(red: 0.93, green: 0.78, blue: 0.52),
                               Color(red: 0.97, green: 0.86, blue: 0.62),
                               Color(red: 0.93, green: 0.78, blue: 0.52)]),
        road: RoadStyle(width: 26,
                        color: Color(red: 0.72, green: 0.52, blue: 0.34),
                        completedColor: Color(red: 0.88, green: 0.38, blue: 0.20),
                        centerLine: .init(color: Color(red: 0.98, green: 0.92, blue: 0.78), width: 3, dash: [10, 12])),
        decorations: [
            .symbol("mountain.2.fill", color: Color(red: 0.76, green: 0.56, blue: 0.36), size: 34...52, weight: 2),
            .symbol("triangle.fill", color: Color(red: 0.85, green: 0.66, blue: 0.40), size: 20...32, weight: 2),
            .symbol("circle.fill", color: Color(red: 0.70, green: 0.60, blue: 0.50), size: 6...10, weight: 3),
            .symbol("sun.max.fill", color: Color(red: 0.98, green: 0.70, blue: 0.20), size: 22...28, weight: 0.3),
        ],
        decorationDensity: 0.55, seed: 2)

    static let snow = LevelMapTheme(
        background: .gradient([Color(red: 0.82, green: 0.89, blue: 0.96),
                               Color(red: 0.95, green: 0.97, blue: 1.00),
                               Color(red: 0.82, green: 0.89, blue: 0.96)]),
        road: RoadStyle(width: 26,
                        color: Color(red: 0.70, green: 0.80, blue: 0.90),
                        completedColor: Color(red: 0.30, green: 0.62, blue: 0.95),
                        outline: Color(red: 0.45, green: 0.56, blue: 0.70), outlineWidth: 2),
        decorations: [
            .symbol("tree.fill", color: Color(red: 0.16, green: 0.40, blue: 0.42), size: 28...42, weight: 3),
            .symbol("snowflake", color: Color(red: 0.55, green: 0.72, blue: 0.92), size: 12...20, weight: 2),
            .symbol("mountain.2.fill", color: Color(red: 0.62, green: 0.70, blue: 0.80), size: 34...50, weight: 1),
        ],
        decorationDensity: 0.6, seed: 3)
}

// MARK: - Marks

/// A friend the player plays alongside, shown beside the road at the level they have reached.
struct FriendMark: Identifiable {
    let id: String
    let level: Double
    let color: Color

    /// A few friends around `current`: one behind, two ahead.
    static func near(_ current: Int) -> [FriendMark] {
        [FriendMark(id: "Mia", level: Double(current - 2), color: .purple),
         FriendMark(id: "Sam", level: Double(current + 1), color: .teal),
         FriendMark(id: "Ola", level: Double(current + 3), color: .pink)]
    }
}

/// A chest on the road, halfway between two levels.
struct ChestMark: Identifiable {
    let level: Double
    var id: Double { level }

    static func near(_ current: Int) -> [ChestMark] {
        [ChestMark(level: Double(current) + 1.5), ChestMark(level: Double(current) + 4.5)]
    }
}

/// A friend's initial in a bubble. Tapping it waves at them, and again takes the wave back.
struct FriendBubble: View {
    let friend: FriendMark
    let hasWaved: Bool
    let wave: () -> Void

    var body: some View {
        Button(action: wave) {
            Text(hasWaved ? "👋" : String(friend.id.prefix(1)))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(friend.color, in: .circle)
                .overlay(Circle().stroke(.white, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(friend.id)
        .accessibilityValue(hasWaved ? "Waved" : "")
        .accessibilityIdentifier("friend-\(friend.id)")
    }
}
