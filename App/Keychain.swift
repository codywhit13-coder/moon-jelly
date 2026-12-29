import Foundation
import Security

/// Keeps the player's contest key where other apps and backups on other devices cannot read it.
enum Keychain {
    private static func query(_ name: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword, kSecAttrService: Bundle.main.bundleIdentifier ?? "game",
            kSecAttrAccount: name,
        ]
    }

    static func read(_ name: String) -> String? {
        var query = query(name)
        query[kSecReturnData] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
    }

    /// Returns false if it could not be saved. Nil removes it.
    @discardableResult
    static func save(_ value: String?, as name: String) -> Bool {
        let removed = SecItemDelete(query(name) as CFDictionary)
        guard let value else { return removed == errSecSuccess || removed == errSecItemNotFound }
        var item = query(name)
        item[kSecValueData] = Data(value.utf8)
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
