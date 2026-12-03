import CryptoKit
import Foundation
import Security

/// End-to-end encrypted photos, built only on Apple's own security: CryptoKit, the Secure Enclave and the Keychain.
///
/// Every private key is made inside the iPhone's Secure Enclave, a separate chip, and never leaves it, not even
/// to Kanaf. The Keychain holds only an opaque handle that works with this one chip ("this device only":
/// never synced to iCloud, never in a backup). Deleting the handle destroys the key for good.
/// The server gets only public keys (P-256, the curve the Secure Enclave uses):
///   identity  long-term key agreement     signing  long-term signing (signs everything this phone sends)
///   spk       a signed prekey, renewed every 7 days; old ones deleted after 30
///   opk       one-time prekeys: each is used for one photo, then deleted
///
/// Sending: the photo is sealed with a fresh random key (AES-GCM). That key is wrapped for every phone in
/// the group of two: a fresh ephemeral key meets the phone's identity, signed prekey and one-time prekey,
/// and HKDF-SHA256 turns the three secrets into the wrapping key. Each envelope is signed.
/// Forward secrecy: once a one-time prekey is used and deleted (and old signed prekeys too), even someone
/// holding this phone and every sealed photo on the server can't open the older photos.
/// Safety numbers (below) let two people check, face to face, that no one is in between.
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

        init(v: Int, from: String, eph: String, spkId: Int, opkId: Int?, wrapped: String, sig: String) {
            (self.v, self.from, self.eph, self.spkId, self.opkId, self.wrapped, self.sig) = (v, from, eph, spkId, opkId, wrapped, sig)
        }

        /// Read with either spelling: "spk_id" as sent, or "spkId" when the app's decoder has already converted it.
        init(from decoder: Decoder) throws {
            struct Key: CodingKey {
                let stringValue: String; var intValue: Int? { nil }
                init(_ s: String) { stringValue = s }
                init?(stringValue: String) { self.stringValue = stringValue }
                init?(intValue: Int) { nil }
            }
            let c = try decoder.container(keyedBy: Key.self)
            func first<T: Decodable>(_ names: String...) throws -> T? {
                for n in names { if let v = try c.decodeIfPresent(T.self, forKey: Key(n)) { return v } }
                return nil
            }
            guard let v: Int = try first("v"), let from: String = try first("from"), let eph: String = try first("eph"),
                  let spkId: Int = try first("spk_id", "spkId"), let wrapped: String = try first("wrapped"),
                  let sig: String = try first("sig")
            else { throw DecodingError.dataCorrupted(.init(codingPath: c.codingPath, debugDescription: "envelope")) }
            self.init(v: v, from: from, eph: eph, spkId: spkId, opkId: try first("opk_id", "opkId"), wrapped: wrapped, sig: sig)
        }
    }

    enum Failure: Error { case badKey, badSignature, missingKey, safetyChanged, noEnclave }

    // MARK: Keys in the Secure Enclave

    /// A key-agreement private key. In the Secure Enclave on an iPhone; in software only in the Simulator (for testing).
    struct AgreementKey {
        let handle: Data
        static func make() throws -> AgreementKey {
            #if targetEnvironment(simulator)
            return AgreementKey(handle: P256.KeyAgreement.PrivateKey().rawRepresentation)
            #else
            guard SecureEnclave.isAvailable else { throw Failure.noEnclave }
            return AgreementKey(handle: try SecureEnclave.P256.KeyAgreement.PrivateKey().dataRepresentation)
            #endif
        }
        var publicKey: P256.KeyAgreement.PublicKey {
            get throws {
                #if targetEnvironment(simulator)
                return try P256.KeyAgreement.PrivateKey(rawRepresentation: handle).publicKey
                #else
                return try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: handle).publicKey
                #endif
            }
        }
        func secret(with other: P256.KeyAgreement.PublicKey) throws -> Data {
            #if targetEnvironment(simulator)
            let shared = try P256.KeyAgreement.PrivateKey(rawRepresentation: handle).sharedSecretFromKeyAgreement(with: other)
            #else
            let shared = try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: handle).sharedSecretFromKeyAgreement(with: other)
            #endif
            return shared.withUnsafeBytes { Data($0) }
        }
    }

    /// The signing private key, also in the Secure Enclave.
    struct SigningKey {
        let handle: Data
        static func make() throws -> SigningKey {
            #if targetEnvironment(simulator)
            return SigningKey(handle: P256.Signing.PrivateKey().rawRepresentation)
            #else
            guard SecureEnclave.isAvailable else { throw Failure.noEnclave }
            return SigningKey(handle: try SecureEnclave.P256.Signing.PrivateKey().dataRepresentation)
            #endif
        }
        var publicKey: P256.Signing.PublicKey {
            get throws {
                #if targetEnvironment(simulator)
                return try P256.Signing.PrivateKey(rawRepresentation: handle).publicKey
                #else
                return try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: handle).publicKey
                #endif
            }
        }
        func sign(_ data: Data) throws -> Data {
            #if targetEnvironment(simulator)
            return try P256.Signing.PrivateKey(rawRepresentation: handle).signature(for: data).rawRepresentation
            #else
            return try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: handle).signature(for: data).rawRepresentation
            #endif
        }
    }

    private static func agreementKey(_ name: String, create: Bool) throws -> AgreementKey {
        if let handle = Vault.get(name) { return AgreementKey(handle: handle) }
        guard create else { throw Failure.missingKey }
        let key = try AgreementKey.make()
        Vault.set(key.handle, name)
        guard Vault.get(name) == key.handle else { throw Failure.missingKey }   // the Keychain must really keep it
        return key
    }

    static func identity() throws -> AgreementKey { try agreementKey("identity", create: true) }

    static func signing() throws -> SigningKey {
        if let handle = Vault.get("signing") { return SigningKey(handle: handle) }
        let key = try SigningKey.make()
        Vault.set(key.handle, "signing")
        guard Vault.get("signing") == key.handle else { throw Failure.missingKey }
        return key
    }

    static var deviceID: String {
        if let saved = Vault.get("device-id").flatMap({ String(data: $0, encoding: .utf8) }) { return saved }
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)     // Apple's secure random
        let id = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        Vault.set(Data(id.utf8), "device-id")
        return id
    }

    private static func number(_ name: String) -> Int { Vault.get(name).flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0 }
    private static func setNumber(_ value: Int, _ name: String) { Vault.set(Data(String(value).utf8), name) }

    /// The current signed prekey, made anew every 7 days. Older ones stay 30 days for photos on their way.
    private static func currentSPK() throws -> (id: Int, key: AgreementKey) {
        let id = number("spk-current"), made = Double(number("spk-made"))
        let now = Date().timeIntervalSince1970
        if id > 0, now - made < spkLifetime, let handle = Vault.get("spk-\(id)") { return (id, AgreementKey(handle: handle)) }
        // Forget signed prekeys older than 30 days: what they protected can no longer be opened by anyone.
        if id > 0 {
            for old in max(1, id - 10)...id where now - Double(number("spk-made-\(old)")) > spkKeep { Vault.remove("spk-\(old)") }
        }
        let next = id + 1
        let key = try agreementKey("spk-\(next)", create: true)
        setNumber(next, "spk-current"); setNumber(Int(now), "spk-made"); setNumber(Int(now), "spk-made-\(next)")
        return (next, key)
    }

    private static func newPrekeys(_ count: Int) throws -> [[String: Any]] {
        var next = number("opk-next")
        var out: [[String: Any]] = []
        for _ in 0..<count {
            next += 1
            let key = try agreementKey("opk-\(next)", create: true)
            out.append(["id": next, "pub": try key.publicKey.x963Representation.base64EncodedString()])
            setNumber(next, "opk-next")
        }
        return out
    }

    /// Tell the server this phone's public keys, renew the signed prekey when due, keep one-time prekeys topped up.
    static func register(_ api: API) async {
        do {
            let identityKey = try identity(), signingKey = try signing(), spk = try currentSPK()
            let spkPublic = try spk.key.publicKey.x963Representation
            func body(_ prekeys: [[String: Any]]) throws -> [String: Any] {
                ["device_id": deviceID,
                 "identity": try identityKey.publicKey.x963Representation.base64EncodedString(),
                 "signing": try signingKey.publicKey.x963Representation.base64EncodedString(),
                 "spk_id": spk.id,
                 "spk": spkPublic.base64EncodedString(),
                 "spk_sig": try signingKey.sign(spkPublic).base64EncodedString(),
                 "prekeys": prekeys]
            }
            let firstTime = number("opk-next") == 0
            let left = try await api.registerDevice(try body(firstTime ? try newPrekeys(50) : []))
            if left < 20 { _ = try await api.registerDevice(try body(try newPrekeys(50))) }
        } catch {
            // No Secure Enclave or no Keychain: this phone can't send or open photos, and the app says so.
        }
    }

    // MARK: Seal and open

    static let noteAAD = Data("kanaf-note".utf8)

    private static func wrappingKey(_ material: Data) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: material), salt: Data(count: 32), info: info, outputByteCount: 32)
    }

    /// What each envelope's signature covers: its wrapped key, for one phone. AES-GCM then proves the note and photo
    /// were sealed with that key, and the sealed note names its habit, so nothing can be swapped in.
    private static func signedPart(eph: Data, wrapped: Data, device: String) -> Data {
        info + eph + wrapped + Data(device.utf8)
    }

    private static func publicAgreement(_ text: String) throws -> P256.KeyAgreement.PublicKey {
        guard let raw = Data(base64Encoded: text) else { throw Failure.badKey }
        return try P256.KeyAgreement.PublicKey(x963Representation: raw)
    }

    private static func publicSigning(_ text: String) throws -> P256.Signing.PublicKey {
        guard let raw = Data(base64Encoded: text) else { throw Failure.badKey }
        return try P256.Signing.PublicKey(x963Representation: raw)
    }

    struct Sealed { let note: Data?; let photo: Data?; let envelopes: [String: Envelope] }

    /// Seal a log's note (with its habit's name) and photo with one fresh key, and wrap that key for each phone.
    static func seal(note: String, habit: String, photo: Data?, for bundles: [Bundle]) throws -> Sealed {
        let key = SymmetricKey(size: .bits256)
        let plainNote = try JSONSerialization.data(withJSONObject: ["n": note, "h": habit])
        let note = try AES.GCM.seal(plainNote, using: key, authenticating: noteAAD).combined
        let photo = try photo.flatMap { try AES.GCM.seal($0, using: key, authenticating: photoAAD).combined }
        let rawKey = key.withUnsafeBytes { Data($0) }
        let signer = try signing()
        var envelopes: [String: Envelope] = [:]
        for b in bundles {
            guard let spkRaw = Data(base64Encoded: b.spk), let sigRaw = Data(base64Encoded: b.spkSig) else { throw Failure.badKey }
            // The signed prekey must be signed by that phone, so the server can't slip in its own.
            guard try publicSigning(b.signing).isValidSignature(.init(rawRepresentation: sigRaw), for: spkRaw) else { throw Failure.badSignature }
            let eph = P256.KeyAgreement.PrivateKey()    // used once, for this envelope, then gone
            func dh(_ k: P256.KeyAgreement.PublicKey) throws -> Data { try eph.sharedSecretFromKeyAgreement(with: k).withUnsafeBytes { Data($0) } }
            var material = try dh(publicAgreement(b.identity)) + dh(P256.KeyAgreement.PublicKey(x963Representation: spkRaw))
            if let opk = b.opk { material += try dh(publicAgreement(opk)) }
            guard let wrapped = try AES.GCM.seal(rawKey, using: wrappingKey(material), authenticating: Data(b.id.utf8)).combined
            else { throw Failure.badKey }
            let ephRaw = eph.publicKey.x963Representation
            let signature = try signer.sign(signedPart(eph: ephRaw, wrapped: wrapped, device: b.id))
            envelopes[b.id] = Envelope(v: 2, from: deviceID, eph: ephRaw.base64EncodedString(), spkId: b.spkId, opkId: b.opkId,
                                       wrapped: wrapped.base64EncodedString(), sig: signature.base64EncodedString())
        }
        return Sealed(note: note, photo: photo, envelopes: envelopes)
    }

    /// A log's key: kept from before, or unwrapped now from this phone's envelope. Unwrapping uses up the
    /// one-time prekey (destroyed at once), so the key is kept in the Keychain to open the note and photo later.
    static func logKey(_ logID: Int, envelope e: Envelope?, senderSigning: String?) throws -> SymmetricKey {
        if let kept = Vault.get("log-\(logID)") { return SymmetricKey(data: kept) }
        guard let e, let senderSigning, let ephRaw = Data(base64Encoded: e.eph), let wrapped = Data(base64Encoded: e.wrapped),
              let sig = Data(base64Encoded: e.sig) else { throw Failure.missingKey }
        guard try publicSigning(senderSigning).isValidSignature(.init(rawRepresentation: sig),
                for: signedPart(eph: ephRaw, wrapped: wrapped, device: deviceID)) else { throw Failure.badSignature }
        let eph = try P256.KeyAgreement.PublicKey(x963Representation: ephRaw)
        var material = try identity().secret(with: eph) + agreementKey("spk-\(e.spkId)", create: false).secret(with: eph)
        if let opkId = e.opkId { material += try agreementKey("opk-\(opkId)", create: false).secret(with: eph) }
        let rawKey = try AES.GCM.open(.init(combined: wrapped), using: wrappingKey(material), authenticating: Data(deviceID.utf8))
        Vault.set(rawKey, "log-\(logID)")
        if let opkId = e.opkId { Vault.remove("opk-\(opkId)") }   // used once: destroyed
        return SymmetricKey(data: rawKey)
    }

    /// The note, only if it was sealed for this log's habit.
    static func openNote(_ sealed: Data, key: SymmetricKey, habit: String) throws -> String {
        let plain = try AES.GCM.open(.init(combined: sealed), using: key, authenticating: noteAAD)
        guard let fields = try JSONSerialization.jsonObject(with: plain) as? [String: String], fields["h"] == habit
        else { throw Failure.badKey }
        return fields["n"] ?? ""
    }

    static func openPhoto(_ sealed: Data, key: SymmetricKey) throws -> Data {
        try AES.GCM.open(.init(combined: sealed), using: key, authenticating: photoAAD)
    }

    static func forgetLog(_ logID: Int) { Vault.remove("log-\(logID)") }

    /// A log key, passed around the app without importing CryptoKit everywhere.
    struct SymmetricKeyBox { let key: SymmetricKey; init(_ key: SymmetricKey) { self.key = key } }

    // MARK: Safety numbers

    /// 60 digits, the same on both phones, made from every phone key of the two of you.
    /// If they match when you compare them (in person or on a call), no one is in between.
    /// A new phone, or someone in between, changes the number.
    static func safetyNumber(_ devices: [Bundle], me: String, them: String) -> String {
        func half(_ person: String) -> String {
            var data = Data("Kanaf safety v1".utf8) + Data(person.utf8)
            for d in devices.filter({ $0.owner == person }).sorted(by: { $0.id < $1.id }) {
                data += Data((Data(base64Encoded: d.identity) ?? Data()) + (Data(base64Encoded: d.signing) ?? Data()))
            }
            let digest = Array(SHA512.hash(data: data))
            return (0..<6).map { chunk in
                let value = digest[(chunk * 5)..<(chunk * 5 + 5)].reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
                return String(format: "%05llu", value % 100000)
            }.joined()
        }
        return [me, them].sorted().map(half).joined()
    }

    /// The number you checked with this جار, or nil.
    static func verified(_ partner: String) -> String? { Vault.get("verified-\(partner)").map { String(decoding: $0, as: UTF8.self) } }
    static func markVerified(_ partner: String, number: String) { Vault.set(Data(number.utf8), "verified-\(partner)") }
    static func unverify(_ partner: String) { Vault.remove("verified-\(partner)") }

    /// Signing out: this phone's keys are destroyed. Photos already opened go too.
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
