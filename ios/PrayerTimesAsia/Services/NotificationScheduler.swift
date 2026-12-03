import Foundation
import UserNotifications

/// Local notifications only - nothing is sent from a server. iOS allows 64
/// pending requests, so we keep 10 days × 6 times, extras trimmed first, and top up on every launch and in the background.
enum NotificationScheduler {
    struct Alert: Sendable {
        let id: String
        let title: String
        let body: String
        let fireDate: Date
        var sound: Azan.Sound = .standard
        /// Buzz only: quiet hours or the "Buzz only" switch.
        var silent = false
        /// The five prayers on time (and wake-up alarms). When the 60 slots are short, these keep the
        /// longest stretch; the extras (early reminders, nudges) are trimmed first.
        var essential = false
    }

    /// iOS keeps at most 64 pending; we use 60 and keep a few for the top-up reminder and the test.
    static let slots = 60
    /// Slots the extras may take at most, so the prayers always last at least about 7 days.
    static let extrasBudget = 20

    /// Which alerts to plan: the prayers on time first, then the extras that fall inside that stretch.
    static func choose(_ alerts: [Alert], now: Date, limit: Int = slots, extrasBudget: Int = extrasBudget) -> [Alert] {
        let future = alerts.filter { $0.fireDate > now }.sorted { $0.fireDate < $1.fireDate }
        let extras = future.filter { !$0.essential }
        guard !extras.isEmpty else { return Array(future.prefix(limit)) }
        let essentials = future.filter { $0.essential }
        let room = min(extras.count, extrasBudget, max(limit - 1, 0))
        let kept = Array(essentials.prefix(limit - room))
        guard let last = kept.last?.fireDate else { return Array(extras.prefix(limit)) }
        var chosen = kept + extras.filter { $0.fireDate <= last }.prefix(limit - kept.count)
        // Slots still free (few prayers planned, e.g. only nudges on): give them to the next extras.
        if chosen.count < limit {
            let have = Set(chosen.map(\.id))
            chosen += extras.filter { !have.contains($0.id) }.prefix(limit - chosen.count)
        }
        return chosen.sorted { $0.fireDate < $1.fireDate }
    }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// A sample alert about 3 seconds from now, the way a real one arrives. The person locks the
    /// screen (iOS shows no banner while the app is open). False when alerts are not allowed.
    static func sendTest(title: String, body: String, sound: Azan.Sound, silent: Bool, timeSensitive: Bool = true) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard await requestPermission() else { return false }
        // iOS shows nothing while the app is open unless told to: let the sample show its banner.
        center.delegate = ForegroundAlerts.shared
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = silent ? nil : Azan.notificationSound(sound)
        content.interruptionLevel = timeSensitive ? .timeSensitive : .active
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        do { try await center.add(UNNotificationRequest(identifier: "test", content: content, trigger: trigger)) } catch { return false }
        return true
    }

    private static let plannedUntilKey = "alerts.plannedUntil"

    /// The last alert waiting on this phone, or nil when none are. Shown in "Alerts not firing?".
    static var plannedUntil: Date? {
        let t = UserDefaults.standard.double(forKey: plannedUntilKey)
        return t > Date.now.timeIntervalSince1970 ? Date(timeIntervalSince1970: t) : nil
    }

    /// `topUp`: words for one quiet reminder sent a day before the alerts run out, so a phone whose
    /// app has not been opened still asks for it. Opening the app plans again and moves it later.
    static func reschedule(enabled: Bool, alerts: [Alert], timeSensitive: Bool = true, topUp: (title: String, body: String)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard enabled else { UserDefaults.standard.removeObject(forKey: plannedUntilKey); return }
        let now = Date.now
        let planned = choose(alerts, now: now)
        if let last = planned.last {
            UserDefaults.standard.set(last.fireDate.timeIntervalSince1970, forKey: plannedUntilKey)
            if let topUp {
                let at = max(now.addingTimeInterval(3600), last.fireDate.addingTimeInterval(-20 * 3600))
                if at < last.fireDate {
                    let content = UNMutableNotificationContent()
                    content.title = topUp.title
                    content.body = topUp.body
                    content.interruptionLevel = .active
                    let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: at)
                    center.add(UNNotificationRequest(identifier: "topup", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
                }
            }
        } else {
            UserDefaults.standard.removeObject(forKey: plannedUntilKey)
        }
        for alert in planned {
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = alert.silent ? nil : Azan.notificationSound(alert.sound)
            // Time Sensitive: rings through Focus (Work, Do Not Disturb...) so a
            // reminder isn't lost in a meeting. The capability is in the app's
            // entitlements (project.yml). The person can turn it off in Alerts and alarms.
            content.interruptionLevel = timeSensitive ? .timeSensitive : .active
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: alert.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: alert.id, content: content, trigger: trigger))
        }
    }
}

/// Shows the sample alert ("test") as a banner while the app is open. Real prayer alerts are left as they were:
/// nothing on screen when the app is already in front.
final class ForegroundAlerts: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = ForegroundAlerts()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        notification.request.identifier == "test" ? [.banner, .list, .sound] : []
    }
}
