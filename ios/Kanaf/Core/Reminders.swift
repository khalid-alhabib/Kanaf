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

    static func reschedule(loggedToday: Bool, streak: Int, lang: Lang, freezes: Int = 0, cancelAll: Bool = false) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["kanaf-freeze"])
        center.removePendingNotificationRequests(withIdentifiers: (0..<nights).map { "kanaf-night-\($0)" })
        center.removePendingNotificationRequests(withIdentifiers: (0..<nights).map { "kanaf-word-\($0)" })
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
            if night == 0 && streak > 0 && freezes > 0 {
                // A freeze would save it tonight: say so, so it isn't spent without knowing.
                line = lang.isArabic ? "لم تسجّل اليوم: سيُستعمل تجميد منتصف الليل ليحفظ سلسلتك (\(streak) يوم). سجّل الآن لتبقيه."
                                     : "No log today: a freeze will be used at midnight to save your \(streak)-day streak. Log now to keep it."
            } else if night == 0 && streak > 0 {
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
        // Not logged today and a freeze will be spent: tell them in the morning that it was.
        if !loggedToday && streak > 0 && freezes > 0,
           let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()),
           let fire = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) {
            let content = UNMutableNotificationContent()
            content.title = lang.isArabic ? "❄️ حُفظت سلسلتك" : "❄️ Your streak was saved"
            content.body = lang.isArabic
                ? "استُعمل تجميد أمس. بقي لك \(freezes - 1). سجّل اليوم حتى لا تنقطع."
                : "A freeze was used yesterday. \(freezes - 1) left. Log today so it doesn't break."
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            try? await center.add(UNNotificationRequest(identifier: "kanaf-freeze", content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
        await scheduleWords(center, lang: lang)
    }

    /// 8 am: today's word, and a saying on eloquence. A word a day.
    private static func scheduleWords(_ center: UNUserNotificationCenter, lang: Lang) async {
        let calendar = Calendar.current
        for day in 0..<nights {
            guard let date = calendar.date(byAdding: .day, value: day, to: Date()),
                  let fire = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: date), fire > Date(),
                  let entry = Lisan.shared.entry(day: Lisan.todayIndex + day) else { continue }
            let all = Sayings.eloquence
            let saying = all[(Lisan.todayIndex + day) % all.count]
            let content = UNMutableNotificationContent()
            // Labels in the app's language; the word, its meaning and the saying stay in Arabic.
            let word = entry.leaves.first?.w ?? entry.root
            content.title = lang.isArabic ? "كلمة اليوم: \(word)" : "Word of the day: \(word)"
            content.body = (entry.meanings.first.map { "\($0.w): \($0.m)" } ?? (lang.isArabic ? "تعلّم كلمة كل يوم." : "Learn a word a day."))
                + "\n\n\(saying.text)\n— \(saying.source)"
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            try? await center.add(UNNotificationRequest(identifier: "kanaf-word-\(day)", content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}
