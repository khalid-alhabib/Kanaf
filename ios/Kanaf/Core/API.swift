import Foundation
import UIKit

enum APIError: LocalizedError {
    case signedOut
    case server(String)
    case network

    var errorDescription: String? {
        switch self {
        case .signedOut: return "signed_out"
        case .server(let key): return key
        case .network: return "network"
        }
    }
}

/// Talks to the Kanaf server. Every request carries "Authorization: Bearer <token>".
/// Last answers from the server, kept in this app's own caches folder (never shared, cleared on sign-out).
enum Snapshot {
    private static func url(_ name: String) -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("kanaf-\(name).json")
    }
    static func save(_ data: Data, as name: String) { try? data.write(to: url(name), options: [.atomic, .completeFileProtection]) }
    static func load(_ name: String) -> Data? { try? Data(contentsOf: url(name)) }
    static func clear() { for name in ["state", "stats"] { try? FileManager.default.removeItem(at: url(name)) } }
}

struct API {
    var token: String?

    private var session: URLSession {
        let config = URLSessionConfiguration.ephemeral   // no shared cookies or disk cache
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private func send(_ path: String, method: String = "GET", body: Data? = nil,
                      contentType: String? = nil, authorized: Bool = true) async throws -> Data {
        var request = URLRequest(url: Config.baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.httpBody = body
        if let contentType { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        if authorized, let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        // So the server writes names and notifications in the language the app is showing.
        request.setValue(UserDefaults.standard.string(forKey: "lang") ?? "en", forHTTPHeaderField: "X-Kanaf-Lang")

        let data: Data, response: URLResponse
        do { (data, response) = try await session.data(for: request) } catch { throw APIError.network }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw APIError.signedOut }
        guard (200..<300).contains(status) else {
            let key = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            throw APIError.server(key ?? "status_\(status)")
        }
        return data
    }

    // MARK: Sign-in

    /// Trade the one-time code (plus the PKCE verifier only this app knows) for a token.
    func exchange(code: String, verifier: String) async throws -> (token: String, player: String) {
        struct Reply: Decodable { let token: String; let player: String }
        let body = try JSONSerialization.data(withJSONObject: ["code": code, "verifier": verifier])
        let data = try await send("api/app/token", method: "POST", body: body,
                                  contentType: "application/json", authorized: false)
        let reply = try Self.decoder.decode(Reply.self, from: data)
        return (reply.token, reply.player)
    }

    /// Sign in with a one-time code from a device that's already signed in. No browser window.
    func redeemLink(_ code: String) async throws -> (token: String, player: String) {
        struct Reply: Decodable { let token: String; let player: String }
        let body = try JSONSerialization.data(withJSONObject: ["code": code])
        let data = try await send("api/app/link/redeem", method: "POST", body: body,
                                  contentType: "application/json", authorized: false)
        let reply = try Self.decoder.decode(Reply.self, from: data)
        return (reply.token, reply.player)
    }

    /// A code another device can use to sign in as you. Works once, for 5 minutes.
    func newLink() async throws -> String {
        struct Reply: Decodable { let code: String }
        return try Self.decoder.decode(Reply.self, from: try await send("api/app/link/new", method: "POST")).code
    }

    func signOut() async {
        _ = try? await send("api/app/signout", method: "POST")
    }

    // MARK: Data

    func state() async throws -> HomeState {
        let data = try await send("api/app/state")
        let state = try Self.decoder.decode(HomeState.self, from: data)
        Snapshot.save(data, as: "state")
        return state
    }

    func stats() async throws -> Stats {
        let data = try await send("api/stats")
        let stats = try JSONDecoder().decode(Stats.self, from: data)
        Snapshot.save(data, as: "stats")
        return stats
    }

    /// The last home screen and charts saved on this phone, shown at once while fresh ones load.
    static func savedState() -> HomeState? { Snapshot.load("state").flatMap { try? decoder.decode(HomeState.self, from: $0) } }
    static func savedStats() -> Stats? { Snapshot.load("stats").flatMap { try? JSONDecoder().decode(Stats.self, from: $0) } }

    /// message: your own words; nil sends a random line of poetry.
    func nudge(message: String? = nil) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["message": message ?? ""])
        _ = try await send("api/app/nudge", method: "POST", body: body, contentType: "application/json")
    }

    /// Change your friend's name. Returns the server's confirmation, already in your language.
    func renameGuest(_ name: String) async throws -> String {
        let body = try JSONSerialization.data(withJSONObject: ["name": name])
        let data = try await send("api/app/guest-name", method: "POST", body: body, contentType: "application/json")
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["message"] as? String ?? ""
    }

    func markNudgesSeen() async {
        _ = try? await send("api/app/nudges/seen", method: "POST")
    }

    func changeHabit(_ action: String, name: String, emoji: String = "", isPrivate: Bool = false) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["name": name, "emoji": emoji, "private": isPrivate])
        _ = try await send("api/app/habits/\(action)", method: "POST", body: body, contentType: "application/json")
    }

    func photo(id: Int) async throws -> UIImage? {
        UIImage(data: try await send("photo/\(id)"))
    }

    func delete(id: Int) async throws {
        _ = try await send("api/app/delete/\(id)", method: "POST")
    }

    /// Save a log. Sent as a form with an optional JPEG, like the website does.
    func log(habit: String, note: String, jpeg: Data?) async throws {
        let boundary = "kanaf-\(UUID().uuidString)"
        var body = Data()
        func field(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n")
        }
        field("habit", habit)
        field("note", note)
        if let jpeg {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"proof.jpg\"\r\n")
            body.append("Content-Type: image/jpeg\r\n\r\n")
            body.append(jpeg)
            body.append("\r\n")
        }
        body.append("--\(boundary)--\r\n")
        _ = try await send("api/app/log", method: "POST", body: body,
                           contentType: "multipart/form-data; boundary=\(boundary)")
    }
}

private extension Data {
    mutating func append(_ text: String) { append(Data(text.utf8)) }
}
