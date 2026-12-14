import SwiftUI
import Testing
@testable import LevelMap

@Suite struct PerspectiveTests {
    let screen = CGSize(width: 402, height: 545)

    @Test func flatHasNoPlane() {
        #expect(PlaneProjection(.flat, screen: screen) == nil)
    }

    @Test func hazeIsWhiteUnlessTinted() throws {
        let plain = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        #expect(plain.hazeColor == .white)
        let dusk = try #require(PlaneProjection(.tilted(degrees: 45, hazeColor: .orange), screen: screen))
        #expect(dusk.hazeColor == .orange)
        #expect(LevelMapPerspective.tilted(degrees: 45) != .tilted(degrees: 45, hazeColor: .orange))
    }

    @Test func bottomEdgeIsDrawnInPlace() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        for x in [0, plane.size.width / 2, plane.size.width] {
            let p = plane.project(CGPoint(x: x, y: plane.size.height))
            #expect(abs(p.x - x) < 0.001)
            #expect(abs(p.y - plane.size.height) < 0.001)
        }
    }

    @Test func groundReachesTheTopOfTheScreen() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        let top = plane.screenPoint(fromPlane: CGPoint(x: plane.size.width / 2, y: 0))
        #expect(top.y <= 0)
        let farLeft = plane.screenPoint(fromPlane: CGPoint(x: 0, y: plane.planeY(forScreenY: 0)))
        #expect(farLeft.x <= 0.5)
    }

    @Test func screenAndPlaneRoundTrip() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        for y in stride(from: 0, through: screen.height, by: 50) {
            #expect(abs(plane.screenY(forPlaneY: plane.planeY(forScreenY: y)) - y) < 0.01)
        }
    }

    @Test(arguments: [0.1, 0.5, 0.9], [false, true])
    func spriteStandsWhereTheGroundIsDrawn(_ fraction: Double, mirrored: Bool) throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        let y = plane.planeY(forScreenY: screen.height * fraction)
        let frame = CGRect(x: plane.size.width / 2 - 30, y: y - 30, width: 60, height: 60)
        let standing = plane.standing(frame: frame, size: frame.size, flipY: mirrored, anchor: .center)
        // Its centre is drawn where the ground under it is, and it is smaller by the depth there.
        let centre = CGPoint(x: 30, y: 30).applying(standing)
        let drawn = plane.project(CGPoint(x: frame.midX, y: frame.midY))
        #expect(abs(frame.minX + centre.x - drawn.x) < 0.01)
        #expect(abs((mirrored ? frame.maxY - centre.y : frame.minY + centre.y) - drawn.y) < 0.01)
        let width = CGPoint(x: 60, y: 0).applying(standing).x - CGPoint.zero.applying(standing).x
        #expect(abs(width - 60 * plane.depthScale(atY: frame.midY)) < 0.01)
    }

    /// Renders a dot on a road-sized view tilted onto the plane, and checks it is drawn where the
    /// plane puts that point. Mirrored, the view sits in a flipped parent, as on a bottom-up map.
    @MainActor @Test(arguments: [false, true])
    func roadIsDrawnOnTheTiltedGround(_ mirrored: Bool) throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        let size = CGSize(width: 402, height: 1117)
        for (minY, dot) in [(-265.0, CGPoint(x: 100, y: 300)), (170, CGPoint(x: 350, y: 900)), (400, CGPoint(x: 100, y: 300))] {
            let frame = CGRect(x: plane.sideMargin, y: minY, width: size.width, height: size.height)
            let road = ZStack(alignment: .topLeading) {
                Color.clear
                Circle().fill(Color(red: 1, green: 0, blue: 0)).frame(width: 6, height: 6)
                    .offset(x: dot.x - 3, y: dot.y - 3)
            }
            .frame(width: size.width, height: size.height)
            .modifier(TiltOnPlane(plane: plane, flipY: mirrored))
            .offset(x: frame.minX, y: mirrored ? plane.size.height - frame.maxY : frame.minY)
            let stage = ZStack(alignment: .topLeading) { Color.clear; road }
                .frame(width: plane.size.width, height: plane.size.height, alignment: .topLeading)
                .scaleEffect(x: 1, y: mirrored ? -1 : 1)
                .coordinateSpace(.named(PlaneProjection.space))
            let drawn = try #require(redCentre(of: stage, size: plane.size))
            let expected = plane.project(CGPoint(x: frame.minX + dot.x,
                                                 y: mirrored ? frame.maxY - dot.y : frame.minY + dot.y))
            #expect(abs(drawn.x - expected.x) < 1.5 && abs(drawn.y - expected.y) < 1.5,
                    "\(minY): drawn at \(drawn), expected \(expected)")
        }
    }

    @MainActor private func redCentre(of view: some View, size: CGSize) -> CGPoint? {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height).background(Color.white))
        renderer.scale = 1
        guard let image = renderer.cgImage else { return nil }
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let context = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var sum = CGPoint.zero, count = 0.0
        for y in 0..<h {
            for x in 0..<w {
                let i = (y * w + x) * 4
                if pixels[i] > 200, pixels[i + 1] < 60, pixels[i + 2] < 60 {
                    sum.x += Double(x); sum.y += Double(y); count += 1
                }
            }
        }
        return count > 0 ? CGPoint(x: sum.x / count, y: sum.y / count) : nil
    }

    @Test func groundReachingPastTheEyeIsHidden() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        let frame = CGRect(x: 0, y: plane.size.height * 3, width: 402, height: 900)
        #expect(plane.tilt(frame: frame, size: frame.size, flipY: false).isHidden)
    }

    @Test(arguments: [0, 20] as [CGFloat])
    func farEndLeavesRoomForTheFirstLevel(_ margin: CGFloat) throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        let room: CGFloat = 60
        let start = plane.farMargin(screenMargin: margin, room: room)
        // The far end itself is on screen, below the margin.
        #expect(plane.screenY(forPlaneY: start) >= margin - 0.5)
        // The first level has the room it has on a flat map, drawn at its depth, and no more.
        let first = start + room
        let drawn = plane.screenY(forPlaneY: first) - margin
        #expect(abs(drawn - room * plane.depthScale(atY: first)) < 0.5)
    }

    @Test(arguments: [false, true])
    func shadowLiesUnderTheSpritesFoot(_ flipY: Bool) throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        let sprite = CGRect(x: 200, y: plane.size.height - 600, width: 40, height: 60)
        let foot = CGPoint(x: sprite.midX, y: sprite.maxY)
        let drawnFoot = plane.project(foot)
        let shadow = plane.lying(frame: sprite, size: sprite.size, flipY: flipY, anchor: .bottom, drop: 0)
        // The shadow's centre, in its own coordinates, lands on the sprite's foot.
        let centre = CGPoint(x: sprite.width / 2, y: sprite.height / 2).applying(shadow)
        let local = CGPoint(x: sprite.minX + centre.x,
                            y: flipY ? sprite.maxY - centre.y : sprite.minY + centre.y)
        #expect(abs(local.x - drawnFoot.x) < 0.5)
        #expect(abs(local.y - drawnFoot.y) < 0.5)
    }

    @Test func shadowIsFlattenedAndShrinksWithDistance() throws {
        let plane = try #require(PlaneProjection(.tilted(degrees: 45), screen: screen))
        let near = plane.size.height - 100, far = plane.size.height - 1200
        // Lying on the ground, it is drawn shorter than it is wide.
        #expect(plane.groundHeightScale(atY: near) < plane.depthScale(atY: near))
        // And smaller the farther off it is.
        #expect(plane.groundHeightScale(atY: far) < plane.groundHeightScale(atY: near))
        #expect(plane.depthScale(atY: far) < plane.depthScale(atY: near))
    }

    @Test func shadowStrengthIsClamped() throws {
        #expect(try #require(PlaneProjection(.tilted(shadow: 2), screen: screen)).shadow == 1)
        #expect(try #require(PlaneProjection(.tilted(shadow: -1), screen: screen)).shadow == 0)
    }
}
