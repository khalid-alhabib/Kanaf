import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// The only thing the widget knows: your streak and whether you've written today.
/// Shared through an App Group; nothing else from the app leaves it.
enum WidgetShare {
    static let group = "group.io.github.khalid-alhabib.kanaf"
    private static var store: UserDefaults? { UserDefaults(suiteName: group) }

    static var streak: Int { store?.integer(forKey: "streak") ?? 0 }
    /// False when the app hasn't shared a streak (or can't: an App Group needs a paid developer account).
    /// The widget then shows only «دوّن», never a made-up 0.
    static var known: Bool { store?.object(forKey: "streak") != nil }
    static var doneToday: Bool {
        guard let day = store?.string(forKey: "doneDay") else { return false }
        return day == today
    }

    /// Called by the app after it loads; refreshes the widget only when something changed.
    static func save(streak: Int, doneToday: Bool) {
        guard let store else { return }
        let changed = store.integer(forKey: "streak") != streak || Self.doneToday != doneToday
        store.set(streak, forKey: "streak")
        store.set(doneToday ? today : nil, forKey: "doneDay")
        #if canImport(WidgetKit)
        if changed { WidgetCenter.shared.reloadAllTimelines() }
        #endif
    }

    private static var today: String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}
