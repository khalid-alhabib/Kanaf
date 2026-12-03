import CryptoKit
import Foundation
import Security

/// End-to-end encrypted photos.
///
/// Each phone makes its own keys and keeps the private halves here, in the Keychain, "this device only":
/// never synced to iCloud, never in a backup. The server gets only the public halves.
///   identity  long-term X25519           signing  long-term Ed25519 (signs everything this phone sends)
///   spk       a signed prekey, renewed every 7 days; old ones deleted after 30
///   opk       one-time prekeys: each is used for one photo, then its private half is deleted
///
/// Sending: the photo is sealed with a fresh random key (AES-GCM). That key is wrapped for every phone in
/// the group of two: a fresh ephemeral X25519 key meets the phone's identity, signed prekey and one-time
/// prekey; HKDF-SHA256 turns the three secrets into the wrapping key. Each envelope is signed.
/// Forward secrecy: once a one-time prekey is used and deleted (and old signed prekeys too), even someone
/// holding this phone's keys and every sealed photo on the server can't open the older photos.
/// The server's half is tested in Python with the same steps (same names, same bytes).
enum E2E {
    static let info = Data("Kanaf photo v1".utf8)
    static let photoAAD = Data("kanaf-photo".utf8)
    static let spkLifetime: TimeInterval = 7 * 86400
    static let spkKeep: TimeInterval = 30 * 86400

    struct Bundle: Decodable {
        let id: String, owner: String, identity: String, signing: String
        let spkId: Int, spk: String, spkSig: String
        let opkId: Int?, opk: String?
        enum CodingKeys: String, CodingKey {
            case id, owner, identity, signing, spk, opk
            case spkId = "spk_id", spkSig = "spk_sig", opkId = "opk_id"
        }
    }

    struct Envelope: Codable {
        let v: Int, from: String, eph: String, spkId: Int, opkId: Int?, wrapped: String, sig: String
        enum CodingKeys: String, CodingKey { case v, from, eph, wrapped, sig, spkId = "spk_id", opkId = "opk_id" }
    }

    enum Failure: Error { case badKey, badSignature, missingKey }

    // MARK: This phone's keys

    static var deviceID: String {
        if let saved = Vault.get("device-id").flatMap({ String(data: $0, encoding: .utf8) }) { return saved }
        let id = Data((0..<16).map { _ in UInt8.random(in: 0...255) }).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        Vault.set(Data(id.utf8), "device-id")
        return id
    }

    static var identity: Curve25519.KeyAgreement.PrivateKey {
        if let raw = Vault.get("identity"), let key = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw) { return key }
        let key = Curve25519.KeyAgreement.PrivateKey()
        Vault.set(key.rawRepresentation, "identity")
        return key
    }

    static var signing: Curve25519.Signing.PrivateKey {
        if let raw = Vault.get("signing"), let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: raw) { return key }
        let key = Curve25519.Signing.PrivateKey()
        Vault.set(key.rawRepresentation, "signing")
        return key
    }

    private static func number(_ name: String) -> Int { Vault.get(name).flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0 }
    private static func setNumber(_ value: Int, _ name: String) { Vault.set(Data(String(value).utf8), name) }

    /// The current signed prekey, made anew every 7 days. Older ones stay 30 days for photos on their way.
    private static func currentSPK() -> (id: Int, key: Curve25519.KeyAgreement.PrivateKey, renewed: Bool) {
        let id = number("spk-current"), made = Double(number("spk-made"))
        let now = Date().timeIntervalSince1970
        if id > 0, now - made < spkLifetime,
           let raw = Vault.get("spk-\(id)"), let key = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw) {
            return (id, key, false)
        }
        // Forget signed prekeys older than 30 days: what they protected can no longer be opened by anyone.
        for old in max(1, id - 10)...max(1, id) where now - Double(number("spk-made-\(old)")) > spkKeep {
            Vault.remove("spk-\(old)")
        }
        let next = id + 1, key = Curve25519.KeyAgreement.PrivateKey()
        Vault.set(key.rawRepresentation, "spk-\(next)")
        setNumber(next, "spk-current"); setNumber(Int(now), "spk-made"); setNumber(Int(now), "spk-made-\(next)")
        return (next, key, true)
    }

    private static func newPrekeys(_ count: Int) -> [[String: Any]] {
        var next = number("opk-next")
        var out: [[String: Any]] = []
        for _ in 0..<count {
            next += 1
            let key = Curve25519.KeyAgreement.PrivateKey()
            Vault.set(key.rawRepresentation, "opk-\(next)")
            out.append(["id": next, "pub": key.publicKey.rawRepresentation.base64EncodedString()])
        }
        setNumber(next, "opk-next")
        return out
    }

    /// Tell the server this phone's public keys, renew the signed prekey when due, keep one-time prekeys topped up.
    static func register(_ api: API) async {
        // Only if the Keychain really keeps keys: otherwise photos sealed for this phone could never open.
        let probe = Data("ok".utf8)
        Vault.set(probe, "probe")
        guard Vault.get("probe") == probe else { return }
        let identityKey = identity, signingKey = signing
        guard Vault.get("identity") == identityKey.rawRepresentation, Vault.get("signing") == signingKey.rawRepresentation else { return }
        let spk = currentSPK()
        func body(_ prekeys: [[String: Any]]) -> [String: Any] {
            ["device_id": deviceID,
             "identity": identityKey.publicKey.rawRepresentation.base64EncodedString(),
             "signing": signingKey.publicKey.rawRepresentation.base64EncodedString(),
             "spk_id": spk.id,
             "spk": spk.key.publicKey.rawRepresentation.base64EncodedString(),
             "spk_sig": ((try? signingKey.signature(for: spk.key.publicKey.rawRepresentation)) ?? Data()).base64EncodedString(),
             "prekeys": prekeys]
        }
        let firstTime = number("opk-next") == 0
        guard let left = try? await api.registerDevice(body(firstTime ? newPrekeys(50) : [])) else { return }
        if left < 20 { _ = try? await api.registerDevice(body(newPrekeys(50))) }
    }

    // MARK: Seal and open

    private static func secret(_ mine: Curve25519.KeyAgreement.PrivateKey, _ theirs: Curve25519.KeyAgreement.PublicKey) throws -> Data {
        try mine.sharedSecretFromKeyAgreement(with: theirs).withUnsafeBytes { Data($0) }
    }

    private static func wrappingKey(_ material: Data) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: material), salt: Data(count: 32), info: info, outputByteCount: 32)
    }

    private static func signedPart(_ sealed: Data, eph: Data, wrapped: Data, device: String) -> Data {
        info + Data(SHA256.hash(data: sealed)) + eph + wrapped + Data(device.utf8)
    }

    /// Seal a photo for these phones. Returns the sealed bytes and one envelope per phone.
    static func seal(_ photo: Data, for bundles: [Bundle]) throws -> (Data, [String: Envelope]) {
        let contentKey = SymmetricKey(size: .bits256)
        guard let sealed = try AES.GCM.seal(photo, using: contentKey, authenticating: photoAAD).combined else { throw Failure.badKey }
        let rawContentKey = contentKey.withUnsafeBytes { Data($0) }
        var envelopes: [String: Envelope] = [:]
        for b in bundles {
            guard let signingKey = Data(base64Encoded: b.signing), let spkRaw = Data(base64Encoded: b.spk),
                  let sig = Data(base64Encoded: b.spkSig), let idRaw = Data(base64Encoded: b.identity) else { throw Failure.badKey }
            // The signed prekey must be signed by that phone, so the server can't slip in its own.
            guard try Curve25519.Signing.PublicKey(rawRepresentation: signingKey).isValidSignature(sig, for: spkRaw) else { throw Failure.badSignature }
            let eph = Curve25519.KeyAgreement.PrivateKey()
            var material = try secret(eph, .init(rawRepresentation: idRaw)) + secret(eph, .init(rawRepresentation: spkRaw))
            if let opk = b.opk.flatMap({ Data(base64Encoded: $0) }) { material += try secret(eph, .init(rawRepresentation: opk)) }
            guard let wrapped = try AES.GCM.seal(rawContentKey, using: wrappingKey(material), authenticating: Data(b.id.utf8)).combined
            else { throw Failure.badKey }
            let ephRaw = eph.publicKey.rawRepresentation
            let signature = try signing.signature(for: signedPart(sealed, eph: ephRaw, wrapped: wrapped, device: b.id))
            envelopes[b.id] = Envelope(v: 1, from: deviceID, eph: ephRaw.base64EncodedString(), spkId: b.spkId, opkId: b.opkId,
                                       wrapped: wrapped.base64EncodedString(), sig: signature.base64EncodedString())
        }
        return (sealed, envelopes)
    }

    /// Open a photo sealed for this phone. Its one-time prekey is deleted afterwards: it can't be opened from the server again.
    static func open(_ sealed: Data, envelope e: Envelope, senderSigning: String) throws -> Data {
        guard let ephRaw = Data(base64Encoded: e.eph), let wrapped = Data(base64Encoded: e.wrapped),
              let sig = Data(base64Encoded: e.sig), let sender = Data(base64Encoded: senderSigning) else { throw Failure.badKey }
        guard try Curve25519.Signing.PublicKey(rawRepresentation: sender)
            .isValidSignature(sig, for: signedPart(sealed, eph: ephRaw, wrapped: wrapped, device: deviceID)) else { throw Failure.badSignature }
        let eph = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: ephRaw)
        guard let spkRaw = Vault.get("spk-\(e.spkId)") else { throw Failure.missingKey }
        var material = try secret(identity, eph) + secret(.init(rawRepresentation: spkRaw), eph)
        if let opkId = e.opkId {
            guard let opkRaw = Vault.get("opk-\(opkId)") else { throw Failure.missingKey }
            material += try secret(.init(rawRepresentation: opkRaw), eph)
        }
        let rawContentKey = try AES.GCM.open(.init(combined: wrapped), using: wrappingKey(material), authenticating: Data(deviceID.utf8))
        let photo = try AES.GCM.open(.init(combined: sealed), using: SymmetricKey(data: rawContentKey), authenticating: photoAAD)
        if let opkId = e.opkId { Vault.remove("opk-\(opkId)") }   // used once: gone
        return photo
    }

    /// Signing out: this phone's keys are deleted. Photos already opened go too.
    static func forget() {
        Vault.removeAll()
        OpenedPhotos.clear()
    }
}

/// Photos this phone has opened, kept so they show again (the server copy can't be opened twice).
/// In the app's own folder, encrypted by iOS while the phone is locked, and left out of backups.
enum OpenedPhotos {
    private static var folder: URL {
        var url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("opened-photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        var values = URLResourceValues(); values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }
    static func save(_ data: Data, id: Int) {
        try? data.write(to: folder.appendingPathComponent("\(id)"), options: [.atomic, .completeFileProtection])
    }
    static func load(_ id: Int) -> Data? { try? Data(contentsOf: folder.appendingPathComponent("\(id)")) }
    static func remove(_ id: Int) { try? FileManager.default.removeItem(at: folder.appendingPathComponent("\(id)")) }
    static func clear() { try? FileManager.default.removeItem(at: folder) }
}

/// The Keychain, for the photo keys. "This device only": not synced, not backed up, not moved to a new phone.
enum Vault {
    private static let service = "io.github.khalid-alhabib.kanaf.e2e"

    static func set(_ data: Data, _ name: String) {
        remove(name)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: name,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: data,
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func get(_ name: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: name,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        return SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess ? result as? Data : nil
    }

    static func remove(_ name: String) {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                       kSecAttrAccount as String: name] as CFDictionary)
    }

    static func removeAll() {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service] as CFDictionary)
    }
}
