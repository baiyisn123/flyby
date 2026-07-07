import FlyByCore
import SwiftUI

/// Renders one or more of the prototype's exact lucide icon path strings as a
/// single SwiftUI `Shape`, scaled to fill the rect. Multi-segment icons (e.g.
/// the rockets, which are several `<path>` elements) pass each `<path>`'s `d`
/// string separately so its leading relative `m` resolves from its own origin.
struct SVGShape: Shape {
    let pathData: [String]
    let viewBox: CGSize

    init(_ data: String, viewBox: CGSize = CGSize(width: 24, height: 24)) {
        self.pathData = [data]
        self.viewBox = viewBox
    }

    init(paths: [String], viewBox: CGSize = CGSize(width: 24, height: 24)) {
        self.pathData = paths
        self.viewBox = viewBox
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for data in pathData {
            for segment in SVGPath(data, viewBox: viewBox).segments(in: rect) {
                switch segment {
                case .move(let point):
                    path.move(to: point)
                case .line(let point):
                    path.addLine(to: point)
                case .cubic(let control1, let control2, let end):
                    path.addCurve(to: end, control1: control1, control2: control2)
                case .close:
                    path.closeSubpath()
                }
            }
        }
        return path
    }
}
