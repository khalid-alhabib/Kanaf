import Foundation
import Security
#if canImport(WidgetKit)
import WidgetKit
#endif

/// The only thing the widget knows: your streak and whether you've written today.
/// Shared through one keychain item that the app and the widget can both open (a keychain group,
/// which works on a free developer account, unlike an App Group); nothing else from the app leaves it.
enum WidgetShare {
    private struct Shared: Codable { var streak: Int; var doneDay: String? }

    private static let service = "kanaf.widget"
    /// "<team>.io.github.khalid-alhabib.kanaf.shared", the team prefix from Info.plist.
    private static var accessGroup: String? {
        guard let prefix = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as? String,
              !prefix.isEmpty, !prefix.hasPrefix("$") else { return nil }
        return prefix + "io.github.khalid-alhabib.kanaf.shared"
    }

    private static func query() -> [String: Any]? {
        guard let accessGroup else { return nil }
        return [kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: "today",
                kSecAttrAccessGroup as String: accessGroup]
    }

    private static func load() -> Shared? {
        guard var q = query() else { return nil }
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return try? JSONDecoder().decode(Shared.self, from: data)
    }

    private static func store(_ value: Shared) {
        guard let q = query(), let data = try? JSONEncoder().encode(value) else { return }
        // Readable after the first unlock, so the widget still shows it while the phone is locked.
        let attrs: [String: Any] = [kSecValueData as String: data,
                                    kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        if SecItemUpdate(q as CFDictionary, attrs as CFDictionary) == errSecItemNotFound {
            SecItemAdd(q.merging(attrs) { $1 } as CFDictionary, nil)
        }
    }

    static var streak: Int { load()?.streak ?? 0 }
    /// False when the app hasn't shared a streak yet. The widget then shows only «دوّن», never a made-up 0.
    static var known: Bool { load() != nil }
    static var doneToday: Bool { load()?.doneDay == today }

    /// Called by the app after it loads; refreshes the widget only when something changed.
    static func save(streak: Int, doneToday: Bool) {
        let old = load()
        let new = Shared(streak: streak, doneDay: doneToday ? today : nil)
        guard old?.streak != new.streak || old?.doneDay != new.doneDay else { return }
        store(new)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    private static var today: String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}
