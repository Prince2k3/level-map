import SwiftUI

/// A stylised tree for ``Decoration/tree(_:color:trunk:size:weight:)``: a few flat shapes with a
/// lit side and a shaded side, so a scatter of them reads as a small wood on a tilted map.
///
/// Each placed tree leans a little, is a little wider or narrower and a shade lighter or darker
/// than the next, picked from where it stands, so the same map always grows the same wood.
public struct TreeStyle: Sendable, Hashable {
    public enum Shape: Sendable, Hashable, CaseIterable {
        /// Stacked tiers narrowing to a point.
        case pine
        /// A round crown on a trunk.
        case round
        /// A low cluster with no trunk showing.
        case bush
    }

    public var shape: Shape
    /// The colour of the trunk. The leaves take the decoration's colour.
    public var trunk: Color
    /// How far a tree may lean either way, in degrees.
    public var lean: Double
    /// How much trees differ from each other in width and shade, from 0 (all alike) to 1.
    public var variety: Double

    public init(_ shape: Shape = .pine, trunk: Color = Color(red: 0.45, green: 0.32, blue: 0.22),
                lean: Double = 4, variety: Double = 0.5) {
        self.shape = shape
        self.trunk = trunk
        self.lean = min(max(lean, 0), 30)
        self.variety = min(max(variety, 0), 1)
    }
}

extension Decoration {
    /// A stylised tree, drawn rather than taken from an image, shaded from the map's light.
    public static func tree(_ shape: TreeStyle.Shape = .pine, color: Color,
                            trunk: Color = Color(red: 0.45, green: 0.32, blue: 0.22),
                            size: ClosedRange<CGFloat> = 28...44, weight: Double = 1) -> Decoration {
        Decoration(.tree(TreeStyle(shape, trunk: trunk)), color: color, size: size, weight: weight)
    }
}
