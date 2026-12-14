import SwiftUI
import Testing
@testable import LevelMap

@Suite struct TreeTests {
    let size = CGSize(width: 40, height: 40)

    @Test func samePlaceGrowsTheSameTree() {
        let style = TreeStyle(.pine, lean: 10)
        let first = TreeDrawing(style: style, size: size, light: -1, seed: 42)
        let again = TreeDrawing(style: style, size: size, light: -1, seed: 42)
        #expect(first.lean == again.lean)
        #expect(first.width == again.width)
        #expect(first.tone == again.tone)
        let other = TreeDrawing(style: style, size: size, light: -1, seed: 43)
        #expect(first.lean != other.lean)
    }

    @Test func leanStaysInItsLimit() {
        let style = TreeStyle(.round, lean: 6)
        for seed in UInt64(0)..<200 {
            #expect(abs(TreeDrawing(style: style, size: size, light: 0, seed: seed).lean) <= 6)
        }
        #expect(TreeDrawing(style: TreeStyle(.round, lean: 0), size: size, light: 0, seed: 9).lean == 0)
    }

    @Test func noVarietyMakesThemAlike() {
        let style = TreeStyle(.bush, variety: 0)
        let a = TreeDrawing(style: style, size: size, light: 0, seed: 1)
        let b = TreeDrawing(style: style, size: size, light: 0, seed: 2)
        #expect(a.width == b.width)
        #expect(a.tone == b.tone)
    }

    @Test(arguments: TreeStyle.Shape.allCases)
    func shadeFallsAwayFromTheLight(_ shape: TreeStyle.Shape) {
        let fromLeft = TreeDrawing(style: TreeStyle(shape), size: size, light: -1, seed: 5)
        let fromRight = TreeDrawing(style: TreeStyle(shape), size: size, light: 1, seed: 5)
        let crown = fromLeft.crown.boundingRect
        #expect(fromLeft.shade.boundingRect.midX > crown.midX)
        #expect(fromRight.shade.boundingRect.midX < crown.midX)
        #expect(crown.insetBy(dx: -0.5, dy: -0.5).contains(fromLeft.shade.boundingRect))
    }

    @Test(arguments: TreeStyle.Shape.allCases)
    func treesStandOnTheBottomOfTheirFrame(_ shape: TreeStyle.Shape) {
        let tree = TreeDrawing(style: TreeStyle(shape), size: size, light: 0, seed: 3)
        let bottom = max(tree.trunk?.boundingRect.maxY ?? 0, tree.crown.boundingRect.maxY)
        #expect(abs(bottom - size.height) < 0.01)
        #expect(tree.crown.boundingRect.minY >= 0)
    }
}
