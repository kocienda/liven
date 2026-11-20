// The Anthropic API key, kept in the user's keychain with Apple's Security framework and nowhere else: not in the
// defaults, not in a file, not in a log.

import Foundation
import Security

public enum AnthropicKey {
    static let service = "com.kocienda.liven.anthropic-api"
    static let account = "api-key"

    static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    /// Whether a key is kept, asked without reading it.
    public static var isSet: Bool {
        var match = query
        match[kSecMatchLimit as String] = kSecMatchLimitOne
        match[kSecReturnAttributes as String] = true
        return SecItemCopyMatching(match as CFDictionary, nil) == errSecSuccess
    }

    /// The key, read for a request; none when none is kept.
    public static func read() -> String? {
        var match = query
        match[kSecMatchLimit as String] = kSecMatchLimitOne
        match[kSecReturnData as String] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(match as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Keeps `key`, in place of any kept before.
    public static func save(_ key: String) throws {
        let data = Data(key.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
        let updated = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updated == errSecItemNotFound {
            var item = query
            item[kSecValueData as String] = data
            let added = SecItemAdd(item as CFDictionary, nil)
            guard added == errSecSuccess else { throw failure(added) }
        } else if updated != errSecSuccess {
            throw failure(updated)
        }
    }

    public static func remove() {
        SecItemDelete(query as CFDictionary)
    }

    private static func failure(_ status: OSStatus) -> ConnectionFailure {
        let why = SecCopyErrorMessageString(status, nil) as String? ?? "status \(status)"
        return ConnectionFailure("The key could not be kept in the keychain: \(why)")
    }
}
