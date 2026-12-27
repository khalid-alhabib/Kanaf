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
    var group: String? = nil        // the جار of the group of two you're looking at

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
        let base = Config.baseURL.absoluteString.hasSuffix("/") ? Config.baseURL.absoluteString : Config.baseURL.absoluteString + "/"
        var request = URLRequest(url: URL(string: base + path) ?? Config.baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.httpBody = body
        if let contentType { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        if authorized, let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let group { request.setValue(group, forHTTPHeaderField: "X-Kanaf-With") }
        if authorized, token != nil { request.setValue(E2E.deviceID, forHTTPHeaderField: "X-Kanaf-Device") }
        // So the server writes names and notifications in the language the app is showing.
        request.setValue(UserDefaults.standard.string(forKey: "lang") ?? "ar", forHTTPHeaderField: "X-Kanaf-Lang")
        // Where this phone is, so the server ends your day at your own midnight.
        request.setValue(TimeZone.current.identifier, forHTTPHeaderField: "X-Kanaf-TZ")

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

    /// save: keep it as the screen shown at next launch (not for other groups fetched ahead).
    func state(save: Bool = true) async throws -> HomeState {
        let data = try await send("api/app/state")
        let state = try Self.decoder.decode(HomeState.self, from: data)
        if save { Snapshot.save(data, as: "state") }
        return state
    }

    func stats() async throws -> Stats {
        let data = try await send("api/stats")
        let stats = try JSONDecoder().decode(Stats.self, from: data)
        Snapshot.save(data, as: "stats")
        return stats
    }

    /// You against all your جيران at once (each جار only through their logs with you).
    func allStats() async throws -> Stats {
        try JSONDecoder().decode(Stats.self, from: try await send("api/stats?all=1"))
    }

    /// The last home screen and charts saved on this phone, shown at once while fresh ones load.
    static func savedState() -> HomeState? { Snapshot.load("state").flatMap { try? decoder.decode(HomeState.self, from: $0) } }
    static func savedStats() -> Stats? { Snapshot.load("stats").flatMap { try? JSONDecoder().decode(Stats.self, from: $0) } }

    /// message: your own words; nil sends a random line of poetry.
    /// kind: "poetry" or "hadith" (used when there's no message of your own).
    func nudge(message: String? = nil, kind: String = "poetry") async throws {
        let body = try JSONSerialization.data(withJSONObject: ["message": message ?? "", "kind": kind])
        _ = try await send("api/app/nudge", method: "POST", body: body, contentType: "application/json")
    }

    /// What you call one of your جيران (only you see it). Returns the server's confirmation, in your language.
    func renameGuest(_ name: String, with partner: String?) async throws -> String {
        let body = try JSONSerialization.data(withJSONObject: ["name": name, "with": partner ?? ""])
        let data = try await send("api/app/guest-name", method: "POST", body: body, contentType: "application/json")
        return (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["message"] as? String ?? ""
    }

    /// A Live Activity push token, so the server can update the «ضد» race in the Dynamic Island while
    /// Kanaf is closed ("update", one activity's), or start one ("start", this phone's push-to-start token).
    func liveToken(kind: String, token: String, group: String?, sandbox: Bool) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["kind": kind, "token": token, "group": group ?? "",
                                                               "device_id": E2E.deviceID, "sandbox": sandbox])
        _ = try await send("api/app/live/token", method: "POST", body: body, contentType: "application/json")
    }

    /// Start this group's «ضد» counter again from 0, for both of you. The streak stays.
    func resetRace() async throws {
        _ = try await send("api/app/race/reset", method: "POST")
    }

    func markNudgesSeen() async {
        _ = try? await send("api/app/nudges/seen", method: "POST")
    }

    func changeHabit(_ action: String, name: String, emoji: String = "", isPrivate: Bool = false) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["name": name, "emoji": emoji, "private": isPrivate])
        _ = try await send("api/app/habits/\(action)", method: "POST", body: body, contentType: "application/json")
    }


    // MARK: Groups of two

    func invite() async throws -> (code: String, link: String) {
        let reply = try JSONSerialization.jsonObject(with: try await send("api/app/invite", method: "POST")) as? [String: Any]
        return (reply?["code"] as? String ?? "", reply?["link"] as? String ?? "")
    }

    func acceptInvite(_ code: String) async throws {
        _ = try await send("api/app/invite/accept", method: "POST",
                           body: try JSONSerialization.data(withJSONObject: ["code": code]), contentType: "application/json")
    }

    func leave(_ partner: String) async throws {
        _ = try await send("api/app/partner/leave", method: "POST",
                           body: try JSONSerialization.data(withJSONObject: ["with": partner]), contentType: "application/json")
    }

    func deleteAccount() async throws {
        _ = try await send("api/app/account/delete", method: "POST")
    }

    // MARK: End-to-end encrypted photos

    /// Returns how many one-time prekeys the server holds for this phone.
    func registerDevice(_ body: [String: Any]) async throws -> Int {
        let data = try await send("api/app/e2e/device", method: "POST",
                                  body: try JSONSerialization.data(withJSONObject: body), contentType: "application/json")
        return (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["prekeys"] as? Int ?? 0
    }

    func removeDevice(_ id: String) async {
        _ = try? await send("api/app/e2e/device/remove", method: "POST",
                            body: try? JSONSerialization.data(withJSONObject: ["device_id": id]), contentType: "application/json")
    }

    /// Every phone key in this group of two, for the safety number. Uses up no one-time keys.
    func groupKeys() async throws -> [E2E.Bundle] {
        struct Reply: Decodable { let devices: [E2E.Bundle] }
        return try JSONDecoder().decode(Reply.self, from: try await send("api/app/e2e/keys")).devices
    }

    func keyBundles() async throws -> [E2E.Bundle] {
        struct Reply: Decodable { let devices: [E2E.Bundle] }
        return try JSONDecoder().decode(Reply.self, from: try await send("api/app/e2e/bundles")).devices
    }

    /// A sealed photo, still locked: its key comes with the log.
    func sealedPhoto(id: Int) async throws -> Data {
        struct Reply: Decodable { let data: String }
        let reply = try JSONDecoder().decode(Reply.self, from: try await send("api/app/e2e/photo/\(id)?device=\(E2E.deviceID)"))
        guard let sealed = Data(base64Encoded: reply.data) else { throw E2E.Failure.badKey }
        return sealed
    }

    func delete(id: Int) async throws {
        _ = try await send("api/app/delete/\(id)", method: "POST")
    }

    /// Save a log. Its note and photo come already sealed on this phone: the server only ever gets locked bytes.
    func log(habit: String, sealed: E2E.Sealed) async throws {
        let boundary = "kanaf-\(UUID().uuidString)"
        var body = Data()
        func field(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n")
        }
        field("habit", habit)
        field("envelopes", String(decoding: try JSONEncoder().encode(sealed.envelopes), as: UTF8.self))
        if let note = sealed.note { field("sealed_note", note.base64EncodedString()) }
        if let bytes = sealed.photo {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"sealed\"; filename=\"sealed.bin\"\r\n")
            body.append("Content-Type: application/octet-stream\r\n\r\n")
            body.append(bytes)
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
