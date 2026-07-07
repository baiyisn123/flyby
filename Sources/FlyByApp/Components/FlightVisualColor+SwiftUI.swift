import FlyByCore
import AppKit
import SwiftUI

extension Color {
    /// FlyBy's brand indigo (#6366F1 · rgb 99,102,241) — the single source for
    /// the app accent. Used in place of the system `Color.accentColor` so the UI
    /// tints to the brand, not the user's system accent. Matches the paper-plane
    /// indigo in `AircraftIcon.airplane`.
    static let flybyAccent = Color(red: 0.388, green: 0.400, blue: 0.945)

    init(_ color: FlightVisualColor) {
        self.init(red: color.red, green: color.green, blue: color.blue)
    }
}

extension FlightVisualColor {
    init?(color: Color) {
        let nsColor = NSColor(color)
        guard let rgbColor = nsColor.usingColorSpace(.sRGB) else {
            return nil
        }

        self.init(
            red: Double(rgbColor.redComponent),
            green: Double(rgbColor.greenComponent),
            blue: Double(rgbColor.blueComponent)
        )
    }
}
