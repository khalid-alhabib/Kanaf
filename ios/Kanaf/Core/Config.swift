import Foundation

/// App-wide settings.
enum Config {
    /// The Kanaf server. Always HTTPS, so iOS enforces TLS 1.2+ (TLS 1.3 when available).
    static var baseURL: URL {
        #if DEBUG
        // For testing against a local server: run with KANAF_BASE_URL=http://localhost:5001
        if let override = ProcessInfo.processInfo.environment["KANAF_BASE_URL"], let url = URL(string: override) {
            return url
        }
        #endif
        return URL(string: "https://kanaf-g9u5.vercel.app")!
    }

    /// The app's own link scheme: the sign-in sheet hands the one-time code back through kanaf://
    static let callbackScheme = "kanaf"

    /// The timezone the server saves times in. Each person's day follows their own phone's timezone
    /// (sent with every request); this is only for reading saved times correctly.
    static let timeZone = TimeZone(identifier: "America/New_York")!
}
