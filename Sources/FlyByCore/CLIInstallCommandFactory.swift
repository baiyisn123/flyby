import Foundation

public enum CLIInstallCommandFactory {
    public static let destinationPath = "/usr/local/bin/flyby"

    public static func command(
        appBundlePath: String,
        destinationPath: String = Self.destinationPath
    ) -> String {
        let helperPath = URL(fileURLWithPath: appBundlePath)
            .appendingPathComponent("Contents/MacOS/flyby")
            .path
        let destinationDirectory = URL(fileURLWithPath: destinationPath)
            .deletingLastPathComponent()
            .path

        return "sudo mkdir -p \(shellQuoted(destinationDirectory)) && sudo ln -shf \(shellQuoted(helperPath)) \(shellQuoted(destinationPath))"
    }

    private static func shellQuoted(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "'\\''"))'"
    }
}
