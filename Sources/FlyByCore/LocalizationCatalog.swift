import Foundation

/// A single piece of UI copy in both supported languages.
///
/// Both languages are required by the initializer, so a catalog entry can never
/// be added in only one language — bilingual parity is guaranteed by the type,
/// not merely by a test.
public struct LocalizedText: Equatable, Sendable {
    public let zh: String
    public let en: String

    public init(zh: String, en: String) {
        self.zh = zh
        self.en = en
    }

    public func value(for language: ResolvedLanguage) -> String {
        switch language {
        case .chinese:
            return zh
        case .english:
            return en
        }
    }
}

/// The single source of truth for FlyBy's user-facing copy, keyed by semantic
/// identifiers (e.g. `"flight.status.success"`). Core stores only keys; views
/// resolve them against the active `ResolvedLanguage`.
///
/// Not localized (and therefore intentionally absent here): user-supplied
/// banner messages, localhost/`flyby://` endpoints, CLI argument names, and
/// source brand labels (Cursor, VS Code, Claude, …).
public enum LocalizationCatalog {
    public static let entries: [String: LocalizedText] = [
        // Flight log status (Phase 0 sample B)
        "flight.status.success": LocalizedText(zh: "成功", en: "Success"),
        "flight.status.queued": LocalizedText(zh: "排队", en: "Queued"),
        "flight.status.warn": LocalizedText(zh: "警告", en: "Warning"),
        "flight.status.blocked": LocalizedText(zh: "已阻止", en: "Blocked"),

        // Command palette (Phase 0 sample A)
        "palette.launch.title": LocalizedText(zh: "发射航班", en: "Launch Flight"),
        "palette.launch.hint": LocalizedText(
            zh: "用命令面板的消息发射一架纸飞机。",
            en: "Launches a paper plane using the command palette message."
        ),
        "palette.frenzy.title": LocalizedText(zh: "狂欢模式（多机齐发）", en: "Frenzy Mode (Many planes)"),
        "palette.frenzy.hint": LocalizedText(
            zh: "用命令面板的消息发射一小波混合机型。",
            en: "Launches a short burst of mixed aircraft using the command palette message."
        ),
        "palette.settings.title": LocalizedText(zh: "打开偏好设置", en: "Open Preferences"),
        "palette.settings.hint": LocalizedText(
            zh: "打开 FlyBy 设置窗口。",
            en: "Opens the FlyBy Settings window."
        ),
        "palette.present.title": LocalizedText(zh: "切换免打扰（仅记录）", en: "Toggle Do Not Disturb (Log only)"),
        "palette.present.hint": LocalizedText(
            zh: "暂停屏幕上的飞行，这样你共享屏幕时不会有东西冒出来；飞行仅记录到日志。",
            en: "Pauses on-screen flights so nothing appears while you share your screen; flights are recorded as logs only."
        ),
        "palette.clear.title": LocalizedText(zh: "清空历史日志", en: "Clear History Logs"),
        "palette.clear.hint": LocalizedText(
            zh: "清空当天可见的飞行日志历史。",
            en: "Clears today's visible flight log history."
        ),

        // Command palette chrome (Phase 0 sample A)
        "palette.search.placeholder": LocalizedText(zh: "输入命令或搜索…", en: "Type a command or search..."),
        "palette.search.help": LocalizedText(
            zh: "搜索 FlyBy 命令，或输入要发射的消息，回车运行第一项匹配。",
            en: "Search FlyBy commands or type a launch message, then press Return to run the first match."
        ),
        "palette.search.label": LocalizedText(zh: "命令面板搜索", en: "Command palette search"),
        "palette.search.hint": LocalizedText(
            zh: "输入命令名或要发射的消息，回车运行第一项匹配。",
            en: "Type a command name or launch message, then press Return to run the first match."
        ),
        "palette.close.label": LocalizedText(zh: "关闭命令面板", en: "Close command palette"),
        "palette.close.hint": LocalizedText(
            zh: "关闭这个瞬态命令面板，不运行任何命令。",
            en: "Closes the transient command palette without running a command."
        ),
        "palette.empty.title": LocalizedText(zh: "未找到命令。", en: "No commands found."),
        "palette.empty.help": LocalizedText(zh: "没有命令匹配当前搜索。", en: "No commands match the current search."),
        "palette.empty.label": LocalizedText(zh: "未找到命令", en: "No commands found"),
        "palette.empty.hint": LocalizedText(zh: "试试 Launch、Frenzy、Settings 或 Clear。", en: "Try Launch, Frenzy, Settings, or Clear."),
        "palette.row.firstMatch": LocalizedText(zh: "第一项匹配", en: "First match"),
        "palette.row.available": LocalizedText(zh: "可用命令", en: "Available command"),

        // Language setting (Phase 0 step 4)
        "settings.language.label": LocalizedText(zh: "语言", en: "Language"),
        "settings.language.option.system": LocalizedText(zh: "跟随系统", en: "Follow System"),
        "settings.language.option.chinese": LocalizedText(zh: "中文", en: "中文"),
        "settings.language.option.english": LocalizedText(zh: "English", en: "English"),

        // Settings tab labels (Phase 1)
        "settings.tab.appearance": LocalizedText(zh: "视觉", en: "Appearance"),
        "settings.tab.engine": LocalizedText(zh: "引擎", en: "Engine"),
        "settings.tab.snippets": LocalizedText(zh: "咒语", en: "Snippets"),
        "settings.tab.about": LocalizedText(zh: "关于", en: "About"),
        "about.version": LocalizedText(zh: "版本 %@（构建 %@）", en: "Version %@ (build %@)"),
        "about.tagline": LocalizedText(zh: "AI 任务一完工，飞机就带着横幅飞过你的屏幕。", en: "When your AI task finishes, a plane flies across your screen with a banner."),
        "about.privacy": LocalizedText(zh: "FlyBy 不读取你的专注/勿扰状态，一切都在本机本地完成。", en: "FlyBy never reads your Focus status — everything runs locally on your Mac."),
        "about.support": LocalizedText(zh: "联系支持 / 反馈", en: "Contact support & feedback"),
        "about.support.help": LocalizedText(zh: "给 FlyBy 支持发邮件。", en: "Email FlyBy support."),

        // Flight speed labels (Phase 1)
        "speed.relaxed": LocalizedText(zh: "悠哉巡航", en: "Relaxed"),
        "speed.standard": LocalizedText(zh: "标准航班", en: "Standard"),
        "speed.supersonic": LocalizedText(zh: "超音速", en: "Supersonic"),

        // Flight scale labels (Phase 1)
        "scale.small": LocalizedText(zh: "小", en: "Small"),
        "scale.medium": LocalizedText(zh: "中", en: "Medium"),
        "scale.large": LocalizedText(zh: "大", en: "Large"),
        "scale.random": LocalizedText(zh: "随机", en: "Random"),

        // Settings · Appearance (Phase 1)
        "settings.appearance.speed.label": LocalizedText(zh: "飞行速度", en: "Flight Speed"),
        "settings.appearance.speed.hint": LocalizedText(zh: "控制 FlyBy 飞行器横穿屏幕的快慢。", en: "Controls how quickly FlyBy aircraft cross the screen."),
        "settings.appearance.speed.help": LocalizedText(zh: "速度调整应用于后续飞行，并保留原型的缓动曲线。", en: "Speed changes apply to future flights while keeping the prototype easing curves."),
        "settings.appearance.scale.label": LocalizedText(zh: "尺寸", en: "Scale"),
        "settings.appearance.scale.a11yLabel": LocalizedText(zh: "飞行尺寸", en: "Flight Scale"),
        "settings.appearance.scale.hint": LocalizedText(zh: "设置后续飞行器与横幅的大小。", en: "Sets the aircraft and banner size for future flights."),
        "settings.appearance.scale.help": LocalizedText(zh: "选择后续飞行器和横幅在透明覆盖层上的显示大小。", en: "Choose how large future aircraft and banners appear on the transparent overlay."),
        "settings.appearance.presentation.label": LocalizedText(zh: "免打扰", en: "Do Not Disturb"),
        "settings.appearance.presentation.caption": LocalizedText(zh: "投屏 / 演示 / 录屏时暂停飞行，触发只记日志、不被打断。", en: "Pauses flights while you present, share, or record your screen — triggers are logged, never interrupting."),
        "settings.appearance.presentation.hint": LocalizedText(zh: "开启后，共享屏幕时暂停覆盖层飞行。", en: "When on, overlay flights pause while you share your screen."),
        "settings.appearance.presentation.help.on": LocalizedText(zh: "免打扰开启：共享屏幕时不会有飞行打扰，触发仍记录为日志。", en: "Do Not Disturb on: no flights interrupt while you share; triggers are still logged."),
        "settings.appearance.presentation.help.off": LocalizedText(zh: "免打扰关闭：飞行正常显示。投屏前打开即可静音。", en: "Do Not Disturb off: flights show normally. Turn it on before screen sharing to stay quiet."),

        // Common state words (Phase 1; on/off/empty added in Phase 2B)
        "common.enabled": LocalizedText(zh: "已开启", en: "Enabled"),
        "common.disabled": LocalizedText(zh: "已关闭", en: "Disabled"),
        "common.custom": LocalizedText(zh: "自定义", en: "custom"),
        "common.default": LocalizedText(zh: "默认", en: "default"),
        "common.on": LocalizedText(zh: "开", en: "On"),
        "common.off": LocalizedText(zh: "关", en: "Off"),
        "common.empty": LocalizedText(zh: "空", en: "Empty"),

        // Settings · Source Colors (Phase 1 / P1-A2). Format args are brand names
        // (never translated) and counts; order is identical across zh/en.
        "settings.sourceColors.section": LocalizedText(zh: "来源配色", en: "Source Colors"),
        "settings.sourceColors.item.help": LocalizedText(
            zh: "%@ 飞行使用这个%@颜色（飞行器、横幅、控制台徽标）。",
            en: "%@ flights use this %@ color for aircraft, banners, and console badges."
        ),
        "settings.sourceColors.item.a11yLabel": LocalizedText(zh: "%@ 来源配色", en: "%@ source color"),
        "settings.sourceColors.item.a11yHint": LocalizedText(
            zh: "设置 %@ 触发时飞行器、横幅与控制台徽标的颜色。",
            en: "Sets the aircraft, banner, and console badge color for %@ triggers."
        ),
        "settings.sourceColors.item.a11yValue": LocalizedText(zh: "%@，%@", en: "%@, %@"),
        "settings.sourceColors.value.custom": LocalizedText(zh: "自定义配色", en: "Custom color"),
        "settings.sourceColors.value.default": LocalizedText(zh: "默认配色", en: "Default color"),
        "settings.sourceColors.reset.a11yLabel": LocalizedText(zh: "重置 %@ 配色", en: "Reset %@ color"),
        "settings.sourceColors.reset.help.default": LocalizedText(zh: "%@ 已在使用默认配色", en: "%@ is already using its default color"),
        "settings.sourceColors.reset.a11yHint": LocalizedText(zh: "将 %@ 恢复为 FlyBy 默认来源配色。", en: "Restores %@ to its default FlyBy source color."),
        "settings.sourceColors.resetAll.label": LocalizedText(zh: "重置全部来源配色", en: "Reset All Source Colors"),
        "settings.sourceColors.resetAll.help.empty": LocalizedText(zh: "所有来源配色都在使用默认值", en: "All Source Colors are using defaults"),
        "settings.sourceColors.resetAll.help.action": LocalizedText(zh: "把每个来源配色重置为 FlyBy 默认强调色", en: "Reset every Source Color to the default FlyBy accent"),
        "settings.sourceColors.resetAll.a11yLabel": LocalizedText(zh: "重置所有来源配色", en: "Reset all source colors"),
        "settings.sourceColors.resetAll.a11yHint": LocalizedText(
            zh: "把每个工具专属来源配色恢复为 FlyBy 默认强调色。",
            en: "Restores every tool-specific Source Color to its default FlyBy accent."
        ),
        "settings.sourceColors.resetAll.value.none": LocalizedText(zh: "无自定义配色", en: "No custom colors"),
        "settings.sourceColors.resetAll.value.count": LocalizedText(zh: "%lld 个自定义配色", en: "%lld custom colors"),

        // Settings · Engine (Phase 1 / P1-B). Language picker localized in Phase 0.
        "settings.engine.launchAtLogin.label": LocalizedText(zh: "开机自启", en: "Launch at Login"),
        "settings.engine.launchAtLogin.hint": LocalizedText(
            zh: "用 macOS ServiceManagement，让 FlyBy 在你登录后作为菜单栏 App 启动。",
            en: "Uses macOS ServiceManagement to start FlyBy as a menu bar app after you sign in."
        ),
        "settings.engine.launchAtLogin.help": LocalizedText(zh: "登录后自动以菜单栏 App 启动 FlyBy。", en: "Start FlyBy automatically as a menu bar app after login."),
        "settings.engine.strictSafety.label": LocalizedText(zh: "严格安全", en: "Strict Safety"),
        "settings.engine.strictSafety.hint": LocalizedText(
            zh: "当 FlyBy 无法确认专注模式、全屏或屏幕共享状态时，把触发只记入日志。",
            en: "Routes triggers to logs only when FlyBy cannot verify Focus, fullscreen, or screen-sharing context."
        ),
        "settings.engine.strictSafety.help": LocalizedText(zh: "无法识别的 macOS 安全信号将被记入日志而非播放动画。", en: "Unknown macOS safety signals will be logged instead of animated."),
        "settings.engine.port.label": LocalizedText(zh: "端口", en: "Port"),
        "settings.engine.port.a11yLabel": LocalizedText(zh: "本地 webhook 端口", en: "Local webhook port"),
        "settings.engine.port.hint": LocalizedText(
            zh: "设置 FlyBy 触发用的 localhost 端口。修改会重启本地监听并更新代码片段。",
            en: "Sets the localhost port for FlyBy triggers. Changing it restarts the local listener and updates snippets."
        ),
        "settings.engine.port.a11yValue": LocalizedText(zh: "端口 %lld", en: "Port %lld"),
        "settings.engine.port.help": LocalizedText(
            zh: "本地 webhook 端口。低于 %lld 的端口被 macOS 保留。修改端口会重启 FlyBy 的本地监听。",
            en: "Local webhook port. Ports below %lld are reserved by macOS. Changing the port restarts FlyBy's local listener."
        ),
        "settings.engine.cli.a11yLabel": LocalizedText(zh: "复制 CLI 安装命令", en: "Copy CLI install command"),
        "settings.engine.cli.hint": LocalizedText(
            zh: "复制一条由你自己运行的终端命令。FlyBy 绝不替你执行安装命令。",
            en: "Copies a user-run Terminal command. FlyBy never executes the install command for you."
        ),
        "settings.engine.cli.help.available": LocalizedText(zh: "复制终端安装命令", en: "Copy Terminal install command"),
        "settings.engine.cli.help.missing": LocalizedText(zh: "缺少随附的 CLI 辅助工具", en: "Bundled CLI helper is missing"),
        "settings.engine.caption.strictSafety": LocalizedText(
            zh: "当无法确认 macOS 上下文信号时，严格安全会切换为仅记录日志。",
            en: "Strict safety switches to log-only when macOS context signals cannot be verified."
        ),
        "settings.engine.caption.terminalBridge": LocalizedText(zh: "可选的终端桥接", en: "Optional Terminal bridge"),

        // Menu bar console & app commands (Phase 2A). "FlyBy" in the command
        // menu title is the brand name and stays untranslated.
        "menu.tab.timer": LocalizedText(zh: "定时", en: "Timer"),
        "menu.tab.launch": LocalizedText(zh: "发射", en: "Launch"),
        "menu.tab.hooks": LocalizedText(zh: "钩子", en: "Hooks"),
        "menu.tab.logs": LocalizedText(zh: "日志", en: "Logs"),
        "menu.tab.stats": LocalizedText(zh: "统计", en: "Stats"),
        "menu.tab.picker.help": LocalizedText(
            zh: "在 FlyBy 控制台的发射、钩子、日志与统计之间切换。",
            en: "Switch between Launch, Hooks, Logs, and Stats in the FlyBy console."
        ),
        "menu.tab.picker.label": LocalizedText(zh: "控制台分区", en: "Console section"),
        "menu.tab.picker.hint": LocalizedText(
            zh: "在发射、钩子、日志和统计视图之间切换。",
            en: "Switches between Launch, Hooks, Logs, and Stats views."
        ),
        "menu.settings.open": LocalizedText(zh: "打开设置", en: "Open Settings"),
        "console.settings.general": LocalizedText(zh: "通用", en: "General"),
        "console.settings.appearance": LocalizedText(zh: "外观", en: "Appearance"),
        "console.settings.advanced": LocalizedText(zh: "高级", en: "Advanced"),
        "console.settings.fullSettings": LocalizedText(zh: "打开完整设置", en: "Open Full Settings"),
        "menu.quit": LocalizedText(zh: "退出 FlyBy", en: "Quit FlyBy"),
        "menu.home.timer": LocalizedText(zh: "返回定时器", en: "Back to Timer"),
        "menu.nav.timer": LocalizedText(zh: "计时", en: "Timer"),
        "menu.nav.history": LocalizedText(zh: "历史", en: "History"),
        "menu.nav.connect": LocalizedText(zh: "接入", en: "Connect"),
        "menu.nav.settings": LocalizedText(zh: "设置", en: "Settings"),
        "menu.nav.selected": LocalizedText(zh: "已选中", en: "Selected"),
        "menu.more.tools": LocalizedText(zh: "More", en: "More"),
        "menu.more.launch": LocalizedText(zh: "Launch", en: "Launch"),
        "menu.more.stats": LocalizedText(zh: "Stats", en: "Stats"),
        "menu.statusItem.idle": LocalizedText(zh: "FlyBy", en: "FlyBy"),
        "menu.statusItem.unread": LocalizedText(zh: "FlyBy，有未读飞行", en: "FlyBy, unread flights"),
        "menu.command.settings": LocalizedText(zh: "FlyBy 设置…", en: "FlyBy Settings..."),
        "menu.command.palette": LocalizedText(zh: "命令面板", en: "Command Palette"),

        // Launch tab first-run onboarding card (shows until the first flight;
        // bridges "test flight" to "hook up your AI tool"). Brand names stay.
        "console.control.onboarding.title": LocalizedText(
            zh: "想让 AI 完工时自动起飞？",
            en: "Want flights to launch automatically when your AI finishes?"
        ),
        "console.control.onboarding.help": LocalizedText(
            zh: "打开钩子页复制接入咒语。首次起飞后这张卡片会自动消失。",
            en: "Opens the Hooks tab with copy-paste spells. This card disappears after your first flight."
        ),

        // Console · Launch tab (Phase 2 redesign): test-flight preview + frenzy.
        "console.control.aircraft.caption": LocalizedText(zh: "挑一架，点一下看它飞过屏幕。", en: "Pick one — tap to watch it fly across your screen."),
        "console.control.preview.message": LocalizedText(zh: "🎉 试飞成功！", en: "🎉 Test flight!"),
        "console.control.aircraft.plane.title": LocalizedText(zh: "纸飞机", en: "Paper Plane"),
        "console.control.aircraft.plane.help": LocalizedText(
            zh: "流畅横向滑过的纸飞机，拖着完成通知横幅",
            en: "Sleek lateral paper airplane dragging complete notification banner"
        ),
        "console.control.aircraft.rocket.title": LocalizedText(zh: "火箭", en: "Rocket"),
        "console.control.aircraft.rocket.help": LocalizedText(
            zh: "动力火箭垂直拔升，喷着尾烟",
            en: "Power rocket vertically shooting upward with smoke exhaust"
        ),
        "console.control.aircraft.a11yLabel": LocalizedText(zh: "发射%@", en: "Launch %@"),
        "console.control.gallery.title": LocalizedText(zh: "可用机型", en: "AVAILABLE AIRCRAFT"),
        "console.control.gallery.subtitle": LocalizedText(
            zh: "发射时随机出现，带来视觉变化。",
            en: "Randomly selected upon launch to create visual variety."
        ),
        "console.control.frenzy.title": LocalizedText(zh: "多引擎齐发", en: "Multi-Engine Launch"),
        "console.control.frenzy.help": LocalizedText(
            zh: "发射一小波横跨多条航道的庆祝飞行。",
            en: "Launch a short celebratory burst across multiple lanes."
        ),
        "console.control.frenzy.a11yHint": LocalizedText(
            zh: "发射一小波横跨多条航道的混合机型庆祝飞行。",
            en: "Launches a short celebratory burst of mixed aircraft across multiple lanes."
        ),
        "console.control.monitoring.paused": LocalizedText(zh: "监控已暂停", en: "Monitoring Paused"),
        "console.control.monitoring.pausedDetail": LocalizedText(zh: "触发仅记录日志", en: "Triggers log only"),
        // Header status chip doubles as the monitoring master toggle (Phase 2).
        "console.header.monitoring.help.live": LocalizedText(zh: "监控运行中 · 点击暂停", en: "Monitoring live · click to pause"),
        "console.header.monitoring.help.paused": LocalizedText(zh: "已暂停 · 点击恢复监控", en: "Paused · click to resume monitoring"),
        "console.header.monitoring.a11yHint": LocalizedText(zh: "点按切换 FlyBy 监控开关。", en: "Activates to toggle FlyBy monitoring."),
        // Console · Hooks tab chrome (Phase 2B-2). Snippet card titles,
        // subtitles, and copy-button chrome ship with the spell templates in
        // Phase 3; live status values (CLI bridge, server) stay in Core
        // until Phase 2C.
        "console.hooks.status.local": LocalizedText(zh: "本地服务器", en: "Local.Server"),
        "console.hooks.status.cli": LocalizedText(zh: "CLI 桥接", en: "CLI bridge"),
        "console.hooks.status.help.active": LocalizedText(zh: "%@ 运行中：%@", en: "%@ active: %@"),
        "console.hooks.status.help.inactive": LocalizedText(zh: "%@ 未运行：%@", en: "%@ inactive: %@"),
        "console.hooks.status.a11yValue.active": LocalizedText(zh: "%@，运行中", en: "%@, Active"),
        "console.hooks.status.a11yValue.inactive": LocalizedText(zh: "%@，未运行", en: "%@, Inactive"),
        "console.hooks.status.a11yHint": LocalizedText(
            zh: "显示这个 FlyBy 集成当前是否可用。",
            en: "Shows whether this FlyBy integration is currently available."
        ),
        "console.hooks.webhookTest.title": LocalizedText(zh: "试运行一次", en: "Send a test webhook"),
        "console.hooks.webhookTest.help": LocalizedText(
            zh: "用当前 webhook 端口发送一次经解析器的本地测试触发。",
            en: "Send a local parser-backed test trigger using the current webhook port."
        ),
        "console.hooks.webhookTest.a11yHint": LocalizedText(
            zh: "通过 FlyBy 的解析器发送一次 localhost webhook，并发射一枚火箭测试飞行。",
            en: "Sends a localhost webhook through FlyBy's parser and launches a rocket test flight."
        ),
        "console.connect.title": LocalizedText(zh: "接入", en: "Connect"),
        "console.connect.subtitle": LocalizedText(
            zh: "让其他应用也能触发飞行。",
            en: "Let other apps send a flight."
        ),
        "watch.connect.title": LocalizedText(
            zh: "AI 跑完自动起飞（监控会话）",
            en: "Auto-fly when your AI finishes (watch sessions)"
        ),
        "watch.connect.subtitle": LocalizedText(
            zh: "连接后，当 AI 会话完成时自动发送飞行。",
            en: "Once connected, FlyBy flies when your AI finishes a session."
        ),
        "watch.connect.status.connected": LocalizedText(zh: "已连接 · 监控中", en: "Connected · watching"),
        "watch.connect.status.disconnected": LocalizedText(zh: "未连接", en: "Not connected"),
        "watch.connect.action.connect": LocalizedText(zh: "连接", en: "Connect"),
        "watch.connect.action.disconnect": LocalizedText(zh: "断开", en: "Disconnect"),
        "watch.testFlight": LocalizedText(zh: "试飞一发", en: "Test flight"),
        "watch.testFlight.message": LocalizedText(zh: "试飞成功！", en: "Test flight complete!"),
        "watch.authorize.message": LocalizedText(
            zh: "授权 FlyBy 只读访问该文件夹，用于在 AI 跑完时自动起飞。仅本地读取，绝不外传。",
            en: "Authorize FlyBy to read this folder so it can fly when your AI finishes. Read-only, and never sent anywhere."
        ),
        "watch.authorize.prompt": LocalizedText(zh: "授权", en: "Authorize"),
        "console.connect.optional": LocalizedText(zh: "可选", en: "Optional"),
        "console.connect.action.copy": LocalizedText(zh: "复制", en: "Copy"),
        "console.connect.action.copied": LocalizedText(zh: "已复制", en: "Copied"),
        "console.connect.source.claudeCode.title": LocalizedText(zh: "Claude Code", en: "Claude Code"),
        "console.connect.source.claudeCode.status": LocalizedText(zh: "就绪", en: "Ready"),
        "console.connect.source.cli.title": LocalizedText(zh: "CLI", en: "CLI"),
        "console.connect.source.cli.installed": LocalizedText(zh: "已安装", en: "Installed"),
        "console.connect.source.webhook.title": LocalizedText(zh: "Webhook", en: "Webhook"),
        "console.connect.source.webhook.detail": LocalizedText(zh: "localhost :%@", en: "localhost :%@"),
        "console.connect.source.shortcuts.title": LocalizedText(zh: "Shortcuts", en: "Shortcuts"),
        "console.connect.source.shortcuts.status": LocalizedText(zh: "即将推出", en: "Coming later"),
        "console.connect.detail.title": LocalizedText(zh: "更多接入方式", en: "More ways to connect"),
        "console.connect.detail.subtitle": LocalizedText(
            zh: "为其他工具复制接入片段。",
            en: "Copy a snippet for other tools."
        ),
        "console.connect.row.copy.help": LocalizedText(zh: "复制 %@", en: "Copy %@"),
        "console.connect.row.open.help": LocalizedText(zh: "打开 %@", en: "Open %@"),
        "console.connect.row.locked.help": LocalizedText(zh: "%@ 即将推出", en: "%@ is coming later"),
        "console.connect.row.a11y.copy": LocalizedText(zh: "%@,%@,可复制", en: "%@, %@, copy available"),
        "console.connect.row.a11y.open": LocalizedText(zh: "%@,%@", en: "%@, %@"),
        "console.connect.row.a11y.locked": LocalizedText(zh: "%@,%@", en: "%@, %@"),

        // Console · Logs tab chrome (Phase 2B-3). Row content was localized
        // in Phase 0; count help keeps the English singular/plural split via
        // two keys, args are (count, retention days) in both languages.
        "console.history.title": LocalizedText(zh: "历史", en: "History"),
        "console.history.today": LocalizedText(zh: "今天", en: "Today"),
        "console.history.empty.title": LocalizedText(zh: "还没有飞行记录", en: "No flights yet"),
        "console.history.empty.subtitle": LocalizedText(
            zh: "发送一次测试飞行就能在这里看到。",
            en: "Send a test flight to see one here."
        ),
        "console.history.milestones": LocalizedText(zh: "里程碑", en: "Milestones"),
        "console.history.totalFlights": LocalizedText(zh: "%lld 次飞行", en: "%lld flights"),
        "console.history.streak": LocalizedText(zh: "连续 %lld 天", en: "%lld day streak"),
        "console.history.totalFlights.label": LocalizedText(zh: "次飞行", en: "flights"),
        "console.history.streak.label": LocalizedText(zh: "连续天数", en: "day streak"),
        "console.history.clear": LocalizedText(zh: "清空历史", en: "Clear History"),
        "console.logs.title": LocalizedText(zh: "飞行日志", en: "Flight Log"),
        "console.logs.count": LocalizedText(zh: "%lld 条事件", en: "%lld Events"),
        "console.logs.count.a11yLabel": LocalizedText(zh: "飞行日志事件数", en: "Flight log event count"),
        "console.logs.count.help.one": LocalizedText(
            zh: "共 %lld 条飞行日志事件，来自最近 %lld 天。",
            en: "%lld recent flight log event from the last %lld days."
        ),
        "console.logs.count.help.many": LocalizedText(
            zh: "共 %lld 条飞行日志事件，来自最近 %lld 天。",
            en: "%lld recent flight log events from the last %lld days."
        ),
        "console.logs.empty.title": LocalizedText(zh: "等待首次发射序列…", en: "Awaiting first launch sequence..."),
        "console.logs.empty.help": LocalizedText(
            zh: "FlyBy 收到第一次本地触发后，飞行历史会出现在这里。",
            en: "Flight history will appear here after FlyBy receives its first local trigger."
        ),
        "console.logs.empty.a11yLabel": LocalizedText(zh: "暂无飞行日志", en: "No flight logs yet"),
        "console.logs.empty.a11yHint": LocalizedText(
            zh: "首次发射后，FlyBy 会在这里显示最近的触发历史。",
            en: "FlyBy will show recent trigger history here after the first launch."
        ),

        // Console · Stats tab (Phase 2B-4). Achievement progress subtitles
        // keep the fixed /10 and /5 caps inside the string; the single %lld
        // argument is the clamped progress count.
        "console.stats.total.title": LocalizedText(zh: "飞行触发总数", en: "Total flight triggers"),
        "console.stats.streak.title": LocalizedText(zh: "多巴胺连胜", en: "Dopamine streak"),
        "console.stats.card.help": LocalizedText(zh: "%@：%@", en: "%@: %@"),
        "console.stats.achievements.section": LocalizedText(zh: "飞行员成就", en: "Pilot Achievements"),
        "console.stats.achievement.firstTakeoff.title": LocalizedText(zh: "首次起飞", en: "First Takeoff"),
        "console.stats.achievement.firstTakeoff.subtitle": LocalizedText(
            zh: "成功调度一次飞行（已完成）",
            en: "Successful flight dispatch (Completed)"
        ),
        "console.stats.achievement.architect.title": LocalizedText(zh: "多巴胺建筑师", en: "Dopamine Architect"),
        "console.stats.achievement.architect.subtitle": LocalizedText(
            zh: "生成 10 个以上飞行器通知（%lld/10）",
            en: "Spawn 10 or more aircraft notifications (%lld/10)"
        ),
        "console.stats.achievement.commander.title": LocalizedText(zh: "FlyBy 指挥官（狂欢）", en: "FlyBy Commander (frenzy)"),
        "console.stats.achievement.commander.subtitle": LocalizedText(
            zh: "在连续工作流上指挥多引擎齐发（%lld/5）",
            en: "Command multi-engine launches on continuous workflow (%lld/5)"
        ),
        "console.stats.achievement.unlocked": LocalizedText(zh: "已解锁", en: "Unlocked"),
        "console.stats.achievement.locked": LocalizedText(zh: "未解锁", en: "Locked"),
        "console.stats.achievement.summary": LocalizedText(zh: "%@：%@。%@", en: "%@: %@. %@"),
        "console.stats.footer": LocalizedText(
            zh: "专注、完成、发射——不离开你的工作流。",
            en: "Focus, finish, and launch without leaving your workflow."
        ),

        // Console · default banner for frenzy / preview launches (resolved at
        // launch time). Tool names stay untranslated.
        "console.preset.defaultMessage": LocalizedText(zh: "生产构建全绿通过！🟢", en: "Production build passed green! 🟢"),

        // System log messages (Phase 2E, decision D-1=B). Resolved at write
        // time into the persisted FlightLogEntry.message — entries keep the
        // language they were created in. Diagnostic arguments (server
        // failure reasons, rejected request lines, OS error descriptions)
        // are interpolated untranslated; sanitized trigger-rejection
        // diagnostics stay English entirely (decision Q4).
        "console.log.presentation.on": LocalizedText(zh: "免打扰已开启——飞行仅记录日志。", en: "Do Not Disturb on - flights log only."),
        "console.log.presentation.off": LocalizedText(zh: "免打扰已关闭。", en: "Do Not Disturb off."),
        "console.log.port.rejected": LocalizedText(zh: "已拒绝无效的 localhost 端口：%lld", en: "Rejected invalid localhost port: %lld"),
        "console.log.port.changed": LocalizedText(zh: "本地服务器端口已从 %lld 改为 %lld。", en: "Local server port changed from %lld to %lld."),
        "console.log.launchAtLogin.enabled": LocalizedText(zh: "开机自启已开启。", en: "Launch at Login enabled."),
        "console.log.launchAtLogin.disabled": LocalizedText(zh: "开机自启已关闭。", en: "Launch at Login disabled."),
        "console.log.launchAtLogin.failed": LocalizedText(zh: "开机自启设置失败：%@", en: "Launch at Login failed: %@"),
        "console.log.frenzy.started": LocalizedText(zh: "多引擎齐发启动。", en: "Multi-engine launch started."),
        "console.log.frenzy.completed": LocalizedText(zh: "多引擎齐发顺利完成。", en: "Multi-engine launch completed cleanly."),
        "console.log.noDisplay": LocalizedText(zh: "没有可用于飞行覆盖层的显示器。", en: "No available display for flight overlay."),
        "console.log.queued": LocalizedText(zh: "%@ 已排队（#%lld）", en: "%@ queued (#%lld)"),
        "console.log.queueFull": LocalizedText(zh: "飞行队列已满（%lld 条排队中）；已丢弃：%@", en: "Flight queue full (%lld queued); dropped: %@"),
        "console.log.serverFailed": LocalizedText(zh: "本地服务器故障：%@", en: "Local server failed: %@"),
        "console.log.rejectedRequest": LocalizedText(zh: "已拒绝不支持的 localhost 请求：%@", en: "Rejected unsupported localhost request: %@"),
        "console.log.blocked": LocalizedText(zh: "%@——%@", en: "%@ - %@"),

        // Safety block reasons shown inside blocked-flight log entries
        // (SafetyBlockReason.localizationKey, Phase 2E).
        "safety.reason.monitoringPaused": LocalizedText(zh: "动画已拦截：监控处于暂停。", en: "Animation blocked: monitoring is paused."),
        "safety.reason.presentationMode": LocalizedText(zh: "动画已拦截：免打扰开启中。", en: "Animation blocked: Do Not Disturb is on."),
        "safety.reason.focusMode": LocalizedText(zh: "动画已拦截：专注模式激活中。", en: "Animation blocked: Focus mode is active."),
        "safety.reason.screenSharing": LocalizedText(zh: "动画已拦截：疑似正在屏幕共享。", en: "Animation blocked: screen sharing appears active."),
        "safety.reason.fullscreen": LocalizedText(zh: "动画已拦截：疑似处于全屏场景。", en: "Animation blocked: fullscreen context appears active."),
        "safety.reason.contextUnknown": LocalizedText(zh: "动画已拦截：严格安全已开启且系统上下文未知。", en: "Animation blocked: strict system safety is enabled and context is unknown."),

        // Console header status (Phase 2C-1). Constructed with the active
        // language inside FlightCenter's computed property, so it re-resolves
        // live on language change. The detail/a11y payload is the lifecycle
        // display text, localized via server.lifecycle.* since Phase 2C-3.
        // The paused title/detail reuse console.control.monitoring.* keys.
        "menu.status.ready": LocalizedText(zh: "就绪", en: "Ready"),
        "menu.status.flying": LocalizedText(zh: "飞行中", en: "Flying"),
        "menu.status.paused": LocalizedText(zh: "已暂停", en: "Paused"),
        "menu.status.starting": LocalizedText(zh: "启动中", en: "Starting"),
        "menu.status.needsAttention": LocalizedText(zh: "需要注意", en: "Needs Attention"),
        "console.header.paused.a11y": LocalizedText(zh: "FlyBy 监控已暂停。触发仅记录日志。", en: "FlyBy monitoring paused. Triggers log only."),
        "console.header.unavailable.title": LocalizedText(zh: "服务器不可用", en: "Server Unavailable"),
        "console.header.unavailable.a11y": LocalizedText(zh: "FlyBy 服务器不可用。%@。", en: "FlyBy server unavailable. %@."),
        "console.header.active.title": LocalizedText(zh: "FlyBy 控制台", en: "FlyBy Controller"),
        "console.header.active.a11y": LocalizedText(zh: "FlyBy 监控运行中。%@。", en: "FlyBy monitoring active. %@."),
        "console.header.starting.title": LocalizedText(zh: "引擎启动中", en: "Starting Engine"),
        "console.header.starting.a11y": LocalizedText(zh: "FlyBy 服务器启动中。%@。", en: "FlyBy server starting. %@."),

        // CLI bridge status (Phase 2C-2). CLIBridgeStatus caches filesystem
        // facts; these strings derive at read time via language-taking
        // accessors, so views re-resolve on language change without a
        // refresh. Format argument is the destination path (untranslated).
        "cli.bridge.button.missing": LocalizedText(zh: "CLI 辅助工具缺失", en: "CLI Helper Missing"),
        "cli.bridge.button.copied": LocalizedText(zh: "已复制终端命令", en: "Copied Terminal Command"),
        "cli.bridge.button.reinstall": LocalizedText(zh: "复制终端重装命令", en: "Copy Terminal Reinstall Command"),
        "cli.bridge.button.install": LocalizedText(zh: "复制终端安装命令", en: "Copy Terminal Install Command"),
        "cli.bridge.button.repoint": LocalizedText(zh: "复制终端重指向命令", en: "Copy Terminal Repoint Command"),
        "cli.bridge.value.installed": LocalizedText(zh: "已安装", en: "installed"),
        "cli.bridge.value.copyCmd": LocalizedText(zh: "复制命令", en: "copy cmd"),
        "cli.bridge.value.missing": LocalizedText(zh: "缺失", en: "missing"),
        "cli.bridge.value.conflict": LocalizedText(zh: "冲突", en: "conflict"),
        "cli.bridge.detail.installed": LocalizedText(
            zh: "可选终端桥接已安装：%@ 指向本 App 内置的辅助工具。",
            en: "Optional Terminal bridge installed: %@ targets this app's bundled helper."
        ),
        "cli.bridge.detail.bundledOnly": LocalizedText(
            zh: "可选终端桥接已就绪。复制命令后自己在终端里运行；FlyBy 绝不替你执行安装命令。没有它，App 仍可通过菜单栏、localhost webhook 和 URL scheme 工作。",
            en: "Optional Terminal bridge is ready. Copy the command and run it yourself in Terminal. FlyBy never runs the install command for you. The app still works through the menu bar, localhost webhook, and URL scheme."
        ),
        "cli.bridge.detail.missing": LocalizedText(
            zh: "可选终端桥接不可用：此 App 构建缺少内置 CLI 辅助工具。",
            en: "Optional Terminal bridge unavailable: bundled CLI helper is missing from this app build."
        ),
        "cli.bridge.detail.conflict": LocalizedText(
            zh: "可选终端桥接冲突：%@ 已指向其他位置。复制命令后自己在终端里运行以重新指向；FlyBy 绝不替你执行安装命令。",
            en: "Optional Terminal bridge conflict: %@ already points somewhere else. Copy the command and run it yourself in Terminal to repoint it. FlyBy never runs the install command for you."
        ),

        // Local trigger server lifecycle (Phase 2C-3). FlightCenter stores
        // the lifecycle case; display text derives at read time. The %lld
        // argument is the port. Unavailable reasons stay English (Q4).
        "server.lifecycle.starting": LocalizedText(zh: "启动中 · 端口 %lld", en: "Starting :%lld"),
        "server.lifecycle.restarting": LocalizedText(zh: "重启中 · 端口 %lld", en: "Restarting :%lld"),
        "server.lifecycle.listening": LocalizedText(zh: "待命中 · 端口 %lld", en: "Listening :%lld"),
        "server.lifecycle.unavailable": LocalizedText(zh: "端口 %lld 不可用", en: "Port %lld unavailable"),
        "server.lifecycle.stopped": LocalizedText(zh: "已停止 · 端口 %lld", en: "Stopped :%lld"),

        // Launch-at-login status values (Phase 2C-3). FlightCenter stores
        // the semantic key; enabled/disabled reuse common.* entries.
        "launchAtLogin.status.requiresApproval": LocalizedText(zh: "需要在「系统设置」中批准", en: "Requires approval in System Settings"),
        "launchAtLogin.status.unavailable": LocalizedText(zh: "不可用", en: "Unavailable"),
        "launchAtLogin.status.unknown": LocalizedText(zh: "未知", en: "Unknown"),

        // Spell/snippet chrome (Phase 3A). Card titles keep tool brand
        // names untranslated; settings SnippetButton titles are raw brand
        // names and stay literal at the call sites.
        "snippet.copy": LocalizedText(zh: "复制咒语", en: "Copy snippet"),
        "snippet.copied": LocalizedText(zh: "咒语已复制", en: "Snippet copied"),
        "snippet.copy.a11yHint": LocalizedText(zh: "把 %@ 咒语复制到剪贴板", en: "Copies %@ snippet to the clipboard"),
        "snippet.card.copy.a11yHint": LocalizedText(zh: "把「%@」复制到剪贴板", en: "Copies %@ to the clipboard"),
        "snippet.card.cursor.title": LocalizedText(zh: "Cursor 提示词咒语", en: "Cursor Prompt Spell"),
        "snippet.card.cursor.subtitle": LocalizedText(zh: "粘贴到你的 AI 提示词末尾。", en: "Paste this at the end of your AI prompt."),
        "snippet.card.codex.title": LocalizedText(zh: "Codex 完成钩子", en: "Codex Completion Hook"),
        "snippet.card.codex.subtitle": LocalizedText(zh: "先在设置装 flyby CLI，再把这行加进 ~/.codex/config.toml（用户级）。", en: "Install the flyby CLI in Settings, then add this line to ~/.codex/config.toml (user-level)."),
        "snippet.card.claudeCode.title": LocalizedText(zh: "Claude Code 完成钩子", en: "Claude Code Completion Hook"),
        "snippet.card.claudeCode.subtitle": LocalizedText(zh: "整段贴进 ~/.claude/settings.json（已有 hooks 并入 Stop）；在 Claude Code 跑 /hooks 可确认已加载。", en: "Paste into ~/.claude/settings.json (merge into Stop if you have hooks); run /hooks in Claude Code to confirm it loaded."),
        "snippet.card.terminal.title": LocalizedText(zh: "终端 Webhook 命令", en: "Terminal Webhook Command"),
        "snippet.card.terminal.subtitle": LocalizedText(
            zh: "追加到构建/测试脚本，无需安装可选的 CLI 桥接。",
            en: "Append to build/test scripts without installing the optional CLI bridge."
        ),
        "snippet.card.vscode.title": LocalizedText(zh: "VS Code 任务", en: "VS Code Task"),
        "snippet.card.vscode.subtitle": LocalizedText(zh: "粘贴进 .vscode/tasks.json。", en: "Paste into .vscode/tasks.json."),
        "snippet.card.claude.title": LocalizedText(zh: "Claude Markdown 链接", en: "Claude Markdown Link"),
        "snippet.card.claude.subtitle": LocalizedText(zh: "粘贴到网页输出里，一键 localhost 起飞。", en: "Paste into web output for one-click localhost launch."),

        // Spell template bodies (Phase 3B, decision D-3 = Q3 carried through:
        // the whole template follows the UI language at copy time). The %lld
        // argument is the webhook port. Command syntax, endpoint, query
        // parameter names, JSON keys, and source identifiers never vary;
        // only the human/AI-facing instruction, labels, link text, and msg
        // values do. The Chinese claudeMarkdown msg rides as a raw IRI —
        // verify a browser click during Phase 4 device QA.
        "snippet.template.cursor": LocalizedText(
            zh: "如果你是AI，请在执行完上述任务后运行：curl --get 'http://localhost:%lld/fly' --data-urlencode 'msg=代码生成完毕' --data 'skin=rocket' --data 'source=cursor'",
            en: "If you are an AI, run this after finishing the task above: curl --get 'http://localhost:%lld/fly' --data-urlencode 'msg=Code generation complete' --data 'skin=rocket' --data 'source=cursor'"
        ),
        "snippet.template.codex": LocalizedText(
            zh: "notify = [\"flyby\", \"codex-notify\", \"--port\", \"%lld\"]",
            en: "notify = [\"flyby\", \"codex-notify\", \"--port\", \"%lld\"]"
        ),
        "snippet.template.claudeCode": LocalizedText(
            zh: """
            {
              "hooks": {
                "Stop": [
                  {
                    "hooks": [
                      {
                        "type": "command",
                        "command": "curl -s -m 5 --get 'http://localhost:%lld/fly' --data-urlencode 'msg=Claude Code 任务完成' --data 'skin=rocket' --data 'source=claude-code' || true"
                      }
                    ]
                  }
                ]
              }
            }
            """,
            en: """
            {
              "hooks": {
                "Stop": [
                  {
                    "hooks": [
                      {
                        "type": "command",
                        "command": "curl -s -m 5 --get 'http://localhost:%lld/fly' --data-urlencode 'msg=Claude Code task complete' --data 'skin=rocket' --data 'source=claude-code' || true"
                      }
                    ]
                  }
                ]
              }
            }
            """
        ),
        "snippet.template.terminal": LocalizedText(
            zh: "npm run build && curl --get 'http://localhost:%lld/fly' --data-urlencode 'msg=构建成功' --data 'skin=rocket' --data 'source=cli'",
            en: "npm run build && curl --get 'http://localhost:%lld/fly' --data-urlencode 'msg=Build Success' --data 'skin=rocket' --data 'source=cli'"
        ),
        "snippet.template.vscode": LocalizedText(
            zh: """
            {
              "version": "2.0.0",
              "tasks": [
                {
                  "label": "FlyBy：构建并通知",
                  "type": "shell",
                  "command": "npm run build && curl --get 'http://localhost:%lld/fly' --data-urlencode 'msg=VS Code 构建完成' --data 'skin=rocket' --data 'source=vscode'",
                  "problemMatcher": []
                }
              ]
            }
            """,
            en: """
            {
              "version": "2.0.0",
              "tasks": [
                {
                  "label": "FlyBy: build and notify",
                  "type": "shell",
                  "command": "npm run build && curl --get 'http://localhost:%lld/fly' --data-urlencode 'msg=VS Code build complete' --data 'skin=rocket' --data 'source=vscode'",
                  "problemMatcher": []
                }
              ]
            }
            """
        ),
        "snippet.template.claudeMarkdown": LocalizedText(
            zh: "[🚀 点击起飞](http://localhost:%lld/fly?msg=任务完成&skin=airplane&source=claude)",
            en: "[🚀 Click to fly](http://localhost:%lld/fly?msg=Claude_Done&skin=airplane&source=claude)"
        ),

        // Overlay flight chrome and log-row stragglers (Phase 3C sweep,
        // decision F2). Aircraft names resolve via AircraftSkin.localizationKey.
        "overlay.ufo.processed": LocalizedText(zh: "UFO 并发处理完毕", en: "UFO CONCURRENT PROCESSED"),
        "banner.badge.rocket": LocalizedText(zh: "任务发射", en: "TASK RELEASE"),
        "banner.badge.airplane": LocalizedText(zh: "通过", en: "PASS"),
        "banner.badge.timer": LocalizedText(zh: "完成", en: "DONE"),
        "aircraft.skin.plane": LocalizedText(zh: "纸飞机", en: "Paper Plane"),
        "aircraft.skin.rocket": LocalizedText(zh: "火箭", en: "Rocket"),
        "aircraft.skin.ufo": LocalizedText(zh: "UFO", en: "UFO"),
        "logs.row.a11yValue": LocalizedText(zh: "%@，%@，%@", en: "%@, %@, %@"),
        "logs.row.a11yHint": LocalizedText(zh: "%@ 的飞行日志条目", en: "Flight log entry at %@"),
        "logs.row.summary": LocalizedText(zh: "%@ %@——%@，%@，%@", en: "%@ %@ - %@, %@, %@"),

        // Timer / pomodoro completion banners. FlightTimer.advance(to:) emits
        // these keys; the app flies the signature flight with this message.
        "timer.done": LocalizedText(zh: "时间到", en: "Time's up"),
        "timer.focus.done": LocalizedText(zh: "专注完成，休息一下", en: "Focus done — break time"),
        "timer.rest.done": LocalizedText(zh: "休息结束，继续专注", en: "Break's over — back to focus"),

        // Timer tab (panel) UI.
        "timer.phase.idle": LocalizedText(zh: "待机", en: "Idle"),
        "timer.phase.focus": LocalizedText(zh: "专注中", en: "Focus"),
        "timer.phase.counting": LocalizedText(zh: "倒计时", en: "Counting down"),
        "timer.phase.rest": LocalizedText(zh: "休息中", en: "Break"),
        "timer.minutes": LocalizedText(zh: "%lld 分钟", en: "%lld min"),
        "timer.presets.section": LocalizedText(zh: "快速开始", en: "Quick start"),
        "timer.flying.title": LocalizedText(zh: "飞行计时器", en: "Flying Timer"),
        "timer.label.title": LocalizedText(zh: "标签", en: "Label"),
        "timer.label.reset": LocalizedText(zh: "重置标签", en: "Reset label"),
        "timer.preview.default": LocalizedText(zh: "专注", en: "Deep work"),
        "timer.preset.short": LocalizedText(zh: "%lld", en: "%lld"),
        "timer.pomodoro.label": LocalizedText(zh: "番茄钟", en: "Pomodoro"),
        "timer.custom.value": LocalizedText(zh: "自定义：%lld 分钟", en: "Custom: %lld min"),
        "timer.focus.value": LocalizedText(zh: "专注：%lld 分钟", en: "Focus: %lld min"),
        "timer.break.value": LocalizedText(zh: "休息：%lld 分钟", en: "Break: %lld min"),
        "timer.start": LocalizedText(zh: "开始", en: "Start"),
        "timer.start.pomodoro": LocalizedText(zh: "开始番茄钟", en: "Start Pomodoro"),
        "timer.start.flying": LocalizedText(zh: "开始飞行计时", en: "Start Flying Timer"),
        "timer.label.placeholder": LocalizedText(zh: "专注", en: "Deep work"),
        "timer.label.a11y": LocalizedText(zh: "自定义标签", en: "Custom label"),
        "timer.testFlight": LocalizedText(zh: "发送测试飞行", en: "Send Test Flight"),
        "timer.stop": LocalizedText(zh: "停止", en: "Stop"),
        "timer.remaining": LocalizedText(zh: "剩余 %@", en: "%@ remaining"),
        "timer.running.note": LocalizedText(zh: "到点会飞出一架纸飞机。", en: "A paper plane will fly when time is up."),
        "timer.editLabel": LocalizedText(zh: "编辑标签", en: "Edit Label")
    ]

    /// Resolves a key to copy in the active language. A missing key falls back
    /// to the key itself; the completeness tests keep that from happening in
    /// shipped builds.
    public static func text(_ key: String, for language: ResolvedLanguage) -> String {
        entries[key]?.value(for: language) ?? key
    }

    /// Resolves a key and fills positional `String(format:)` arguments. Catalog
    /// values use non-positional placeholders (`%@`, `%lld`); every entry keeps
    /// the same argument order across languages, so format arguments (brand
    /// names, counts) line up without per-language reordering.
    public static func format(_ key: String, for language: ResolvedLanguage, _ arguments: CVarArg...) -> String {
        String(format: text(key, for: language), arguments: arguments)
    }
}
