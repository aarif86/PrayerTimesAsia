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

    /// The shared record from this or another of your devices.
    static func load() -> TrackerRecord? {
        var query = match
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(TrackerRecord.self, from: data)
    }

    /// Adds `record` to what is already shared (never replaces it with less) and returns the result.
    @discardableResult
    static func push(_ record: TrackerRecord) -> TrackerRecord {
        let shared = load().map { record.merged(with: $0) } ?? record
        guard !shared.isEmpty, shared != lastSaved, let data = try? JSONEncoder().encode(shared) else { return shared }
        lastSaved = shared
        var item = match
        item[kSecAttrSynchronizable as String] = kCFBooleanTrue!
        let update: [String: Any] = [kSecValueData as String: data,
                                     kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        let status = SecItemUpdate(item as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            item.merge(update) { $1 }
            SecItemAdd(item as CFDictionary, nil)
        }
        return shared
    }

    /// Removes the shared copy (Clear my data). Other devices still hold their own and may share it again.
    static func clear() {
        SecItemDelete(match as CFDictionary)
        lastSaved = nil
    }

    nonisolated(unsafe) private static var lastSaved: TrackerRecord?
}
