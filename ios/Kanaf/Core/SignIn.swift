import AuthenticationServices
import CryptoKit
import Foundation

/// Signing in with PKCE through Apple's secure sign-in sheet:
///  1. Make a random secret (the verifier) and send only its SHA-256 hash (the challenge).
///  2. The sheet opens Kanaf's sign-in page; you use your passkey (Face ID) there.
///  3. The server sends a one-time code back via kanaf://signed-in?code=...
///  4. Trade code + verifier for a token. A stolen code is useless without the verifier.
enum SignIn {
    struct Request {
        let url: URL
        let verifier: String
        let state: String
    }

    static func makeRequest() -> Request {
        let verifier = randomString(bytes: 32)
        let state = randomString(bytes: 16)
        let challenge = base64url(Data(SHA256.hash(data: Data(verifier.utf8))))
        var parts = URLComponents(url: Config.baseURL.appendingPathComponent("app/authorize"),
                                  resolvingAgainstBaseURL: false)!
        parts.queryItems = [URLQueryItem(name: "challenge", value: challenge),
                            URLQueryItem(name: "state", value: state)]
        return Request(url: parts.url!, verifier: verifier, state: state)
    }

    /// Reads the code from the callback, after checking it answers our own request.
    static func code(from callback: URL, expecting state: String) -> String? {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard callback.scheme == Config.callbackScheme,
              items.first(where: { $0.name == "state" })?.value == state else { return nil }
        return items.first(where: { $0.name == "code" })?.value
    }

    private static func randomString(bytes count: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: count)
        _ = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        return base64url(Data(bytes))
    }

    private static func base64url(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
