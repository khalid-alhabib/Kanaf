import Foundation
import UserNotifications

/// Nightly nudges on this iPhone, each with a بيت. They are made on the phone itself, so they work
/// without any push server. Only on days you haven't logged; logging cancels tonight's.
enum Reminders {
    static let hour = 21          // 9 pm, phone's own time
    static let nights = 14        // keep two weeks scheduled; refreshed every time the app loads

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func reschedule(loggedToday: Bool, streak: Int, lang: Lang, cancelAll: Bool = false) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<nights).map { "kanaf-night-\($0)" })
        if cancelAll { return }
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }

        let calendar = Calendar.current
        for night in 0..<nights {
            if night == 0 && loggedToday { continue }   // already done today: no nudge tonight
            guard let day = calendar.date(byAdding: .day, value: night, to: Date()),
                  let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day),
                  fire > Date() else { continue }

            let verse = Poetry.pick(night % 2 == 0 ? "effort" : nil)   // a verse or a hadith
            let content = UNMutableNotificationContent()
            content.title = "كنف"
            let line: String
            if night == 0 && streak > 0 {
                line = lang.isArabic ? "سلسلتك \(streak) يوم تنتهي منتصف الليل. سجّل الآن."
                                     : "Your \(streak)-day streak ends at midnight. Log it now."
            } else {
                line = lang.isArabic ? "لم تسجّل اليوم بعد." : "You haven't logged today yet."
            }
            content.body = line + "\n\n" + verse.notificationText
            content.sound = .default

            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "kanaf-night-\(night)", content: content, trigger: trigger))
        }
    }
}
