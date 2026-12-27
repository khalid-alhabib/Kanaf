import CryptoKit
import XCTest
@testable import Kanaf

/// Proof that Kanaf's notes and photos are end-to-end encrypted, using the app's own E2E code
/// (CryptoKit, the Keychain). In the Simulator the keys are software keys; on an iPhone the same
/// code makes them inside the Secure Enclave.
final class E2ETests: XCTestCase {

    /// Another phone (Bader's, or one the server made up), with its private keys kept here in the test.
    struct Phone {
        let id: String, owner: String
        let identity = P256.KeyAgreement.PrivateKey()
        let signing = P256.Signing.PrivateKey()
        let spk = P256.KeyAgreement.PrivateKey()
        let opk = P256.KeyAgreement.PrivateKey()

        var bundle: E2E.Bundle {
            let spkRaw = spk.publicKey.x963Representation
            return E2E.Bundle(id: id, owner: owner,
                              identity: identity.publicKey.x963Representation.base64EncodedString(),
                              signing: signing.publicKey.x963Representation.base64EncodedString(),
                              spkId: 1, spk: spkRaw.base64EncodedString(),
                              spkSig: try! signing.signature(for: spkRaw).rawRepresentation.base64EncodedString(),
                              opkId: 1, opk: opk.publicKey.x963Representation.base64EncodedString())
        }

        /// What that phone's app does to open its envelope (the same steps as E2E.logKey).
        func open(_ e: E2E.Envelope, senderSigning: P256.Signing.PublicKey) throws -> SymmetricKey {
            let eph = try P256.KeyAgreement.PublicKey(x963Representation: Data(base64Encoded: e.eph)!)
            let wrapped = Data(base64Encoded: e.wrapped)!
            let signed = E2E.info + Data(base64Encoded: e.eph)! + wrapped + Data(id.utf8)
            guard senderSigning.isValidSignature(try .init(rawRepresentation: Data(base64Encoded: e.sig)!), for: signed)
            else { throw E2E.Failure.badSignature }
            func dh(_ k: P256.KeyAgreement.PrivateKey) throws -> Data {
                try k.sharedSecretFromKeyAgreement(with: eph).withUnsafeBytes { Data($0) }
            }
            let material = try dh(identity) + dh(spk) + dh(opk)
            let key = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: material), salt: Data(count: 32),
                                             info: E2E.info, outputByteCount: 32)
            return SymmetricKey(data: try AES.GCM.open(.init(combined: wrapped), using: key, authenticating: Data(id.utf8)))
        }
    }

    let note = "KANAF-SECRET-NOTE ركضت ٥ كم"
    let photo = Data("KANAF-SECRET-PHOTO".utf8) + Data((0..<4096).map { UInt8($0 % 251) })
    var bader: Phone!

    override func setUpWithError() throws {
        E2E.forget()                        // a clean Keychain for each test
        bader = Phone(id: "bader-phone-0000001", owner: "bader")
    }

    override func tearDown() { E2E.forget() }

    /// This phone's bundle, made from its real keys in the Keychain (as E2E.register does).
    func myBundle(opk: Int = 900) throws -> E2E.Bundle {
        let spk = P256.KeyAgreement.PrivateKey(), one = P256.KeyAgreement.PrivateKey()
        Vault.set(spk.rawRepresentation, "spk-900")
        Vault.set(one.rawRepresentation, "opk-\(opk)")
        let spkRaw = spk.publicKey.x963Representation
        return E2E.Bundle(id: E2E.deviceID, owner: "me",
                          identity: try E2E.identity().publicKey.x963Representation.base64EncodedString(),
                          signing: try E2E.signing().publicKey.x963Representation.base64EncodedString(),
                          spkId: 900, spk: spkRaw.base64EncodedString(),
                          spkSig: try E2E.signing().sign(spkRaw).base64EncodedString(),
                          opkId: opk, opk: one.publicKey.x963Representation.base64EncodedString())
    }

    var mySigning: String { try! E2E.signing().publicKey.x963Representation.base64EncodedString() }
    var mySigningKey: P256.Signing.PublicKey { try! E2E.signing().publicKey }

    // MARK: It works

    func testMyOtherPhoneOpensNoteAndPhoto() throws {
        let sealed = try E2E.seal(note: note, habit: "Run", photo: photo, for: [try myBundle()])
        let key = try E2E.logKey(1, envelope: sealed.envelopes[E2E.deviceID], senderSigning: mySigning)
        XCTAssertEqual(try E2E.openNote(sealed.note!, key: key, habit: "Run"), note)
        XCTAssertEqual(try E2E.openPhoto(sealed.photo!, key: key), photo)
    }

    func testPartnerOpensNoteAndPhoto() throws {
        let sealed = try E2E.seal(note: note, habit: "Run", photo: photo, for: [try myBundle(), bader.bundle])
        let key = try bader.open(sealed.envelopes[bader.id]!, senderSigning: mySigningKey)
        XCTAssertEqual(try E2E.openNote(sealed.note!, key: key, habit: "Run"), note)
        XCTAssertEqual(try E2E.openPhoto(sealed.photo!, key: key), photo)
    }

    // MARK: The server sees nothing

    func testEverythingSentIsUnreadable() throws {
        let sealed = try E2E.seal(note: note, habit: "Run", photo: photo, for: [try myBundle(), bader.bundle])
        let sent = sealed.note! + sealed.photo! + (try JSONEncoder().encode(sealed.envelopes))
        for secret in ["KANAF-SECRET-NOTE", "ركضت", "KANAF-SECRET-PHOTO"] {
            XCTAssertNil(sent.range(of: Data(secret.utf8)), "\(secret) leaked into what the server gets")
        }
        // Not even the key travels: the raw log key isn't anywhere in what's sent.
        let key = try bader.open(sealed.envelopes[bader.id]!, senderSigning: mySigningKey)
        XCTAssertNil(sent.range(of: key.withUnsafeBytes { Data($0) }))
    }

    func testServerCannotOpenWithoutAPhonesPrivateKeys() throws {
        let sealed = try E2E.seal(note: note, habit: "Run", photo: photo, for: [bader.bundle, try myBundle()])
        // The server knows every public key; a phone it made up has none of the real private keys.
        let impostor = Phone(id: bader.id, owner: "bader")
        XCTAssertThrowsError(try impostor.open(sealed.envelopes[bader.id]!, senderSigning: mySigningKey))
        // A guessed key opens nothing either.
        XCTAssertThrowsError(try E2E.openNote(sealed.note!, key: SymmetricKey(size: .bits256), habit: "Run"))
    }

    // MARK: Tampering is caught

    func testFlippedByteWithTheRightKeyIsRejected() throws {
        let s = try E2E.seal(note: note, habit: "Run", photo: photo, for: [try myBundle()])
        let key = try E2E.logKey(3, envelope: s.envelopes[E2E.deviceID], senderSigning: mySigning)
        var note = s.note!, pic = s.photo!
        note[note.count / 2] ^= 0x80; pic[pic.count / 2] ^= 0x80
        XCTAssertThrowsError(try E2E.openNote(note, key: key, habit: "Run"))
        XCTAssertThrowsError(try E2E.openPhoto(pic, key: key))
    }

    func testNoteMovedToAnotherHabitIsRejected() throws {
        let s = try E2E.seal(note: note, habit: "Stayed clean", photo: nil, for: [try myBundle()])
        let key = try E2E.logKey(4, envelope: s.envelopes[E2E.deviceID], senderSigning: mySigning)
        XCTAssertThrowsError(try E2E.openNote(s.note!, key: key, habit: "Run"))
    }

    func testServerSwappedPrekeyIsRefusedBeforeSealing() throws {
        // The server keeps Bader's real signing key but slips in its own prekey: the signature won't match.
        let real = bader.bundle
        let fake = E2E.Bundle(id: real.id, owner: real.owner, identity: real.identity, signing: real.signing,
                              spkId: real.spkId, spk: P256.KeyAgreement.PrivateKey().publicKey.x963Representation.base64EncodedString(),
                              spkSig: real.spkSig, opkId: real.opkId, opk: real.opk)
        XCTAssertThrowsError(try E2E.seal(note: note, habit: "Run", photo: nil, for: [fake])) {
            guard case E2E.Failure.badSignature = $0 else { return XCTFail("expected badSignature, got \($0)") }
        }
    }

    func testEnvelopeNotSignedBySenderIsRefused() throws {
        let s = try E2E.seal(note: note, habit: "Run", photo: nil, for: [try myBundle()])
        let someoneElse = P256.Signing.PrivateKey().publicKey.x963Representation.base64EncodedString()
        XCTAssertThrowsError(try E2E.logKey(5, envelope: s.envelopes[E2E.deviceID], senderSigning: someoneElse)) {
            guard case E2E.Failure.badSignature = $0 else { return XCTFail("expected badSignature, got \($0)") }
        }
    }

    // MARK: Forward secrecy

    func testOneTimePrekeyIsDestroyedAfterUse() throws {
        let s = try E2E.seal(note: note, habit: "Run", photo: nil, for: [try myBundle(opk: 950)])
        XCTAssertNotNil(Vault.get("opk-950"))
        _ = try E2E.logKey(6, envelope: s.envelopes[E2E.deviceID], senderSigning: mySigning)
        XCTAssertNil(Vault.get("opk-950"), "the one-time prekey must be gone once used")
        // With the prekey gone, the envelope can never be unwrapped again (only the kept log key opens it).
        E2E.forgetLog(6)
        XCTAssertThrowsError(try E2E.logKey(6, envelope: s.envelopes[E2E.deviceID], senderSigning: mySigning))
    }

    func testEachLogGetsAFreshKey() throws {
        let b = try myBundle()
        let one = try E2E.seal(note: note, habit: "Run", photo: nil, for: [b])
        let two = try E2E.seal(note: note, habit: "Run", photo: nil, for: [b])
        XCTAssertNotEqual(one.note, two.note)
        XCTAssertNotEqual(one.envelopes[b.id]?.eph, two.envelopes[b.id]?.eph)
    }

    // MARK: Safety numbers

    func testSafetyNumberIsTheSameOnBothPhones() throws {
        let devices = [try myBundle(), bader.bundle]
        XCTAssertEqual(E2E.safetyNumber(devices, me: "me", them: "bader"),
                       E2E.safetyNumber(devices.reversed(), me: "bader", them: "me"))
        XCTAssertEqual(E2E.safetyNumber(devices, me: "me", them: "bader").count, 60)
    }

    func testSafetyNumberChangesWhenTheServerAddsAPhone() throws {
        let honest = [try myBundle(), bader.bundle]
        let injected = honest + [Phone(id: "server-made-0000001", owner: "bader").bundle]
        XCTAssertNotEqual(E2E.safetyNumber(honest, me: "me", them: "bader"),
                          E2E.safetyNumber(injected, me: "me", them: "bader"))
    }

    // MARK: The gap (documented, not hidden)

    /// GAP: seal() wraps the key for every phone the server lists. If you and your جار have never compared
    /// safety numbers, the app doesn't stop sending, so a phone the server made up gets a key it can open.
    /// Once you've compared (E2E.verified), AppModel refuses to send when the number changes.
    /// This test passes today on purpose, to show the gap; it should fail once sending requires a checked number.
    func testGap_BeforeComparingSafetyNumbers_AnInjectedPhoneCanOpen() throws {
        let server = Phone(id: "server-made-0000001", owner: "bader")
        let sealed = try E2E.seal(note: note, habit: "Run", photo: nil, for: [try myBundle(), bader.bundle, server.bundle])
        let key = try server.open(sealed.envelopes[server.id]!, senderSigning: mySigningKey)
        XCTAssertEqual(try E2E.openNote(sealed.note!, key: key, habit: "Run"), note)
    }
}

/// Over the wire to a local test server (never the real one). Runs only when KANAF_PROOF_TOKEN is set.
final class E2EWireTests: XCTestCase {
    func testLogTravelsSealed() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let token = env["KANAF_PROOF_TOKEN"], env["KANAF_BASE_URL"]?.contains("127.0.0.1") == true
        else { throw XCTSkip("set KANAF_PROOF_TOKEN and KANAF_BASE_URL=http://127.0.0.1:5055") }
        E2E.forget()
        let api = API(token: token)
        await E2E.register(api)                         // real keys, real request
        let bundles = try await api.keyBundles()
        XCTAssertTrue(bundles.contains { $0.id == E2E.deviceID }, "this phone registered")
        let sealed = try E2E.seal(note: "KANAF-SECRET-NOTE ركضت ٥ كم", habit: "Run",
                                  photo: Data("KANAF-SECRET-PHOTO".utf8) + Data(repeating: 7, count: 2048), for: bundles)
        try await api.log(habit: "Run", sealed: sealed)  // the app's real upload
        E2E.forget()
    }
}
