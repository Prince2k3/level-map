import SwiftUI
import Testing
@testable import LevelMap

@Suite struct LightTests {
    @Test func lightFromTheRightLightsTheRightSide() {
        #expect(abs(LevelMapLight(azimuth: 90, elevation: 30).across - 1) < 1e-9)
        #expect(abs(LevelMapLight(azimuth: 270, elevation: 30).across + 1) < 1e-9)
        #expect(abs(LevelMapLight(azimuth: 0, elevation: 30).across) < 1e-9)
    }

    @Test func shadowsFallAwayFromTheLight() {
        // From beyond the far end, toward the viewer.
        let back = LevelMapLight(azimuth: 0, elevation: 30).shadowDirection
        #expect(abs(back.dx) < 1e-9 && abs(back.dy - 1) < 1e-9)
        // From the right, to the left.
        let right = LevelMapLight(azimuth: 90, elevation: 30).shadowDirection
        #expect(abs(right.dx + 1) < 1e-9 && abs(right.dy) < 1e-9)
    }

    @Test func lowLightCastsLongerShadows() {
        let noon = LevelMapLight(azimuth: 180, elevation: 70).shadowLength
        let evening = LevelMapLight(azimuth: 270, elevation: 20).shadowLength
        let setting = LevelMapLight(azimuth: 270, elevation: 2).shadowLength
        #expect(noon < evening)
        #expect(evening < setting)
        #expect(setting <= 3)
        #expect(LevelMapLight(azimuth: 0, elevation: 90).shadowLength < 1e-9)
    }

    @Test func shadowsFadeOnceTheLightSets() {
        #expect(LevelMapLight(azimuth: 0, elevation: -5).shadowStrength == 0)
        #expect(LevelMapLight(azimuth: 0, elevation: 0).shadowStrength == 0)
        let dawn = LevelMapLight(azimuth: 90, elevation: 4).shadowStrength
        let day = LevelMapLight(azimuth: 90, elevation: 50).shadowStrength
        #expect(dawn > 0 && dawn < day)
        #expect(day <= 1)
    }

    @Test func noLightKeepsTheShadowUnderfoot() {
        let shape = CastShadow(light: nil, flipY: false).shape(spot: 20, height: 30)
        #expect(shape.stretch == 1)
        #expect(shape.offset == .zero)
        #expect(CastShadow(light: nil, flipY: false).strength == 1)
    }

    @Test func castShadowReachesAwayFromItsFoot() {
        let light = LevelMapLight(azimuth: 90, elevation: 45)
        let shape = CastShadow(light: light, flipY: false).shape(spot: 20, height: 30)
        // As long as the sprite is tall at 45°, out to the left.
        #expect(abs(shape.stretch - 50.0 / 20) < 1e-6)
        #expect(abs(shape.offset.width + 15) < 1e-6)
        #expect(abs(shape.offset.height) < 1e-6)
        // Its long axis turned to lie along the shadow: the y axis rotated a quarter turn.
        #expect(abs(shape.angle.degrees - 90) < 1e-6)
    }

    @Test func castShadowFollowsAMirroredMap() {
        let light = LevelMapLight(azimuth: 0, elevation: 45)
        let plain = CastShadow(light: light, flipY: false).shape(spot: 20, height: 30)
        let mirrored = CastShadow(light: light, flipY: true).shape(spot: 20, height: 30)
        #expect(plain.offset.height > 0)
        #expect(abs(mirrored.offset.height + plain.offset.height) < 1e-6)
    }

    @Test func planeCarriesTheLight() throws {
        let light = LevelMapLight(azimuth: 120, elevation: 25)
        let plane = try #require(PlaneProjection(.tilted(degrees: 45, light: light), screen: CGSize(width: 390, height: 700)))
        #expect(plane.light == light)
        #expect(LevelMapPerspective.tilted(degrees: 45).light == nil)
    }
}

@Suite struct HorizonTests {
    let screen = CGSize(width: 390, height: 700)

    @Test func aGentleTiltShowsNoSky() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        #expect(plane.horizonY <= 0)
    }

    @Test func withoutAHorizonNoSkyIsDrawn() throws {
        let gentle = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        // Not even behind the status bar, where the far ground is narrower than the screen.
        #expect(gentle.skyProxy(mapSize: screen, safeAreaTop: 59) == nil)
        let far = try #require(PlaneProjection(.tilted(degrees: 45, horizon: .atDistance(1.5)), screen: screen))
        let sky = try #require(far.skyProxy(mapSize: screen, safeAreaTop: 59))
        #expect(sky.size == CGSize(width: screen.width, height: screen.height + 59))
        #expect(sky.horizon == far.horizonY + 59)
    }

    @Test func aHorizonBringsTheSkyIntoView() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45, horizon: .atDistance(1.5)), screen: screen))
        #expect(plane.horizonY > 0)
        #expect(plane.horizonY < screen.height)
    }

    @Test func aNearerHorizonSitsLowerOnScreen() throws {
        let near = try #require(PlaneProjection(.tilted(degrees: 50, horizon: .atDistance(1.2)), screen: screen))
        let far = try #require(PlaneProjection(.tilted(degrees: 50, horizon: .atDistance(2.5)), screen: screen))
        #expect(near.horizonY > far.horizonY)
        #expect(near.size.height < far.size.height)
    }

    @Test func horizonDistanceIsKeptInRange() throws {
        let tooNear = try #require(PlaneProjection(.tilted(degrees: 50, horizon: .atDistance(0.1)), screen: screen))
        let oneScreen = try #require(PlaneProjection(.tilted(degrees: 50, horizon: .atDistance(1)), screen: screen))
        #expect(tooNear == oneScreen)
    }

    @Test func theGroundStillReachesBothSidesAtTheHorizon() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 50, horizon: .atDistance(2)), screen: screen))
        let left = plane.project(CGPoint(x: 0, y: 0)).x - plane.sideMargin
        let right = plane.project(CGPoint(x: plane.size.width, y: 0)).x - plane.sideMargin
        #expect(left <= 0.5)
        #expect(right >= screen.width - 0.5)
    }
}

@Suite struct DistanceFadeTests {
    let screen = CGSize(width: 390, height: 700)

    @Test func nearbySpritesAreDrawnWhole() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 50, horizon: .atDistance(2)), screen: screen))
        #expect(plane.distanceFade(atY: plane.size.height - 10) == 1)
    }

    @Test func spritesFadeTowardTheHorizonAndVanishPastIt() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 50, horizon: .atDistance(2)), screen: screen))
        let farther = plane.distanceFade(atY: 40), nearer = plane.distanceFade(atY: 200)
        #expect(farther < nearer)
        #expect(nearer < 1)
        #expect(plane.distanceFade(atY: 0) == 0)
        #expect(plane.distanceFade(atY: -5) == 0)
    }

    @Test func withoutHazeNothingFades() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45, haze: 0), screen: screen))
        #expect(plane.hazeStops.isEmpty)
        #expect(plane.distanceFade(atY: 0) == 1)
    }

    @Test func withoutAHorizonTheHazeStartsAboveTheSafeArea() throws {
        var plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        plane.safeAreaTop = 59
        #expect(plane.hazeBand.top == -59)
        #expect(plane.hazeBand.height == screen.height + 59)
        #expect(plane.hazeOpacity(atScreenY: -59) == plane.haze)
        #expect(plane.hazeOpacity(atScreenY: screen.height) == 0)
        #expect(plane.groundCutY == -.infinity)
    }

    @Test func theGroundIsCutJustBelowTheHorizon() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 50, horizon: .atDistance(2)), screen: screen))
        #expect(plane.groundCutY > 0)
        #expect(abs(plane.screenY(forPlaneY: plane.groundCutY) - (plane.horizonY + 1)) < 0.01)
        // The haze is solid there, so the ground's edge never shows.
        #expect(plane.hazeOpacity(atScreenY: plane.horizonY) == 1)
    }

    @Test func theNearSideKeepsWhatIsBelowTheCut() {
        let frame = CGRect(x: 0, y: 100, width: 200, height: 400)
        let size = CGSize(width: 100, height: 200)
        // Cut 100 points into the frame: half of it, in its own points.
        #expect(PlaneProjection.nearSide(of: frame, size: size, flipY: false, cut: 200)
                == .init(minY: 50, height: 150))
        // Mirrored, the near side is at the top of its own coordinates.
        #expect(PlaneProjection.nearSide(of: frame, size: size, flipY: true, cut: 200)
                == .init(minY: 0, height: 150))
        // A frame wholly past or before the cut.
        #expect(PlaneProjection.nearSide(of: frame, size: size, flipY: false, cut: 0)
                == .init(minY: 0, height: 200))
        #expect(PlaneProjection.nearSide(of: frame, size: size, flipY: false, cut: 900)
                == .init(minY: 200, height: 0))
    }
}
