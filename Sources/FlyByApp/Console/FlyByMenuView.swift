import AppKit
import FlyByCore
import SwiftUI

struct FlyByMenuView: View {
    @ObservedObject var center: FlightCenter

    var body: some View {
        VStack(spacing: 0) {
            ConsoleHeader(center: center)

            Divider()
                .overlay(ConsoleChromeTone.divider)

            Group {
                switch visibleTab {
                case .timer:
                    ConsoleTimerTab(center: center)
                case .control:
                    ConsoleControlTab(center: center)
                case .hooks:
                    ConsoleHooksTab(center: center)
                case .history:
                    ConsoleLogsTab(center: center)
                case .stats:
                    ConsoleStatsTab(center: center)
                case .settings:
                    // Unreachable: Settings opens its own window from the footer, never as a tab.
                    ConsoleTimerTab(center: center)
                }
            }
            // Keep the production menu stable while switching tabs. The concept
            // exports have different image heights, but the app shell should not jump.
            .frame(maxWidth: .infinity, minHeight: ConceptPanelMetrics.contentHeight, maxHeight: ConceptPanelMetrics.contentHeight, alignment: contentAlignment)

            Divider()
                .overlay(ConsoleChromeTone.divider)

            ConceptFooterNavigation(center: center)
        }
        .tint(Color.flybyAccent)
        .modifier(ConceptPopoverShell())
        .onAppear {
            center.markAllFlightsRead()
            center.refreshExternalIntegrationStatuses()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            center.refreshExternalIntegrationStatuses()
        }
    }

    private var visibleTab: ConsoleTab {
        switch center.consoleState.activeTab {
        case .timer, .hooks, .history:
            return center.consoleState.activeTab
        case .control, .stats, .settings:
            return .timer
        }
    }

    private var contentAlignment: Alignment { .topLeading }

}

private enum ConceptPanelMetrics {
    // Figma 9:2 content region = footer divider 602.7 − (header divider 75.8 + 1pt divider)
    // ≈ 526; pulls the footer band up to its Figma y so the whole panel chains correctly.
    static let contentHeight: CGFloat = 526
    static let shellCornerRadius: CGFloat = 22
    static let panelWidth: CGFloat = 420
}

// MARK: - Console chrome (header / footer) pixel-calibrated against Figma 9:2

/// Warm tones sampled from the Figma "History Concept v2 / Pixel Calibrated
/// Source" panel (file wCdNnMkiabCSIS95jXN0Hy, node 9:2) for the header/footer.
private enum ConsoleChromeTone {
    static let title = Color(red: 0.153, green: 0.149, blue: 0.149)      // #272626
    static let iconGray = Color(red: 0.467, green: 0.451, blue: 0.427)   // #77736D
    static let brandPlane = Color(red: 0.341, green: 0.357, blue: 0.380) // #575B61
    static let divider = Color(red: 0.867, green: 0.847, blue: 0.831)    // #ddd8d4
    // Footer — Figma 9:2 get_design_context / SVG export.
    static let footerLabel = Color(red: 0.306, green: 0.298, blue: 0.286)         // #4e4c49 (9:83/9:88 unselected)
    static let footerSelectedIcon = Color(red: 0.149, green: 0.471, blue: 0.933)  // #2678EE (9:89 selected stroke)
    static let footerSelectedLabel = Color(red: 0.137, green: 0.361, blue: 1.0)   // #235cff (9:93 selected label)
    static let footerSelectedFill = Color(red: 0.918, green: 0.941, blue: 1.0)    // #EAF0FF (9:89 selected fill)
}

/// Header band panel-absolute coordinates (origin = panel top-left), measured
/// from Figma 9:2. The idle header lays each element out at these positions so
/// the whole panel shares one coordinate system (see PANEL_PIXEL_CALIBRATION_WORKFLOW).
private enum ConsoleChromeSpec {
    // The popover arrow + rounded body inset place the header band ~12pt below the
    // Figma frame top, so each band-local y = Figma-frame-y − 12. Confirmed by the
    // overlay diff: every header element measured +12 in y (Δx≈0) before this fix.
    // Reducing the band height by 12 also pulls the content area up to its correct
    // Figma position (whole panel shares one coordinate system).
    static let headerHeight: CGFloat = 63.8       // Figma divider 9:18 frame-y 75.8 − 12

    static let planeX: CGFloat = 27.9             // brand plane 9:6, Figma x=27.9 y=29.5
    static let brandY: CGFloat = 17.5             // 29.5 − 12
    static let planeSize = CGSize(width: 31.2, height: 31.8)
    static let brandSpacing: CGFloat = 11.6       // plane→title gap so "FlyBy" lands at x≈70.7

    static let statusDotX: CGFloat = 143.8        // ready dot 9:10, Figma x=143.8 y=41.8
    static let statusY: CGFloat = 26.0            // 38 − 12
    static let statusSpacing: CGFloat = 2.0       // dot→label gap so status text lands at x≈154.3

    static let gearX: CGFloat = 316.9             // settings 9:12, Figma x=316.9 y=32.3
    static let gearY: CGFloat = 20.3              // 32.3 − 12
    static let gearSize = CGSize(width: 27.9, height: 27.9)

    static let powerX: CGFloat = 365.4            // power 9:15, Figma x=365.4 y=32.9
    static let powerY: CGFloat = 20.9             // 32.9 − 12
    static let powerSize = CGSize(width: 25.6, height: 26.2)

    // Footer band — Figma 9:2, footer-local y = Figma-frame-y − 602.7 (footer divider 9:78 @ y602.7).
    static let footerHeight: CGFloat = 78.3       // panel bottom 681 − footer divider 602.7
    static let footerLabelWidth: CGFloat = 31     // labels 9:83/88/93 w=31
    static let footerLabelHeight: CGFloat = 16    // get_design_context line-height 16
}

/// Header icon vector paths exported from Figma via download_assets(format:svg),
/// rendered through the existing SVGShape/SVGPath pipeline (no hand-drawn approximations).
private enum ConsoleChromeGlyph {
    // Figma node 9:6 — brand plane (lucide send), stroke #575B61 w2.25.
    static let planeViewBox = CGSize(width: 32, height: 32)
    static let planePaths = [
        "M26.8125 4.47188L13.26 18.285",
        "M26.8125 4.47188L18.33 27.825L13.26 18.285L3.90002 13.1175L26.8125 4.47188Z"
    ]
    // Figma node 9:12 — settings gear (lucide settings), stroke #77736D w~2.0.
    static let gearViewBox = CGSize(width: 28, height: 28)
    static let gearPaths = [
        "M13.95 17.6119C15.9724 17.6119 17.6119 15.9724 17.6119 13.95C17.6119 11.9276 15.9724 10.2881 13.95 10.2881C11.9276 10.2881 10.2881 11.9276 10.2881 13.95C10.2881 15.9724 11.9276 17.6119 13.95 17.6119Z",
        "M25.5459 15.6938V12.2063L22.8431 11.5959C22.5815 10.8984 22.2328 10.2881 21.7968 9.67782L23.279 7.41094L20.489 4.62094L18.2222 6.10313C17.6118 5.75438 17.0015 5.40563 16.304 5.14407L15.6937 2.44125H12.2062L11.5959 5.14407C10.8984 5.40563 10.2881 5.75438 9.67779 6.10313L7.41091 4.62094L4.62091 7.41094L6.1031 9.67782C5.75435 10.2881 5.4056 10.8984 5.14404 11.5959L2.44122 12.2063V15.6938L5.14404 16.3041C5.4056 17.0016 5.75435 17.6119 6.1031 18.2222L4.62091 20.4891L7.41091 23.2791L9.67779 21.7969C10.2881 22.1456 10.8984 22.4944 11.5959 22.7559L12.2062 25.4588H15.6937L16.304 22.7559C17.0015 22.4944 17.6118 22.1456 18.2222 21.7969L20.489 23.2791L23.279 20.4891L21.7968 18.2222C22.2328 17.6119 22.5815 17.0016 22.8431 16.3041L25.5459 15.6938Z"
    ]
    // Figma node 9:15 — power (lucide power), stroke #77736D w2.4.
    static let powerViewBox = CGSize(width: 26, height: 27)
    static let powerPaths = [
        "M12.8 3.275V13.1",
        "M6.72 7.205C5.44946 8.4477 4.5716 10.0513 4.1995 11.8092C3.82741 13.567 3.97813 15.3987 4.63224 17.0681C5.28636 18.7375 6.41391 20.1682 7.86963 21.176C9.32535 22.1837 11.0425 22.7222 12.8 22.7222C14.5575 22.7222 16.2747 22.1837 17.7304 21.176C19.1861 20.1682 20.3136 18.7375 20.9678 17.0681C21.6219 15.3987 21.7726 13.567 21.4005 11.8092C21.0284 10.0513 20.1505 8.4477 18.88 7.205"
    ]
    // Footer icons (viewBox 28×28), stroke #77736D / selected #2678EE.
    static let footerViewBox = CGSize(width: 28, height: 28)
    // Figma node 9:79 — timer (lucide timer).
    static let timerPaths = [
        "M13.65 22.6078C18.5973 22.6078 22.6078 18.5973 22.6078 13.65C22.6078 8.70275 18.5973 4.6922 13.65 4.6922C8.70275 4.6922 4.6922 8.70275 4.6922 13.65C4.6922 18.5973 8.70275 22.6078 13.65 22.6078Z",
        "M13.65 8.3606V13.9059L17.745 16.0387",
        "M8.18999 4.35095L5.97186 6.65439"
    ]
    // Figma node 9:84 — connect (lucide link).
    static let hooksPaths = [
        "M11.5087 16.3912L16.3912 11.5087",
        "M12.7294 8.5444L14.9962 6.27753C17.1759 4.09784 20.5762 4.09784 22.7559 6.27753C24.9356 8.45721 24.9356 11.8575 22.7559 14.0372L20.3147 16.4785C18.7453 18.0478 16.5656 18.3094 14.7347 17.4375",
        "M15.1706 19.3556L12.9037 21.6225C10.724 23.8022 7.32373 23.8022 5.14404 21.6225C2.96436 19.4428 2.96436 16.0425 5.14404 13.8628L7.58529 11.4216C9.15467 9.85218 11.3344 9.59062 13.1653 10.4625"
    ]
    // Figma node 9:89 — history (lucide clock); paths[0] = disc, filled when selected.
    static let historyPaths = [
        "M13.95 23.1047C19.006 23.1047 23.1047 19.006 23.1047 13.95C23.1047 8.89398 19.006 4.79529 13.95 4.79529C8.89398 4.79529 4.79529 8.89398 4.79529 13.95C4.79529 19.006 8.89398 23.1047 13.95 23.1047Z",
        "M13.95 8.54437V14.2116L18.135 16.3912",
        "M8.37002 4.44653L6.10315 6.8006"
    ]
}

/// One- or multi-segment Figma stroke icon rendered through SVGShape at its own viewBox.
private struct ChromeStrokeGlyph: View {
    let paths: [String]
    let viewBox: CGSize
    let color: Color
    let lineWidth: CGFloat

    var body: some View {
        SVGShape(paths: paths, viewBox: viewBox)
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
    }
}

/// Footer nav icon — Figma SVG paths, colored by selection (selected = #2678EE stroke
/// + #EAF0FF disc fill like Figma 9:89; unselected = #77736D stroke).
private struct FooterGlyph: View {
    let paths: [String]
    let isSelected: Bool

    var body: some View {
        ZStack {
            if isSelected, let disc = paths.first {
                SVGShape(paths: [disc], viewBox: ConsoleChromeGlyph.footerViewBox)
                    .fill(ConsoleChromeTone.footerSelectedFill)
            }
            SVGShape(paths: paths, viewBox: ConsoleChromeGlyph.footerViewBox)
                .stroke(isSelected ? ConsoleChromeTone.footerSelectedIcon : ConsoleChromeTone.iconGray,
                        style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round))
        }
    }
}

private struct ConceptPopoverShell: ViewModifier {
    func body(content: Content) -> some View {
        let shellShape = RoundedRectangle(cornerRadius: ConceptPanelMetrics.shellCornerRadius, style: .continuous)

        VStack(spacing: -3) {
            ConceptPopoverArrow()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.94),
                            Color(red: 1.00, green: 0.990, blue: 0.968).opacity(0.82)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 32, height: 15)
                .overlay(
                    ConceptPopoverArrow()
                        .stroke(Color.black.opacity(0.055), lineWidth: 1)
                        .allowsHitTesting(false)
                )
                // Decorative arrow: never intercept clicks (it has zIndex 1 above content).
                .allowsHitTesting(false)
                .zIndex(1)

            ZStack {
                shellShape
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 1.000, green: 0.990, blue: 0.972),
                                Color(red: 0.998, green: 0.974, blue: 0.946)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    // The filled shell background MUST stay hittable — it's the
                    // panel's catch-all. With .allowsHitTesting(false), a click on
                    // any empty chrome area (header spacer, footer gaps) passed
                    // straight through the transparent hosting view to the app
                    // behind → FlyBy deactivated → the panel auto-closed. That was
                    // the "click empty area and the panel disappears" bug.

                content
            }
            .clipShape(shellShape)
            .compositingGroup()
            .shadow(color: Color.black.opacity(0.10), radius: 18, x: 0, y: 8)
            .overlay(
                shellShape
                    .stroke(Color.white.opacity(0.60), lineWidth: 1)
                    .allowsHitTesting(false)
            )
            .overlay(
                shellShape
                    .stroke(Color.black.opacity(0.045), lineWidth: 1)
                    .allowsHitTesting(false)
            )
            .background(
                shellShape
                    .fill(Color.clear)
                    .allowsHitTesting(false)
            )
        }
    }
}

private struct ConceptPopoverArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
private struct ConsoleHeader: View {
    @ObservedObject var center: FlightCenter

    var body: some View {
        if center.isTimerRunning {
            flightHeader
        } else {
            idleHeader
        }
    }

    // Flight state keeps the responsive auto-layout header. The Figma 9:2 source
    // only specifies the idle layout, so the running shell reuses this flexible
    // fallback (status pill shifts right, Connect shortcut appears).
    private var flightHeader: some View {
        HStack(spacing: 12) {
            Button {
                center.setConsoleTab(.timer)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "paperplane")
                        .font(.system(size: 27, weight: .regular))
                        .foregroundStyle(Color.primary.opacity(0.66))

                    Text("FlyBy")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .padding(.leading, 6)
            }
            .buttonStyle(.plain)
            .help(LocalizationCatalog.text("menu.home.timer", for: center.resolvedLanguage))
            .accessibilityLabel(LocalizationCatalog.text("menu.home.timer", for: center.resolvedLanguage))

            Spacer()

            if center.isTimerRunning && center.consoleState.activeTab == .timer {
                Button {
                    center.setConsoleTab(.hooks)
                } label: {
                    Image(systemName: "paperplane")
                        .font(.system(size: 20, weight: .regular))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(LocalizationCatalog.text("menu.nav.connect", for: center.resolvedLanguage))
                .accessibilityLabel(LocalizationCatalog.text("menu.nav.connect", for: center.resolvedLanguage))
            }

            Button {
                SettingsWindowController.shared.show()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 20, weight: .regular))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help(LocalizationCatalog.text("menu.settings.open", for: center.resolvedLanguage))
            .accessibilityLabel(LocalizationCatalog.text("menu.settings.open", for: center.resolvedLanguage))

            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 20, weight: .regular))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help(LocalizationCatalog.text("menu.quit", for: center.resolvedLanguage))
            .accessibilityLabel(LocalizationCatalog.text("menu.quit", for: center.resolvedLanguage))
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, 15)
    }

    // Idle state placed at Figma 9:2 panel-absolute coordinates with Figma vector
    // icons (brand plane 9:6, settings gear 9:12, power 9:15). Each interactive
    // element keeps its own small hit area; the band shares the panel coordinate
    // system so the whole popover aligns to the Figma source.
    private var idleHeader: some View {
        // Real HStack flow layout — every button is a true layout child, so
        // hit-testing follows the frame. The old ZStack + .offset version rendered
        // the right-side icons but left their hit region at the layout origin, so
        // gear/power were visible yet unclickable. Positions derive from the Figma
        // coords: the brand cell is sized so status starts at statusDotX, a Spacer
        // pushes gear/power right, and leading/trailing padding pin the row.
        return HStack(spacing: 0) {
            Button {
                center.setConsoleTab(.timer)
            } label: {
                HStack(spacing: ConsoleChromeSpec.brandSpacing) {
                    ChromeStrokeGlyph(
                        paths: ConsoleChromeGlyph.planePaths,
                        viewBox: ConsoleChromeGlyph.planeViewBox,
                        color: ConsoleChromeTone.brandPlane,
                        lineWidth: 2.25
                    )
                    .frame(width: ConsoleChromeSpec.planeSize.width, height: ConsoleChromeSpec.planeSize.height)

                    Text("FlyBy")
                        .font(.system(size: 19.7, weight: .bold))
                        .foregroundStyle(ConsoleChromeTone.title)
                }
                .frame(width: ConsoleChromeSpec.statusDotX - ConsoleChromeSpec.planeX, alignment: .leading)
            }
            .buttonStyle(.plain)
            .help(LocalizationCatalog.text("menu.home.timer", for: center.resolvedLanguage))
            .accessibilityLabel(LocalizationCatalog.text("menu.home.timer", for: center.resolvedLanguage))

            Spacer(minLength: 0)

            Button {
                SettingsWindowController.shared.show()
            } label: {
                ChromeStrokeGlyph(
                    paths: ConsoleChromeGlyph.gearPaths,
                    viewBox: ConsoleChromeGlyph.gearViewBox,
                    color: ConsoleChromeTone.iconGray,
                    lineWidth: 2.0
                )
                .frame(width: ConsoleChromeSpec.gearSize.width, height: ConsoleChromeSpec.gearSize.height)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(LocalizationCatalog.text("menu.settings.open", for: center.resolvedLanguage))
            .accessibilityLabel(LocalizationCatalog.text("menu.settings.open", for: center.resolvedLanguage))

            Button {
                NSApp.terminate(nil)
            } label: {
                ChromeStrokeGlyph(
                    paths: ConsoleChromeGlyph.powerPaths,
                    viewBox: ConsoleChromeGlyph.powerViewBox,
                    color: ConsoleChromeTone.iconGray,
                    lineWidth: 2.4
                )
                .frame(width: ConsoleChromeSpec.powerSize.width, height: ConsoleChromeSpec.powerSize.height)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(LocalizationCatalog.text("menu.quit", for: center.resolvedLanguage))
            .accessibilityLabel(LocalizationCatalog.text("menu.quit", for: center.resolvedLanguage))
            .padding(.leading, ConsoleChromeSpec.powerX - (ConsoleChromeSpec.gearX + ConsoleChromeSpec.gearSize.width))
        }
        .padding(.leading, ConsoleChromeSpec.planeX)
        .padding(.trailing, ConceptPanelMetrics.panelWidth - (ConsoleChromeSpec.powerX + ConsoleChromeSpec.powerSize.width))
        .frame(width: ConceptPanelMetrics.panelWidth, height: ConsoleChromeSpec.headerHeight, alignment: .center)
    }
}

private struct ConceptFooterNavigation: View {
    @ObservedObject var center: FlightCenter

    private let items: [(tab: ConsoleTab, titleKey: String, systemImage: String)] = [
        (.timer, "menu.nav.timer", "timer"),
        (.hooks, "menu.nav.connect", "link"),
        (.history, "menu.nav.history", "clock")
    ]

    // Figma 9:2 footer — icon sizes from get_metadata (9:79/9:84/9:89), label style
    // from get_design_context (Regular/Medium 12.5, #4e4c49 / #235cff), icons from
    // SVG export. Laid out with a semantic HStack (3 equal columns) — no absolute
    // coords, so each tab's tap target follows its frame.
    private let footerTabs: [(tab: ConsoleTab, titleKey: String, paths: [String], iconSize: CGSize)] = [
        (.timer, "menu.nav.timer", ConsoleChromeGlyph.timerPaths, CGSize(width: 27.3, height: 27.3)),     // 9:79
        (.hooks, "menu.nav.connect", ConsoleChromeGlyph.hooksPaths, CGSize(width: 27.9, height: 27.9)),   // 9:84
        (.history, "menu.nav.history", ConsoleChromeGlyph.historyPaths, CGSize(width: 27.9, height: 27.9)) // 9:89
    ]

    var body: some View {
        // Normal (3 tabs) = Figma-exact absolute layout; flight state hides Connect
        // (2 tabs) → responsive auto-layout fallback (keeps FooterNavButton).
        if visibleItems.count == items.count {
            absoluteFooter
        } else {
            fallbackFooter
        }
    }

    private var absoluteFooter: some View {
        // Semantic layout: three equal HStack columns, each a real Button whose tap
        // target IS its frame. No absolute coords / .offset, so "visible but
        // unclickable" is structurally impossible. Figma icon sizes preserved;
        // horizontal positions come from equal division (calibrate script verifies).
        HStack(spacing: 0) {
            ForEach(footerTabs, id: \.tab) { item in
                let selected = selectedTab == item.tab
                Button {
                    center.setConsoleTab(item.tab)
                } label: {
                    VStack(spacing: 1.5) {
                        FooterGlyph(paths: item.paths, isSelected: selected)
                            .frame(width: item.iconSize.width, height: item.iconSize.height)
                        Text(LocalizationCatalog.text(item.titleKey, for: center.resolvedLanguage))
                            .font(.system(size: 12.5, weight: selected ? .medium : .regular))
                            .foregroundStyle(selected ? ConsoleChromeTone.footerSelectedLabel : ConsoleChromeTone.footerLabel)
                            .fixedSize()
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(LocalizationCatalog.text(item.titleKey, for: center.resolvedLanguage))
                .accessibilityLabel(LocalizationCatalog.text(item.titleKey, for: center.resolvedLanguage))
                .accessibilityValue(selected ? LocalizationCatalog.text("menu.nav.selected", for: center.resolvedLanguage) : "")
            }
        }
        .frame(width: ConceptPanelMetrics.panelWidth, height: ConsoleChromeSpec.footerHeight)
    }

    private var fallbackFooter: some View {
        HStack(spacing: 0) {
            ForEach(visibleItems, id: \.tab) { item in
                FooterNavButton(
                    title: LocalizationCatalog.text(item.titleKey, for: center.resolvedLanguage),
                    systemImage: item.systemImage,
                    isSelected: selectedTab == item.tab,
                    selectedText: LocalizationCatalog.text("menu.nav.selected", for: center.resolvedLanguage)
                ) {
                    center.setConsoleTab(item.tab)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 11)
        .padding(.bottom, 18)
    }

    private var visibleItems: [(tab: ConsoleTab, titleKey: String, systemImage: String)] {
        items.filter { item in
            !(center.isTimerRunning && center.consoleState.activeTab == .timer && item.tab == .hooks)
        }
    }

    private var selectedTab: ConsoleTab {
        switch center.consoleState.activeTab {
        case .timer, .hooks, .history:
            return center.consoleState.activeTab
        case .control, .stats, .settings:
            return .timer
        }
    }
}

private struct FooterNavButton: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let selectedText: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 21, weight: .regular))
                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(isSelected ? Color.flybyAccent : Color.primary.opacity(0.78))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? selectedText : "")
    }
}
