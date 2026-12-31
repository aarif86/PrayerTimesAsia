#if !targetEnvironment(macCatalyst)
import BackgroundTasks
import Foundation

/// Keeps prayer alerts going when the app has not been opened for days. iPhone decides when a
/// background refresh really runs (often once a day or less, and not at all if the phone is in
/// Low Power Mode or the person never opens the app), so this is a help, not a promise: the quiet
/// "Keep your prayer alerts going" reminder a day before alerts run out stays as the safety net.
enum AlertTopUp {
    static let id = "com.prayertimesasia.app.alerttopup"
    private static let triesKey = "placeNameTries"

    /// Call once, early at launch (before the app finishes starting).
    @MainActor static func register(_ model: AppModel) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: id, using: nil) { task in
            // Ask for the next one first, so a failure below never ends the chain.
            book(after: 6 * 3600)
            let box = TaskBox(task)
            task.expirationHandler = { box.finish(false) }
            Task { @MainActor in
                // The alerts first: nothing below may hold them up.
                model.scheduleNotifications(then: {
                    Task { @MainActor in
                        guard model.placeNameMissing else { box.finish(true); return }
                        // A move whose town name never came (weak signal at a border): ask again now, and in
                        // 15 minutes if that fails too. After four tries, wait for the usual 6 hours.
                        let tries = UserDefaults.standard.integer(forKey: triesKey)
                        if tries < 4 {
                            book(after: 15 * 60)
                            UserDefaults.standard.set(tries + 1, forKey: triesKey)
                        }
                        await model.retryPlaceName()
                        guard !model.placeNameMissing else { box.finish(true); return }
                        schedule()
                        // The alerts name the place.
                        model.scheduleNotifications(then: { box.finish(true) })
                    }
                })
            }
        }
    }

    /// Ask iOS to wake the app again no sooner than about 6 hours from now, or in 15 minutes when the name of the
    /// town is still missing.
    static func schedule(soon: Bool = false) {
        UserDefaults.standard.removeObject(forKey: triesKey)
        book(after: soon ? 15 * 60 : 6 * 3600)
    }

    private static func book(after seconds: TimeInterval) {
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = Date(timeIntervalSinceNow: seconds)
        try? BGTaskScheduler.shared.submit(request)
    }

    /// Finishes the task once, however many times it is told to.
    private final class TaskBox: @unchecked Sendable {
        private let task: BGTask
        private let lock = NSLock()
        private var done = false
        init(_ task: BGTask) { self.task = task }
        func finish(_ ok: Bool) {
            lock.lock(); defer { lock.unlock() }
            guard !done else { return }
            done = true
            task.setTaskCompleted(success: ok)
        }
    }
}
#endif
