import Foundation
import UserNotifications

/// Opt-in, local, gentle reminders. (Kelly, Dec 30: notifications on every game; no spam; settings toggle.)
/// Rule: at most ONE reminder is ever pending. Every time the player opens the app it is moved to tomorrow
/// at 6 pm. If they stay away it fires once and then nothing more until they come back.
enum Notifier {
    private static let requestID = "ps.comeback"

    private static let lines = [
        "A page on the shelf is waiting for a little color.",
        "The cat in the window says hello.",
        "Pigment Hollow is quiet tonight. Come paint a page?",
        "Your shelf has room for one more finished page.",
        "A cozy minute with a coloring page?"
    ]

    /// Turn reminders on or off from Settings. Asks iOS for permission only when the player turns them on.
    static func setEnabled(_ on: Bool, completion: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        guard on else {
            ProgressStore.remindersOn = false
            center.removePendingNotificationRequests(withIdentifiers: [requestID])
            completion(false)
            return
        }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async {
                ProgressStore.remindersOn = granted
                if granted { reschedule() }
                completion(granted)
            }
        }
    }

    /// Call when the app becomes active. Cancels what is pending and schedules one reminder for tomorrow 6 pm.
    static func reschedule() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [requestID])
        guard ProgressStore.remindersOn else { return }

        let cal = Calendar.current
        guard let tomorrow = cal.date(byAdding: .day, value: 1, to: Date()) else { return }
        var parts = cal.dateComponents([.year, .month, .day], from: tomorrow)
        parts.hour = 18
        let day = cal.ordinality(of: .day, in: .year, for: tomorrow) ?? 0

        let content = UNMutableNotificationContent()
        content.title = "Painted Shelf"
        // Kelly, Dec 31: the reminder may mention the streak, gently (no pressure wording). Still one reminder after a day away.
        // Only when today's daily is done: then the streak is still alive at tomorrow 6 pm, so the line is true when it arrives.
        let st = Daily.stats(ProgressStore.dailyDone, today: Daily.key(), archive: ProgressStore.dailyArchive)
        content.body = (st.doneToday && st.current > 0)
            ? "Today's picture is ready whenever you are. Your \(st.current)-day streak is happy to wait."
            : lines[day % lines.count]
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        center.add(UNNotificationRequest(identifier: requestID, content: content, trigger: trigger))
    }
}
