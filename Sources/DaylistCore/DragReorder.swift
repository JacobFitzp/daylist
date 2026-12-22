import Foundation

/// Works out where a dragged row lands, from the rows' heights.
public enum DragReorder {
    /// The row moves past a neighbour once its leading edge crosses that neighbour's middle.
    public static func target(from: Int, translation: Double, heights: [Double], allowed: ClosedRange<Int>) -> Int {
        guard heights.indices.contains(from) else { return from }
        var target = from
        var edge = 0.0
        if translation > 0 {
            while target < allowed.upperBound, target + 1 < heights.count,
                  translation > edge + heights[target + 1] / 2 {
                target += 1
                edge += heights[target]
            }
        } else {
            while target > allowed.lowerBound, target > 0,
                  -translation > edge + heights[target - 1] / 2 {
                target -= 1
                edge += heights[target]
            }
        }
        return target
    }

    /// How far to shift the row at `index` to open a gap for the dragged one.
    public static func shift(for index: Int, from: Int, target: Int, draggedHeight: Double) -> Double {
        if index > from && index <= target { return -draggedHeight }
        if index < from && index >= target { return draggedHeight }
        return 0
    }
}
