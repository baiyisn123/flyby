import CoreGraphics
import Foundation

public enum FlightScreenRouting {
    public static func selectScreenIndex(
        mouseLocation: CGPoint,
        activeWindowFrame: CGRect?,
        screens: [CGRect],
        mainScreenIndex: Int?
    ) -> Int? {
        guard !screens.isEmpty else {
            return nil
        }

        if let mouseScreenIndex = screens.firstIndex(where: { $0.contains(mouseLocation) }) {
            return mouseScreenIndex
        }

        if let activeWindowFrame,
           let activeWindowScreenIndex = screenIndexWithLargestIntersection(
            windowFrame: activeWindowFrame,
            screens: screens
           ) {
            return activeWindowScreenIndex
        }

        if let mainScreenIndex, screens.indices.contains(mainScreenIndex) {
            return mainScreenIndex
        }

        return screens.startIndex
    }

    private static func screenIndexWithLargestIntersection(
        windowFrame: CGRect,
        screens: [CGRect]
    ) -> Int? {
        let rankedScreens = screens.indices
            .map { index in
                (index: index, area: intersectionArea(windowFrame, screens[index]))
            }
            .filter { $0.area > 0 }
            .sorted { lhs, rhs in
                if lhs.area == rhs.area {
                    return lhs.index < rhs.index
                }
                return lhs.area > rhs.area
            }

        return rankedScreens.first?.index
    }

    private static func intersectionArea(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
        let intersection = lhs.intersection(rhs)
        guard !intersection.isNull, !intersection.isEmpty else {
            return 0
        }
        return intersection.width * intersection.height
    }
}
