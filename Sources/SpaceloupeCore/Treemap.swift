import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Lays out weights as rectangles whose areas match the weights and whose shapes stay close to square.
public enum Treemap {
    /// `weights` should be sorted, largest first. Returns one rectangle per weight, in the same order.
    public static func layout(_ weights: [Double], in bounds: CGRect) -> [CGRect] {
        let total = weights.reduce(0, +)
        guard total > 0, bounds.width > 0, bounds.height > 0 else { return weights.map { _ in .zero } }
        let scale = bounds.width * bounds.height / total
        var result: [CGRect] = []
        result.reserveCapacity(weights.count)
        var free = bounds
        var start = 0

        while start < weights.count {
            let side = min(free.width, free.height)
            var sum = weights[start] * scale
            let largest = sum
            var end = start + 1
            var worst = worstRatio(largest: largest, smallest: sum, sum: sum, side: side)
            while end < weights.count {
                let area = weights[end] * scale
                let next = worstRatio(largest: largest, smallest: area, sum: sum + area, side: side)
                if next > worst { break }
                worst = next
                sum += area
                end += 1
            }

            let depth = side > 0 ? sum / side : 0
            var offset = 0.0
            for index in start..<end {
                let length = depth > 0 ? weights[index] * scale / depth : 0
                result.append(free.width >= free.height
                    ? CGRect(x: free.minX, y: free.minY + offset, width: depth, height: length)
                    : CGRect(x: free.minX + offset, y: free.minY, width: length, height: depth))
                offset += length
            }
            if free.width >= free.height {
                free = CGRect(x: free.minX + depth, y: free.minY, width: max(0, free.width - depth), height: free.height)
            } else {
                free = CGRect(x: free.minX, y: free.minY + depth, width: free.width, height: max(0, free.height - depth))
            }
            start = end
        }
        return result
    }

    private static func worstRatio(largest: Double, smallest: Double, sum: Double, side: Double) -> Double {
        guard smallest > 0, side > 0 else { return .infinity }
        let s2 = sum * sum, w2 = side * side
        return max(w2 * largest / s2, s2 / (w2 * smallest))
    }
}
