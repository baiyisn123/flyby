import Foundation

public enum FlyByPortPolicy {
    public static let minimumAllowedPort: UInt16 = 1_024
    public static let maximumAllowedPort: UInt16 = UInt16.max
    public static let defaultPort: UInt16 = 9_999

    public static func isAllowed(_ port: UInt16) -> Bool {
        port >= minimumAllowedPort
    }
}
