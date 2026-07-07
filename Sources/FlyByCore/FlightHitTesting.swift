import CoreGraphics
import Foundation

public enum FlightHitTesting {
    public static func shouldCapture(
        appKitPoint: CGPoint,
        boundsHeight: CGFloat,
        interactiveRegions: [CGRect],
        hitSlop: CGFloat = 10
    ) -> Bool {
        guard let canvasPoint = convertedCanvasPoint(
            appKitPoint: appKitPoint,
            boundsHeight: boundsHeight,
            hitSlop: hitSlop
        ) else {
            return false
        }

        return interactiveRegions.contains { region in
            region.contains(canvasPoint, hitSlop: hitSlop)
        }
    }

    public static func capturedRegionIDs<ID: Hashable>(
        appKitPoint: CGPoint,
        boundsHeight: CGFloat,
        interactiveRegions: [ID: CGRect],
        hitSlop: CGFloat = 10
    ) -> Set<ID> {
        guard let canvasPoint = convertedCanvasPoint(
            appKitPoint: appKitPoint,
            boundsHeight: boundsHeight,
            hitSlop: hitSlop
        ) else {
            return []
        }

        return Set(interactiveRegions.compactMap { id, region in
            region.contains(canvasPoint, hitSlop: hitSlop) ? id : nil
        })
    }

    private static func convertedCanvasPoint(
        appKitPoint: CGPoint,
        boundsHeight: CGFloat,
        hitSlop: CGFloat
    ) -> CGPoint? {
        guard boundsHeight.isFinite,
              boundsHeight > 0,
              appKitPoint.x.isFinite,
              appKitPoint.y.isFinite,
              hitSlop.isFinite,
              hitSlop >= 0 else {
            return nil
        }

        return CGPoint(x: appKitPoint.x, y: boundsHeight - appKitPoint.y)
    }
}

private extension CGRect {
    var isUsableHitRegion: Bool {
        !isNull &&
            !isInfinite &&
            !isEmpty &&
            origin.x.isFinite &&
            origin.y.isFinite &&
            size.width.isFinite &&
            size.height.isFinite
    }

    func contains(_ canvasPoint: CGPoint, hitSlop: CGFloat) -> Bool {
        guard isUsableHitRegion else {
            return false
        }
        return insetBy(dx: -hitSlop, dy: -hitSlop).contains(canvasPoint)
    }
}
