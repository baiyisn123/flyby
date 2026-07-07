import CoreGraphics
import Foundation

/// One drawing step of a parsed SVG path, in absolute coordinates.
public enum SVGPathSegment: Equatable, Sendable {
    case move(CGPoint)
    case line(CGPoint)
    case cubic(control1: CGPoint, control2: CGPoint, end: CGPoint)
    case close
}

/// A minimal SVG path-data parser covering the subset the prototype's lucide
/// aircraft icons use — M/m, L/l, H/h, V/v, C/c, Z/z (no elliptical arcs yet).
/// It lets the native app render the prototype's *exact* icon paths instead of
/// hand-redrawn approximations, scaling a viewBox-space path into a target rect.
public struct SVGPath: Equatable, Sendable {
    public let data: String
    public let viewBox: CGSize

    public init(_ data: String, viewBox: CGSize = CGSize(width: 24, height: 24)) {
        self.data = data
        self.viewBox = viewBox
    }

    /// Segments in the path's own viewBox coordinate space.
    public func rawSegments() -> [SVGPathSegment] {
        let tokens = Self.tokenize(data)
        var segments: [SVGPathSegment] = []
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var index = 0
        var command: Character = " "
        // For S/s (smooth cubic): the previous cubic's second control point, in
        // absolute coordinates, reflected to form the next first control point.
        var lastCubicControl: CGPoint?

        func nextValue() -> CGFloat? {
            guard index < tokens.count, case .number(let v) = tokens[index] else { return nil }
            index += 1
            return CGFloat(v)
        }

        while index < tokens.count {
            if case .command(let c) = tokens[index] {
                command = c
                index += 1
                if command == "Z" || command == "z" {
                    segments.append(.close)
                    current = subpathStart
                    continue
                }
            }

            switch command {
            case "M", "m":
                guard let x = nextValue(), let y = nextValue() else { index += 1; continue }
                let point = command == "m" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                current = point
                subpathStart = point
                lastCubicControl = nil
                segments.append(.move(point))
                // Per the SVG spec, extra coordinate pairs after a moveto are
                // implicit linetos.
                command = command == "m" ? "l" : "L"
            case "L", "l":
                guard let x = nextValue(), let y = nextValue() else { index += 1; continue }
                let point = command == "l" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                current = point
                lastCubicControl = nil
                segments.append(.line(point))
            case "H", "h":
                guard let x = nextValue() else { index += 1; continue }
                let point = command == "h" ? CGPoint(x: current.x + x, y: current.y) : CGPoint(x: x, y: current.y)
                current = point
                lastCubicControl = nil
                segments.append(.line(point))
            case "V", "v":
                guard let y = nextValue() else { index += 1; continue }
                let point = command == "v" ? CGPoint(x: current.x, y: current.y + y) : CGPoint(x: current.x, y: y)
                current = point
                lastCubicControl = nil
                segments.append(.line(point))
            case "C", "c":
                guard let x1 = nextValue(), let y1 = nextValue(),
                      let x2 = nextValue(), let y2 = nextValue(),
                      let x = nextValue(), let y = nextValue() else { index += 1; continue }
                let relative = command == "c"
                let c1 = relative ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let c2 = relative ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                current = end
                lastCubicControl = c2
                segments.append(.cubic(control1: c1, control2: c2, end: end))
            case "S", "s":
                guard let x2 = nextValue(), let y2 = nextValue(),
                      let x = nextValue(), let y = nextValue() else { index += 1; continue }
                let relative = command == "s"
                let c2 = relative ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                // The first control point is the reflection of the previous
                // cubic's second control point about the current point.
                let c1 = lastCubicControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                current = end
                lastCubicControl = c2
                segments.append(.cubic(control1: c1, control2: c2, end: end))
            case "A", "a":
                guard let rx = nextValue(), let ry = nextValue(), nextValue() != nil,
                      let largeArc = nextValue(), let sweep = nextValue(),
                      let x = nextValue(), let y = nextValue() else { index += 1; continue }
                let relative = command == "a"
                let end = relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                segments.append(contentsOf: Self.arcToCubics(
                    from: current, to: end,
                    radius: Swift.max(abs(rx), abs(ry)),
                    largeArc: largeArc != 0, sweep: sweep != 0
                ))
                current = end
                lastCubicControl = nil
            default:
                index += 1
            }
        }
        return segments
    }

    /// Segments scaled and translated to fill `rect` from the viewBox.
    public func segments(in rect: CGRect) -> [SVGPathSegment] {
        let sx = viewBox.width > 0 ? rect.width / viewBox.width : 1
        let sy = viewBox.height > 0 ? rect.height / viewBox.height : 1
        func map(_ p: CGPoint) -> CGPoint {
            CGPoint(x: rect.minX + p.x * sx, y: rect.minY + p.y * sy)
        }
        return rawSegments().map { segment in
            switch segment {
            case .move(let p): return .move(map(p))
            case .line(let p): return .line(map(p))
            case .cubic(let c1, let c2, let e): return .cubic(control1: map(c1), control2: map(c2), end: map(e))
            case .close: return .close
            }
        }
    }

    /// Approximates a circular SVG arc (rx == ry, no x-axis rotation — the only
    /// kind the prototype's rocket icons use) as cubic béziers, via the SVG
    /// spec's endpoint-to-center conversion. Degenerate input falls back to a line.
    private static func arcToCubics(
        from p0: CGPoint,
        to p1: CGPoint,
        radius: CGFloat,
        largeArc: Bool,
        sweep: Bool
    ) -> [SVGPathSegment] {
        if radius <= 0 || (p0.x == p1.x && p0.y == p1.y) {
            return [.line(p1)]
        }
        let x1p = (p0.x - p1.x) / 2
        let y1p = (p0.y - p1.y) / 2
        var r = radius
        let lambda = (x1p * x1p + y1p * y1p) / (r * r)
        if lambda > 1 { r *= lambda.squareRoot() }

        let denom = x1p * x1p + y1p * y1p
        var coef = (Swift.max(0, r * r - denom) / denom).squareRoot()
        if largeArc == sweep { coef = -coef }
        let cxp = coef * y1p
        let cyp = -coef * x1p
        let cx = cxp + (p0.x + p1.x) / 2
        let cy = cyp + (p0.y + p1.y) / 2

        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let dot = ux * vx + uy * vy
            let length = (ux * ux + uy * uy).squareRoot() * (vx * vx + vy * vy).squareRoot()
            var value = acos(Swift.max(-1, Swift.min(1, dot / length)))
            if ux * vy - uy * vx < 0 { value = -value }
            return value
        }

        let startAngle = angle(1, 0, (x1p - cxp) / r, (y1p - cyp) / r)
        var deltaAngle = angle((x1p - cxp) / r, (y1p - cyp) / r, (-x1p - cxp) / r, (-y1p - cyp) / r)
        if !sweep && deltaAngle > 0 { deltaAngle -= 2 * .pi }
        if sweep && deltaAngle < 0 { deltaAngle += 2 * .pi }

        let count = Swift.max(1, Int((abs(deltaAngle) / (.pi / 2)).rounded(.up)))
        let step = deltaAngle / CGFloat(count)
        let k = (4.0 / 3.0) * tan(step / 4)
        var result: [SVGPathSegment] = []
        var a = startAngle
        for _ in 0..<count {
            let a2 = a + step
            let p0x = cx + r * cos(a), p0y = cy + r * sin(a)
            let p3x = cx + r * cos(a2), p3y = cy + r * sin(a2)
            let control1 = CGPoint(x: p0x - k * r * sin(a), y: p0y + k * r * cos(a))
            let control2 = CGPoint(x: p3x + k * r * sin(a2), y: p3y - k * r * cos(a2))
            result.append(.cubic(control1: control1, control2: control2, end: CGPoint(x: p3x, y: p3y)))
            a = a2
        }
        return result
    }

    // MARK: - Tokenizer

    private enum Token: Equatable {
        case command(Character)
        case number(Double)
    }

    private static let commandSet: Set<Character> = ["M", "m", "L", "l", "H", "h", "V", "v", "C", "c", "Z", "z", "S", "s", "Q", "q", "T", "t", "A", "a"]

    private static func tokenize(_ data: String) -> [Token] {
        var tokens: [Token] = []
        let chars = Array(data)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if commandSet.contains(c) {
                tokens.append(.command(c))
                i += 1
            } else if c == "," || c.isWhitespace {
                i += 1
            } else if c == "-" || c == "+" || c == "." || c.isNumber {
                var text = ""
                if c == "-" || c == "+" {
                    text.append(c)
                    i += 1
                }
                var seenDot = false
                while i < chars.count {
                    let d = chars[i]
                    if d.isNumber {
                        text.append(d)
                        i += 1
                    } else if d == "." && !seenDot {
                        seenDot = true
                        text.append(d)
                        i += 1
                    } else {
                        break
                    }
                }
                if let value = Double(text) {
                    tokens.append(.number(value))
                }
            } else {
                i += 1
            }
        }
        return tokens
    }
}
