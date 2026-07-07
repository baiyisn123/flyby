import Foundation

func keyframed(_ t: Double, points: [Double], values: [Double]) -> Double {
    guard points.count == values.count, let firstPoint = points.first, let lastPoint = points.last else {
        return values.first ?? 0
    }
    if t <= firstPoint { return values[0] }
    if t >= lastPoint { return values[values.count - 1] }

    for index in 0..<(points.count - 1) {
        let left = points[index]
        let right = points[index + 1]
        guard t >= left, t <= right else { continue }
        let local = (t - left) / (right - left)
        let eased = local * local * (3 - 2 * local)
        return values[index] + (values[index + 1] - values[index]) * eased
    }

    return values[values.count - 1]
}
