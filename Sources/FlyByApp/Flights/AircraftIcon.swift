import FlyByCore
import SwiftUI

/// The prototype's fixed per-craft theme colors (`FlybyCanvas.tsx`): airplanes
/// are indigo, rockets orange. Replaces the old per-source accent tinting so the
/// plane, its connector, banner border, badge, and glow stay one cohesive family.
enum FlightTheme {
    static let airplane = Color(red: 0.388, green: 0.400, blue: 0.945)  // indigo (rgb 99,102,241)
    static let rocket = Color(red: 0.976, green: 0.451, blue: 0.086)    // orange (rgb 249,115,22)
}

/// The visual definition of one aircraft variant — the prototype's exact lucide
/// path(s), tints, rotation, glow, and display name. Single source shared by the
/// in-flight aircraft and the "available aircraft" gallery. `paths` holds each
/// `<path>`'s `d` string separately (rockets are multi-path icons).
struct AircraftIconStyle {
    let paths: [String]
    let fill: Color
    let stroke: Color
    let strokeWidth: CGFloat
    let rotation: Double
    let glow: Color
}

/// Ported 1:1 from the prototype. UFO variants are placeholders until their
/// dedicated rendering lands (they are never requested yet).
func aircraftVariantStyle(_ variant: AircraftVariant) -> AircraftIconStyle {
    switch variant {
    case .origami:
        return AircraftIconStyle(
            paths: ["M22 2 11 13M22 2l-7 20-4-9-9-4Z"],
            fill: Color(red: 0.39, green: 0.40, blue: 0.95).opacity(0.4),
            stroke: Color(red: 0.78, green: 0.82, blue: 1.0),
            strokeWidth: 1.5, rotation: 45,
            glow: Color(red: 0.39, green: 0.40, blue: 0.95)
        )
    case .jet:
        return AircraftIconStyle(
            paths: ["M17.8 19.2 16 11l3.5-3.5C21 6 21.5 4 21.5 4c0 0-2-.5-3.5 1.5L14.5 9l-8.2-1.8L4 8l6 4-3 3-2.4-.6L3 16l4.4 2.2L9 22l1.6-1.6.6-2.4 3-3 4 6 2.2-2.2z"],
            fill: Color(red: 0.024, green: 0.71, blue: 0.83).opacity(0.4),
            stroke: Color(red: 0.65, green: 0.95, blue: 0.99),
            strokeWidth: 1.5, rotation: 45,
            glow: Color(red: 0.40, green: 0.91, blue: 0.98)
        )
    case .stealth:
        return AircraftIconStyle(
            paths: ["M12 2L22 22L12 18L2 22Z"],
            fill: Color(red: 0.12, green: 0.16, blue: 0.23).opacity(0.85),
            stroke: Color(red: 0.51, green: 0.55, blue: 0.97),
            strokeWidth: 1.0, rotation: 90,
            glow: Color(red: 0.51, green: 0.55, blue: 0.97)
        )
    case .glider:
        return AircraftIconStyle(
            paths: ["M12 2L2 22l10-4 10 4L12 2z"],
            fill: Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.25),
            stroke: Color(red: 0.43, green: 0.91, blue: 0.72),
            strokeWidth: 1.5, rotation: 90,
            glow: Color(red: 0.20, green: 0.83, blue: 0.60)
        )
    case .apollo:
        return AircraftIconStyle(
            paths: [
                "M4.5 16.5c-1.5 1.26-2 5-2 5s3.74-.5 5-2c.71-.84.7-2.13-.09-2.91a2.18 2.18 0 0 0-2.91-.09z",
                "m12 15-3-3a22 22 0 0 1 2-3.95A12.88 12.88 0 0 1 22 2c0 2.72-.78 7.5-6 11a22.35 22.35 0 0 1-4 2z",
                "M9 12H4s.55-3.03 2-4c1.62-1.08 5-4 5-4v5",
                "M12 15v5s3.03-.55 4-2c1.08-1.62 4-5 4-5h-5"
            ],
            fill: Color(red: 0.98, green: 0.45, blue: 0.09).opacity(0.2),
            stroke: Color(red: 0.99, green: 0.73, blue: 0.45),
            strokeWidth: 1.5, rotation: -45,
            glow: Color(red: 0.98, green: 0.57, blue: 0.24)
        )
    case .titan:
        return AircraftIconStyle(
            paths: [
                "M12 2C12 2 15 5 15 11C15 17 19 21 19 21H5C5 21 9 17 9 11C9 5 12 2 12 2Z",
                "M9 21V23",
                "M15 21V23",
                "M10 13A2 2 0 1 0 14 13A2 2 0 1 0 10 13Z"
            ],
            fill: Color(red: 0.96, green: 0.25, blue: 0.37).opacity(0.2),
            stroke: Color(red: 0.99, green: 0.64, blue: 0.69),
            strokeWidth: 1.5, rotation: 0,
            glow: Color(red: 0.98, green: 0.44, blue: 0.52)
        )
    case .falcon:
        return AircraftIconStyle(
            paths: [
                "M12 2L16 8V18L18 22H6L8 18V8L12 2Z",
                "M12 14V14.01",
                "M12 10V10.01"
            ],
            fill: Color(red: 0.024, green: 0.71, blue: 0.83).opacity(0.2),
            stroke: Color(red: 0.40, green: 0.91, blue: 0.98),
            strokeWidth: 1.5, rotation: 0,
            glow: Color(red: 0.13, green: 0.83, blue: 0.93)
        )
    case .shuttle:
        return AircraftIconStyle(
            paths: ["M12 2c-2 0-3 3-3 6v4l-4 4v4h14v-4l-4-4V8c0-3-1-6-3-6z"],
            fill: Color(red: 0.80, green: 0.83, blue: 0.88).opacity(0.2),
            stroke: Color(red: 0.95, green: 0.96, blue: 0.98),
            strokeWidth: 1.5, rotation: 0,
            glow: Color(red: 0.58, green: 0.64, blue: 0.69)
        )
    default:
        // UFO placeholder — replaced when those variants are rendered.
        return AircraftIconStyle(
            paths: ["M12 2L2 22l10-4 10 4L12 2z"],
            fill: Color.gray.opacity(0.2),
            stroke: Color.gray,
            strokeWidth: 1.5, rotation: 0,
            glow: Color.gray
        )
    }
}

/// A single aircraft icon drawn from its exact path(s), tint, rotation, and glow.
struct AircraftIconView: View {
    let variant: AircraftVariant
    var size: CGFloat = 32

    var body: some View {
        let style = aircraftVariantStyle(variant)
        // The gallery sits on the adaptive (light/dark) panel, so use the
        // variant's saturated color for a crisp outline that reads on a light
        // surface — the neon light stroke is only legible on the dark overlay.
        SVGShape(paths: style.paths)
            .fill(style.glow.opacity(0.16))
            .overlay(
                SVGShape(paths: style.paths)
                    .stroke(style.glow, style: StrokeStyle(lineWidth: style.strokeWidth, lineCap: .round, lineJoin: .round))
            )
            .frame(width: size, height: size)
            .rotationEffect(.degrees(style.rotation))
    }
}

/// The prototype's "AVAILABLE AIRCRAFT" gallery — a grid of style preview tiles
/// so the user can see every variant that may appear at random. Tiles use the
/// adaptive panel surface so the panel stays fully light in light mode.
struct AircraftGalleryView: View {
    let variants: [AircraftVariant]
    let language: ResolvedLanguage

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11))
                Text(LocalizationCatalog.text("console.control.gallery.title", for: language))
                    .font(.system(size: 11, weight: .medium))
                    .tracking(0.5)
            }
            .foregroundStyle(.secondary)

            Text(LocalizationCatalog.text("console.control.gallery.subtitle", for: language))
                .font(.system(size: 10))
                .italic()
                .foregroundStyle(.tertiary)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(variants, id: \.self) { variant in
                    AircraftIconView(variant: variant, size: 34)
                        .frame(height: 38)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
}
