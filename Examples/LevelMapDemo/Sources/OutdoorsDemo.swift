import LevelMap
import SwiftUI

// MARK: - Outdoors look: contour terrain, drawn trees, and a sun that follows the clock

extension LevelMapTheme {
    static let outdoors = LevelMapTheme(
        background: .terrain(.meadow),
        road: RoadStyle(width: 26,
                        color: Color(red: 0.90, green: 0.84, blue: 0.68),
                        completedColor: Color(red: 0.98, green: 0.66, blue: 0.28),
                        outline: Color(red: 0.55, green: 0.45, blue: 0.32), outlineWidth: 2),
        decorations: [
            .tree(.pine, color: Color(red: 0.16, green: 0.42, blue: 0.26), size: 30...48, weight: 3),
            .tree(.round, color: Color(red: 0.32, green: 0.58, blue: 0.26), size: 28...40, weight: 2),
            .tree(.bush, color: Color(red: 0.38, green: 0.62, blue: 0.30), size: 14...20, weight: 2),
        ],
        decorationDensity: 0.75, seed: 4)
}

/// A pretend sun for the demo: it rises off the left of the map, crosses beyond its far end at
/// noon and sets off the right. A real app would work it out from the date and where the user is.
struct DemoSun {
    /// The hour of the day, 0 to 24.
    let hour: Double

    var light: LevelMapLight {
        let day = (hour - 6) / 12
        return LevelMapLight(azimuth: (270 + 180 * day).truncatingRemainder(dividingBy: 360),
                             elevation: 60 * sin(.pi * day))
    }

    /// How far into daylight the sun is: 0 at night, 1 well up.
    private var daylight: Double { min(max((light.elevation + 6) / 24, 0), 1) }
    /// How golden the light is: strongest with the sun near the horizon.
    private var glow: Double { max(0, 1 - abs(light.elevation - 2) / 14) }

    var skyTop: Color { mix(Color(red: 0.03, green: 0.05, blue: 0.16), Color(red: 0.28, green: 0.55, blue: 0.92), daylight, warm: 0.25) }
    var skyHorizon: Color { mix(Color(red: 0.10, green: 0.14, blue: 0.30), Color(red: 0.72, green: 0.86, blue: 0.98), daylight, warm: 1) }
    /// The haze is the sky's lowest colour, so the ground dissolves into the sky without a seam.
    var haze: Color { skyHorizon }

    private func mix(_ night: Color, _ day: Color, _ t: Double, warm: Double) -> Color {
        let base = night.mix(with: day, by: t)
        return base.mix(with: Color(red: 1, green: 0.55, blue: 0.30), by: glow * warm * 0.8)
    }
}

/// A sky with the demo sun in it, sinking behind the ground at the horizon.
struct OutdoorSky: View {
    let sun: DemoSun
    let sky: LevelMapSkyProxy

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [sun.skyTop, sun.skyHorizon], startPoint: .top, endPoint: .bottom)
                .frame(height: max(sky.horizon, 0))
            let light = sun.light
            if light.elevation > -4 {
                Circle()
                    .fill(Color(red: 1, green: 0.92, blue: 0.70))
                    .frame(width: 34, height: 34)
                    .shadow(color: .orange.opacity(0.6), radius: 18)
                    .position(x: sky.size.width / 2 + sin(light.azimuth * .pi / 180) * sky.size.width * 0.42,
                              y: sky.horizon - light.elevation / 60 * sky.horizon * 0.8)
            }
        }
        .frame(width: sky.size.width, height: sky.size.height, alignment: .top)
        // The ground covers the sky below the horizon.
        .clipShape(Rectangle().size(width: sky.size.width, height: max(sky.horizon, 0)))
    }
}
