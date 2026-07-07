import AppKit
import FlyByCore

/// Manages a per-source security-scoped grant to a user-authorized AI session
/// folder.
///
/// The grant is persisted as a security-scoped bookmark in UserDefaults (ADR-004)
/// so it survives relaunch. Requires the `files.user-selected.read-only` and
/// `files.bookmarks.app-scope` entitlements. All access is read-only; FlyBy never
/// writes to the watched folder.
@MainActor
final class SecurityScopedFolderAccess {
    private let defaultsKey: String
    private let defaults: UserDefaults
    private var accessedURL: URL?

    init(source: FlightSource, defaults: UserDefaults = .standard) {
        self.defaultsKey = "watch.bookmark.\(source.rawValue)"
        self.defaults = defaults
    }

    /// Whether a persisted grant exists (independent of whether access is active).
    var hasStoredGrant: Bool {
        defaults.data(forKey: defaultsKey) != nil
    }

    /// Resolves a persisted bookmark and begins access. Returns the folder URL if
    /// a valid grant exists, or `nil` if there is none or it can no longer be
    /// resolved (folder moved/deleted) — in which case the stale grant is cleared.
    func resolve() -> URL? {
        guard let data = defaults.data(forKey: defaultsKey) else { return nil }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: data,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ), url.startAccessingSecurityScopedResource() else {
            defaults.removeObject(forKey: defaultsKey)
            return nil
        }
        accessedURL = url
        if isStale, let refreshed = try? url.bookmarkData(
            options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil
        ) {
            defaults.set(refreshed, forKey: defaultsKey)
        }
        return url
    }

    /// Prompts the user to authorize a folder (pre-pointed at `suggestedURL`),
    /// persists a security-scoped bookmark, begins access, and returns the URL.
    /// Returns `nil` if the user cancels or the grant cannot be persisted.
    func authorize(suggestedURL: URL, message: String, prompt: String) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true // ~/.codex and ~/.claude are dotfolders
        panel.directoryURL = suggestedURL
        panel.message = message
        panel.prompt = prompt

        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        guard let data = try? url.bookmarkData(
            options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil
        ) else {
            return nil
        }
        defaults.set(data, forKey: defaultsKey)
        guard url.startAccessingSecurityScopedResource() else {
            defaults.removeObject(forKey: defaultsKey)
            return nil
        }
        accessedURL = url
        return url
    }

    /// Stops access and removes the persisted grant.
    func revoke() {
        if let url = accessedURL {
            url.stopAccessingSecurityScopedResource()
            accessedURL = nil
        }
        defaults.removeObject(forKey: defaultsKey)
    }
}
