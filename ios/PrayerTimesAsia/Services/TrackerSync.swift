import Foundation
import Security

/// Your prayer tracker, kept in your own iCloud Keychain so your iPhone, iPad and
/// Mac on the same Apple ID share it. It is end-to-end encrypted by Apple and lives
/// in YOUR account: we have no server and cannot read it. If iCloud Keychain is off
/// the copy simply stays on this device. No sign in, no extra permission.
///
/// Only the tracker travels (TrackerRecord), never your place, alerts or other
/// settings, so a second device keeps its own home, language and look.
enum TrackerSync {
    private static let service = "com.prayertimesasia.tracker"
    private static let account = "tracker.v1"

    private static var match: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account,
         kSecAttrSynchronizable as String: kSecAttrSynchronizableAny]
    }

    /// The shared record from this or another of your devices. `readable` is false when the
    /// keychain could not be read (for example the phone is still locked), so nothing is assumed.
    static func read() -> (record: TrackerRecord?, readable: Bool) {
        var query = match
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return (nil, true) }
        guard status == errSecSuccess, let data = result as? Data else { return (nil, false) }
        return (try? JSONDecoder().decode(TrackerRecord.self, from: data), true)
    }

    static func load() -> TrackerRecord? { read().record }

    /// Called once this run has read the shared copy and merged it in, so what is saved after
    /// that is the full, current tracker and an untick on this device sticks.
    static func markPulled() { pulled = true }

    /// Saves `record` for your other devices. Before this run has read the shared copy it
    /// only adds to it (so a fresh device can never shrink it). Returns what was saved.
    @discardableResult
    static func push(_ record: TrackerRecord) -> TrackerRecord {
        let shared = pulled ? record : (load().map { record.merged(with: $0) } ?? record)
        guard !shared.isEmpty, shared != lastSaved, let data = try? JSONEncoder().encode(shared) else { return shared }
        var item = match
        item[kSecAttrSynchronizable as String] = kCFBooleanTrue!
        let update: [String: Any] = [kSecValueData as String: data,
                                     kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        var status = SecItemUpdate(item as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            item.merge(update) { $1 }
            status = SecItemAdd(item as CFDictionary, nil)
        }
        if status == errSecSuccess { lastSaved = shared }
        return shared
    }

    /// Removes the shared copy (Clear my data). Other devices still hold their own and may share it again.
    static func clear() {
        SecItemDelete(match as CFDictionary)
        lastSaved = nil
    }

    nonisolated(unsafe) private static var lastSaved: TrackerRecord?
    nonisolated(unsafe) private static var pulled = false
}
