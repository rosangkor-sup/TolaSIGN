import Foundation
import Security

enum KeychainStore {
    private static let service = "com.tola.tolasign.certificate"

    private static func baseQuery(for id: UUID) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: id.uuidString,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any
        ]
    }

    static func savePassword(_ password: String, for id: UUID) throws {
        let data = Data(password.utf8)
        _ = SecItemDelete(baseQuery(for: id) as CFDictionary)

        var query = baseQuery(for: id)
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw TolaSIGNError.underlying("Could not save the certificate password (Keychain status \(status)).")
        }
    }

    static func password(for id: UUID) -> String? {
        var query = baseQuery(for: id)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func deletePassword(for id: UUID) {
        _ = SecItemDelete(baseQuery(for: id) as CFDictionary)
    }
}
