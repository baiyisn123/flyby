import AppKit
import Darwin
import FlyByCore
import SwiftUI

@MainActor
final class FlightCenter: ObservableObject {
    static let shared = FlightCenter()

    @Published private(set) var logs: [FlightLogEntry] = []
    @Published var isMonitoring = true {
        didSet {
            guard oldValue != isMonitoring else { return }
            persistPreferences()
        }
    }
    @Published var hasUnread = false
    @Published private(set) var serverLifecycle: LocalTriggerServerLifecycle = .starting(port: FlyByPortPolicy.defaultPort)
    @Published private(set) var port: UInt16 = FlyByPortPolicy.defaultPort {
        didSet {
            guard oldValue != port else { return }
            persistPreferences()
        }
    }
    @Published var consoleState = ConsoleState()
    @Published var presentationSettings = FlightPresentationSettings() {
        didSet {
            guard oldValue != presentationSettings else { return }
            persistPreferences()
        }
    }
    @Published var commandPaletteState = CommandPaletteState()
    @Published var strictSystemSafety = false {
        didSet {
            guard oldValue != strictSystemSafety else { return }
            persistPreferences()
        }
    }
    @Published var language: AppLanguage = .system {
        didSet {
            guard oldValue != language else { return }
            persistPreferences()
        }
    }
    @Published var presentationMode = false
    @Published private(set) var sourceAccentColors: [FlightSource: FlightVisualColor] = [:] {
        didSet {
            guard oldValue != sourceAccentColors else { return }
            persistPreferences()
        }
    }
    @Published private(set) var launchAtLoginEnabled = false
    @Published private(set) var launchAtLoginStatusKey = "common.disabled"
    @Published private(set) var cliBridgeStatus = CLIBridgeInspector.status(appBundlePath: Bundle.main.bundlePath)
    @Published private(set) var stats = FlightStats()
    /// Sources whose Watch-mode session folder is currently authorized and watched.
    @Published private(set) var connectedWatchSources: Set<FlightSource> = []

    @Published var timerSettings = FlightTimerSettings() {
        didSet {
            guard oldValue != timerSettings else { return }
            persistPreferences()
        }
    }
    @Published private(set) var timerPhase: FlightTimerPhase = .idle
    @Published private(set) var timerRemaining: TimeInterval = 0

    var totalFlights: Int { stats.totalFlights }
    var streak: Int { stats.streak }

    /// The concrete UI language after resolving the user's preference against
    /// the system locale. Views read this to localize copy.
    var resolvedLanguage: ResolvedLanguage {
        LanguageResolver.resolve(language, systemLanguageCode: Self.systemLanguageCode)
    }

    private static var systemLanguageCode: String {
        Locale.preferredLanguages.first ?? "en"
    }

    let store = FlightCanvasStore()

    private var scheduleBoard = FlightScheduleBoard(maxActiveFlightsPerScreen: 10, maxQueuedFlightsPerScreen: 50, burstLimitPerScreen: 20)
    private let systemContextMonitor = SystemContextMonitor()
    private let preferencesStore = FlyByPreferencesStore()
    private let logStore = FlightLogStore()
    private let statsStore = FlightStatsStore()
    private let launchAtLoginController = LaunchAtLoginController()
    private var unreadTracker = FlightUnreadTracker()
    private lazy var overlayController = OverlayWindowController(store: store)
    private lazy var commandPaletteController = CommandPaletteWindowController(center: self)
    private var localServer: LocalTriggerServer?
    private var folderAccessBySource: [FlightSource: SecurityScopedFolderAccess] = [:]
    private var watchers: [FlightSource: SessionWatcher] = [:]
    private var didStart = false
    private var flightTimer = FlightTimerState()
    private var timerTick: Timer?
    private var timerActivity: NSObjectProtocol?

    var consoleHeaderStatus: ConsoleHeaderStatus {
        ConsoleHeaderStatus(isMonitoring: isMonitoring, lifecycle: serverLifecycle, language: resolvedLanguage)
    }

    private init() {
        let preferences = preferencesStore.load()
        port = preferences.port
        serverLifecycle = .starting(port: preferences.port)
        isMonitoring = preferences.isMonitoring
        presentationSettings = preferences.presentationSettings
        strictSystemSafety = preferences.strictSystemSafety
        sourceAccentColors = preferences.sourceAccentColors
        language = preferences.language
        timerSettings = preferences.timerSettings
        logs = logStore.load()
        stats = statsStore.load()
        store.onFlightComplete = { [weak self] id in
            self?.flightDidComplete(id: id)
        }
        store.onFlightAcknowledged = { [weak self] id in
            self?.markFlightAcknowledged(id)
        }
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        refreshExternalIntegrationStatuses()
        startLocalServer()
        startWatchersFromStoredGrants()
    }

    func stop() {
        localServer?.stop()
        localServer = nil
        for watcher in watchers.values { watcher.stop() }
        overlayController.hideIdleCanvases(activeScreenIDs: [])
        serverLifecycle = .stopped(port: port)
        didStart = false
    }

    func launchPreview(_ skin: AircraftSkin) {
        submit(FlightRequest(message: LocalizationCatalog.text("console.control.preview.message", for: resolvedLanguage), skin: skin, source: .menuBar))
    }

    func launchWebhookTest() {
        let urlString = "http://localhost:\(port)/fly?msg=Webhook%20Received&skin=rocket"
        handle(urlString: urlString)
    }

    /// Test flight for the Watch Connect card — simulates a session completion
    /// so the user can preview a flight without a real AI run. User-initiated,
    /// so it bypasses the monitoring pause (still honors presentation/fullscreen).
    func launchWatchTestFlight() {
        submit(FlightRequest(
            message: LocalizationCatalog.text("watch.testFlight.message", for: resolvedLanguage),
            skin: .airplane, // fallback; randomizeSkin picks the actual craft
            source: .claudeCode,
            randomizeSkin: true
        ), bypassMonitoringPause: true)
    }

    func setConsoleTab(_ tab: ConsoleTab) {
        consoleState.activeTab = tab
    }

    // MARK: Flight timer

    /// Whether a countdown (one-shot or pomodoro) is currently running.
    var isTimerRunning: Bool { timerPhase != .idle }

    /// Catalog key describing the running phase for the timer tab header.
    var timerPhaseLabelKey: String {
        switch timerPhase {
        case .idle: return "timer.phase.idle"
        case .focus: return flightTimer.settings.pomodoro ? "timer.phase.focus" : "timer.phase.counting"
        case .rest: return "timer.phase.rest"
        }
    }

    var timerActivePhaseDuration: TimeInterval {
        switch timerPhase {
        case .idle:
            return 0
        case .focus:
            return TimeInterval(flightTimer.settings.focusMinutes * 60)
        case .rest:
            return TimeInterval(flightTimer.settings.breakMinutes * 60)
        }
    }

    func setTimerPomodoro(_ enabled: Bool) {
        guard timerSettings.pomodoro != enabled else { return }
        timerSettings.pomodoro = enabled
    }

    func resetTimerToConceptDefaultIfIdle() {
        guard !isTimerRunning else { return }
        var settings = timerSettings
        settings.focusMinutes = 25
        settings.pomodoro = false
        guard settings != timerSettings else { return }
        timerSettings = settings
    }

    func setTimerFocusMinutes(_ minutes: Int) {
        let clamped = max(1, minutes)
        guard timerSettings.focusMinutes != clamped else { return }
        timerSettings.focusMinutes = clamped
    }

    func setTimerBreakMinutes(_ minutes: Int) {
        let clamped = max(1, minutes)
        guard timerSettings.breakMinutes != clamped else { return }
        timerSettings.breakMinutes = clamped
    }

    /// Sets the optional banner label for timer flights. Empty input clears it
    /// (the flight falls back to the localized default copy). Kept verbatim here
    /// so the user can type spaces (e.g. "学习 3 小时"); trimming happens when the
    /// label is actually flown.
    func setTimerCustomLabel(_ raw: String) {
        let normalized = normalizedTimerCustomLabel(raw)
        guard timerSettings.customLabel != normalized else { return }
        timerSettings.customLabel = normalized
    }

    func setRunningTimerCustomLabel(_ raw: String) {
        let normalized = normalizedTimerCustomLabel(raw)
        if timerSettings.customLabel != normalized {
            timerSettings.customLabel = normalized
        }
        if flightTimer.isRunning && flightTimer.settings.customLabel != normalized {
            flightTimer.settings.customLabel = normalized
        }
    }

    private func normalizedTimerCustomLabel(_ raw: String) -> String? {
        raw.isEmpty ? nil : raw
    }

    /// Starts the timer the user has configured: a pomodoro cycle when enabled,
    /// otherwise a single countdown of the configured focus length.
    func startConfiguredTimer() {
        if timerSettings.pomodoro {
            beginTimer(FlightTimerState(settings: timerSettings))
        } else {
            startSimpleTimer(minutes: timerSettings.focusMinutes)
        }
    }

    /// Starts a one-shot countdown of the given length without changing the saved
    /// pomodoro configuration (used by the quick presets).
    func startSimpleTimer(minutes: Int) {
        var settings = timerSettings
        settings.pomodoro = false
        settings.focusMinutes = max(1, minutes)
        beginTimer(FlightTimerState(settings: settings))
    }

    func stopTimer() {
        flightTimer.stop()
        timerPhase = flightTimer.phase
        timerRemaining = 0
        stopTimerTick()
    }

    private func beginTimer(_ initial: FlightTimerState) {
        var state = initial
        let now = Date()
        state.start(now: now)
        flightTimer = state
        timerPhase = state.phase
        timerRemaining = state.remaining(at: now)
        startTimerTick()
    }

    private func startTimerTick() {
        timerTick?.invalidate()
        // Keep the app off App Nap while a countdown runs so the per-second tick
        // (and the resulting flight) stays on time; this does not block system sleep.
        if timerActivity == nil {
            timerActivity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated],
                reason: "FlyBy timer running"
            )
        }
        let tick = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            // The timer is scheduled on RunLoop.main, so it always fires on the
            // main thread; assume the isolation the compiler can't see statically.
            MainActor.assumeIsolated {
                self?.handleTimerTick()
            }
        }
        RunLoop.main.add(tick, forMode: .common)
        timerTick = tick
    }

    private func stopTimerTick() {
        timerTick?.invalidate()
        timerTick = nil
        if let timerActivity {
            ProcessInfo.processInfo.endActivity(timerActivity)
            self.timerActivity = nil
        }
    }

    private func handleTimerTick() {
        let now = Date()
        if let completion = flightTimer.advance(to: now) {
            let trimmedLabel = flightTimer.settings.customLabel?.trimmingCharacters(in: .whitespacesAndNewlines)
            let message: String
            if completion.allowsCustomLabel, let label = trimmedLabel, !label.isEmpty {
                message = label
            } else {
                message = LocalizationCatalog.text(completion.messageKey, for: resolvedLanguage)
            }
            submit(FlightRequest(
                message: message,
                skin: .airplane, // fallback; randomizeSkin picks the actual craft
                source: .menuBar,
                badgeKey: "banner.badge.timer",
                randomizeSkin: true
            ), bypassMonitoringPause: true)
        }
        timerPhase = flightTimer.phase
        timerRemaining = flightTimer.remaining(at: now)
        if !flightTimer.isRunning {
            stopTimerTick()
        }
    }

    func setFlightSpeed(_ speed: Double) {
        presentationSettings = FlightPresentationSettings(
            speed: speed,
            scale: presentationSettings.scale
        )
    }

    func setFlightScale(_ scale: FlightScalePreference) {
        presentationSettings = FlightPresentationSettings(
            speed: presentationSettings.speed,
            scale: scale
        )
    }

    func setPresentationMode(_ isOn: Bool) {
        guard presentationMode != isOn else { return }
        presentationMode = isOn
        appendLog(
            message: LocalizationCatalog.text(isOn ? "console.log.presentation.on" : "console.log.presentation.off", for: resolvedLanguage),
            skin: .airplane,
            status: isOn ? .warn : .success
        )
    }

    func togglePresentationMode() {
        setPresentationMode(!presentationMode)
    }

    func sourceAccentColor(for source: FlightSource) -> FlightVisualColor {
        sourceAccentColors[source] ?? source.visualProfile.accentColor ?? .paperPlaneGreen
    }

    func setSourceAccentColor(_ color: FlightVisualColor, for source: FlightSource) {
        guard source.supportsCustomAccentColor, color.isDisplaySafe else { return }
        sourceAccentColors[source] = color
    }

    func resetSourceAccentColor(for source: FlightSource) {
        sourceAccentColors[source] = nil
    }

    func resetAllSourceAccentColors() {
        guard !sourceAccentColors.isEmpty else { return }
        sourceAccentColors.removeAll()
    }

    func setPort(_ newPort: UInt16) {
        guard FlyByPortPolicy.isAllowed(newPort) else {
            appendLog(message: LocalizationCatalog.format("console.log.port.rejected", for: resolvedLanguage, Int(newPort)), skin: .airplane, status: .warn)
            return
        }
        guard port != newPort else { return }
        let previousPort = port
        port = newPort

        guard didStart else { return }

        localServer?.stop()
        localServer = nil
        serverLifecycle = .restarting(port: newPort)
        appendLog(message: LocalizationCatalog.format("console.log.port.changed", for: resolvedLanguage, Int(previousPort), Int(newPort)), skin: .airplane, status: .warn)
        startLocalServer()
    }

    func refreshLaunchAtLoginStatus() {
        launchAtLoginEnabled = launchAtLoginController.isEnabled
        launchAtLoginStatusKey = launchAtLoginController.statusKey
    }

    func refreshCLIBridgeStatus() {
        cliBridgeStatus = CLIBridgeInspector.status(appBundlePath: Bundle.main.bundlePath)
    }

    func refreshExternalIntegrationStatuses() {
        refreshLaunchAtLoginStatus()
        refreshCLIBridgeStatus()
    }

    func setLaunchAtLogin(_ isEnabled: Bool) {
        do {
            try launchAtLoginController.setEnabled(isEnabled)
            refreshLaunchAtLoginStatus()
            appendLog(
                message: LocalizationCatalog.text(launchAtLoginEnabled ? "console.log.launchAtLogin.enabled" : "console.log.launchAtLogin.disabled", for: resolvedLanguage),
                skin: .airplane,
                status: .success
            )
        } catch {
            refreshLaunchAtLoginStatus()
            appendLog(
                message: LocalizationCatalog.format("console.log.launchAtLogin.failed", for: resolvedLanguage, error.localizedDescription),
                skin: .airplane,
                status: .warn
            )
        }
    }

    func launchFrenzyFromConsole() {
        launchFrenzy(message: LocalizationCatalog.text("console.preset.defaultMessage", for: resolvedLanguage))
    }

    func toggleCommandPalette() {
        commandPaletteController.toggle()
    }

    func closeCommandPalette() {
        commandPaletteController.close()
    }

    func resetCommandPalette() {
        commandPaletteState = CommandPaletteState()
    }

    func setCommandPaletteQuery(_ query: String) {
        commandPaletteState = CommandPaletteState(query: query)
    }

    func performCommandPaletteCommand(_ command: CommandPaletteCommand) {
        let launchMessage = commandPaletteState.launchMessage
        closeCommandPalette()

        switch command.action {
        case .launch(let skin):
            submit(FlightRequest(message: launchMessage, skin: skin, source: .menuBar))
        case .frenzy:
            launchFrenzy(message: launchMessage)
        case .preferences:
            // All settings entry points (gear, Cmd+,, command palette) open the
            // AppKit SettingsWindowController, so route this case there too rather
            // than leaving it a silent no-op for any future caller of this method.
            SettingsWindowController.shared.show()
        case .clearLogs:
            clearLogs()
        case .togglePresentationMode:
            togglePresentationMode()
        }
    }

    func launchFrenzy(message: String) {
        appendLog(message: LocalizationCatalog.text("console.log.frenzy.started", for: resolvedLanguage), skin: .rocket, status: .warn)
        let request = FlightRequest(message: message, skin: .airplane, source: .menuBar)

        for frenzy in FrenzyFlightFactory.makeRequests(from: request) {
            submit(frenzy.request, laneOverride: frenzy.laneOverride)
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            appendLog(message: LocalizationCatalog.text("console.log.frenzy.completed", for: resolvedLanguage), skin: .rocket, status: .success)
        }
    }

    func handle(url: URL) {
        do {
            let request = try FlightTriggerParser.parse(url: url, expectedWebhookPort: port)
            submit(request)
        } catch {
            appendLog(
                message: triggerRejectionMessage(urlString: url.absoluteString, error: error),
                skin: .airplane,
                status: .blocked,
                source: logSource(for: url)
            )
        }
    }

    func handle(urlString: String) {
        guard let url = URL(string: urlString) else {
            appendLog(
                message: triggerRejectionMessage(urlString: urlString, error: FlightTriggerParserError.malformedURLString),
                skin: .airplane,
                status: .blocked,
                source: .unknown
            )
            return
        }
        handle(url: url)
    }

    private func triggerRejectionMessage(urlString: String, error: Error) -> String {
        FlightTriggerRejectionDiagnostic.message(urlString: urlString, error: error)
    }

    func submit(_ request: FlightRequest, laneOverride: Int? = nil, bypassMonitoringPause: Bool = false) {
        // User-initiated flights (e.g. the timer the user set) ignore the manual
        // monitoring pause — that switch only gates passive external triggers. They
        // still respect presentation / screen-share / fullscreen safety below.
        let context = systemContextMonitor.currentContext(
            isMonitoring: bypassMonitoringPause ? true : isMonitoring,
            presentationMode: presentationMode,
            strictUnknownSystemSignals: strictSystemSafety
        )
        let decision = SystemSafetyPolicy.evaluate(context)

        if case .logOnly(let reason) = decision {
            appendLog(message: LocalizationCatalog.format("console.log.blocked", for: resolvedLanguage, request.message, LocalizationCatalog.text(reason.localizationKey, for: resolvedLanguage)), skin: request.skin, status: .blocked, source: request.source)
            return
        }

        guard let screenID = overlayController.show() else {
            appendLog(message: LocalizationCatalog.text("console.log.noDisplay", for: resolvedLanguage), skin: request.skin, status: .warn, source: request.source)
            return
        }
        let result = scheduleBoard.submit(request, on: screenID, laneOverride: laneOverride)
        switch result {
        case .launch(let payload):
            present(payload, status: .success, on: screenID, countsAsPilotFlight: result.countsAsPilotFlight)
        case .queued(let position):
            appendLog(message: LocalizationCatalog.format("console.log.queued", for: resolvedLanguage, request.message, position), skin: request.skin, status: .queued, source: request.source)
        case .overload(let payload):
            present(payload, status: .warn, on: screenID, countsAsPilotFlight: result.countsAsPilotFlight)
        case .suppressed:
            break
        case .queueFull(let limit):
            appendLog(message: LocalizationCatalog.format("console.log.queueFull", for: resolvedLanguage, limit, request.message), skin: request.skin, status: .warn, source: request.source)
        }
    }

    // MARK: - Watch Mode (AI Connect)

    static let watchableSources: [FlightSource] = [.codex, .claudeCode]

    func isWatchConnected(_ source: FlightSource) -> Bool {
        connectedWatchSources.contains(source)
    }

    /// Prompts for folder authorization (pre-pointed at the tool's session folder)
    /// and, on success, starts watching it for completed turns.
    func connectWatch(_ source: FlightSource) {
        let access = folderAccess(for: source)
        guard let url = access.authorize(
            suggestedURL: Self.suggestedWatchURL(for: source),
            message: LocalizationCatalog.text("watch.authorize.message", for: resolvedLanguage),
            prompt: LocalizationCatalog.text("watch.authorize.prompt", for: resolvedLanguage)
        ) else {
            return
        }
        startWatcher(for: source, directory: url)
    }

    func disconnectWatch(_ source: FlightSource) {
        watchers[source]?.stop()
        watchers[source] = nil
        folderAccess(for: source).revoke()
        connectedWatchSources.remove(source)
    }

    private func startWatchersFromStoredGrants() {
        for source in Self.watchableSources {
            let access = folderAccess(for: source)
            guard access.hasStoredGrant, let url = access.resolve() else { continue }
            startWatcher(for: source, directory: url)
        }
    }

    private func startWatcher(for source: FlightSource, directory: URL) {
        watchers[source]?.stop()
        let watcher = SessionWatcher(
            source: source,
            directory: directory,
            makeAdapter: Self.makeWatchAdapter(for: source),
            onCompletions: { [weak self] completions in
                self?.handleWatchCompletions(completions, source: source)
            }
        )
        watchers[source] = watcher
        watcher.start()
        connectedWatchSources.insert(source)
    }

    private func handleWatchCompletions(_ completions: [SessionCompletion], source: FlightSource) {
        for completion in completions {
            // Prefix the project so a flight is identifiable at a glance when
            // several watched projects finish turns at once. The banner keeps the
            // head of the message, so the label survives truncation.
            let message = completion.project.isEmpty
                ? completion.lastAssistantText
                : "\(completion.project) · \(completion.lastAssistantText)"
            submit(FlightRequest(
                message: message,
                skin: .airplane, // fallback; randomizeSkin picks the actual craft
                source: completion.source,
                randomizeSkin: true
            ))
        }
    }

    private func folderAccess(for source: FlightSource) -> SecurityScopedFolderAccess {
        if let existing = folderAccessBySource[source] { return existing }
        let access = SecurityScopedFolderAccess(source: source)
        folderAccessBySource[source] = access
        return access
    }

    private static func makeWatchAdapter(for source: FlightSource) -> () -> SessionCompletionAdapter {
        source == .claudeCode ? { ClaudeSessionAdapter() } : { CodexSessionAdapter() }
    }

    private static func suggestedWatchURL(for source: FlightSource) -> URL {
        let home = realHomeDirectory()
        switch source {
        case .codex: return home.appendingPathComponent(".codex/sessions")
        case .claudeCode: return home.appendingPathComponent(".claude/projects")
        default: return home
        }
    }

    /// The user's real home directory rather than the sandbox container, so the
    /// open panel can pre-point at the actual `~/.codex` / `~/.claude` location.
    private static func realHomeDirectory() -> URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir))
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    func clearLogs() {
        logs.removeAll()
        markAllFlightsRead()
        logStore.clear()
    }

    func copySnippet(_ snippet: String, id: ConsoleCopiedSnippet? = nil) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(snippet, forType: .string)

        guard let id else { return }
        consoleState.markSnippetCopied(id)

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            self?.consoleState.clearCopiedSnippet(id)
        }
    }

    private func present(_ payload: FlightPayload, status: FlightLogEntry.Status, on screenID: String, countsAsPilotFlight: Bool) {
        let themedPayload = payload.applyingSourceAccentColor(sourceAccentColors[payload.source])
        let adjustedPayload = presentationSettings.apply(to: themedPayload)
        store.launch(adjustedPayload, on: screenID)
        appendLog(message: adjustedPayload.message, skin: adjustedPayload.skin, status: status, source: adjustedPayload.source)
        if countsAsPilotFlight {
            stats = stats.recording()
            statsStore.save(stats)
        }
        markFlightUnread(adjustedPayload.id)
    }

    private func flightDidComplete(id: FlightID) {
        guard let completion = scheduleBoard.complete(id: id) else {
            overlayController.hideIdleCanvases(activeScreenIDs: store.activeScreenIDs())
            return
        }

        if let result = completion.result {
            switch result {
            case .launch(let payload):
                present(payload, status: .success, on: completion.screenID, countsAsPilotFlight: result.countsAsPilotFlight)
            case .overload(let payload):
                present(payload, status: .warn, on: completion.screenID, countsAsPilotFlight: result.countsAsPilotFlight)
            case .queued, .suppressed, .queueFull:
                break
            }
        }

        overlayController.hideIdleCanvases(activeScreenIDs: store.activeScreenIDs())
    }

    private func appendLog(
        message: String,
        skin: AircraftSkin,
        status: FlightLogEntry.Status,
        source: FlightSource = .menuBar
    ) {
        logs.insert(FlightLogEntry(message: message, skin: skin, status: status, source: source), at: 0)
        logs = Array(logs.prefix(FlightLogStore.defaultLimit))
        logStore.save(logs)
    }

    private func logSource(for url: URL) -> FlightSource {
        FlightTriggerParser.diagnosticSource(for: url)
    }

    func markAllFlightsRead() {
        unreadTracker.markAllRead()
        hasUnread = unreadTracker.hasUnread
    }

    private func markFlightUnread(_ id: FlightID) {
        unreadTracker.markUnread(id)
        hasUnread = unreadTracker.hasUnread
    }

    private func markFlightAcknowledged(_ id: FlightID) {
        unreadTracker.markAcknowledged(id)
        hasUnread = unreadTracker.hasUnread
    }

    private func persistPreferences() {
        let preferences = FlyByPreferences(
            port: port,
            isMonitoring: isMonitoring,
            presentationSettings: presentationSettings,
            strictSystemSafety: strictSystemSafety,
            sourceAccentColors: sourceAccentColors,
            language: language,
            timerSettings: timerSettings
        )
        preferencesStore.save(preferences)
    }

    private func handleLocalServerLifecycle(_ lifecycle: LocalTriggerServerLifecycle) {
        guard lifecycle.port == port else { return }

        let previousLifecycle = serverLifecycle
        serverLifecycle = lifecycle

        guard case .unavailable(_, let reason) = lifecycle,
              previousLifecycle != lifecycle else {
            return
        }

        appendLog(message: LocalizationCatalog.format("console.log.serverFailed", for: resolvedLanguage, reason), skin: .airplane, status: .warn, source: .webhook)
    }

    private func startLocalServer() {
        do {
            let server = LocalTriggerServer(
                port: port,
                onTrigger: { url in
                    Task { @MainActor in
                        FlightCenter.shared.handle(url: url)
                    }
                },
                onRejected: { requestLine in
                    Task { @MainActor in
                        FlightCenter.shared.appendLog(
                            message: LocalizationCatalog.format("console.log.rejectedRequest", for: FlightCenter.shared.resolvedLanguage, requestLine),
                            skin: .airplane,
                            status: .blocked,
                            source: .webhook
                        )
                    }
                },
                onStateChange: { lifecycle in
                    Task { @MainActor in
                        FlightCenter.shared.handleLocalServerLifecycle(lifecycle)
                    }
                }
            )
            try server.start()
            localServer = server
        } catch {
            handleLocalServerLifecycle(.unavailable(port: port, reason: error.localizedDescription))
        }
    }
}
