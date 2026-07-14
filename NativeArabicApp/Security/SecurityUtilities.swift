import Foundation
import Security

enum Redactor {
    static func redact(_ text: String) -> String {
        var redacted = text
        let patterns = [
            #"password=[^&\s]+"#,
            #"username=[^&\s]+"#,
            #"token=[^&\s]+"#,
            #"Bearer\s+[A-Za-z0-9._\-]+"#
        ]

        for pattern in patterns {
            redacted = redacted.replacingOccurrences(
                of: pattern,
                with: "[REDACTED]",
                options: .regularExpression
            )
        }
        return redacted
    }

    static func redactedURL(_ url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return "[REDACTED_URL]"
        }
        components.user = nil
        components.password = nil
        components.queryItems = components.queryItems?.map { item in
            if ["username", "password", "token"].contains(item.name.lowercased()) {
                return URLQueryItem(name: item.name, value: "[REDACTED]")
            }
            return item
        }
        return components.string ?? "[REDACTED_URL]"
    }

    static func localHash(_ value: String) -> String {
        let salted = "swift-plus-local-parental-\(value)"
        return Data(salted.utf8).base64EncodedString()
    }
}

protocol CredentialStore {
    func saveCredentials(username: String, password: String, accountID: UUID) throws
    func credentials(for accountID: UUID) throws -> IPTVCredentials
    func deleteCredentials(accountID: UUID)
}

enum CredentialStoreError: LocalizedError, Equatable {
    case missing
    case invalidData
    case keychain(OSStatus)

    var errorDescription: String? {
        switch self {
        case .missing:
            String(localized: "error.credentials_required")
        case .invalidData, .keychain:
            String(localized: "error.credential_storage")
        }
    }
}

final class KeychainCredentialStore: CredentialStore {
    private let service = "com.maher.SwiftPlus.iptv"

    func saveCredentials(username: String, password: String, accountID: UUID) throws {
        let payload = try JSONEncoder().encode(IPTVCredentialPayload(username: username, password: password))

        let lookup: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountID.uuidString
        ]
        let attributes: [String: Any] = [kSecValueData as String: payload]

        let updateStatus = SecItemUpdate(lookup as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }
        guard updateStatus == errSecItemNotFound else { throw CredentialStoreError.keychain(updateStatus) }

        var addQuery = lookup
        addQuery[kSecValueData as String] = payload
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw CredentialStoreError.keychain(addStatus) }
    }

    func credentials(for accountID: UUID) throws -> IPTVCredentials {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountID.uuidString,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status != errSecItemNotFound else { throw CredentialStoreError.missing }
        guard status == errSecSuccess else { throw CredentialStoreError.keychain(status) }
        guard let data = result as? Data else { throw CredentialStoreError.invalidData }
        let payload = try JSONDecoder().decode(IPTVCredentialPayload.self, from: data)
        return IPTVCredentials(username: payload.username, password: payload.password)
    }

    func deleteCredentials(accountID: UUID) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountID.uuidString
        ]
        SecItemDelete(query as CFDictionary)
    }
}

final class InMemoryCredentialStore: CredentialStore {
    private var storage: [UUID: IPTVCredentials] = [:]

    func saveCredentials(username: String, password: String, accountID: UUID) throws {
        storage[accountID] = IPTVCredentials(username: username, password: password)
    }

    func credentials(for accountID: UUID) throws -> IPTVCredentials {
        guard let credentials = storage[accountID] else { throw CredentialStoreError.missing }
        return credentials
    }

    func deleteCredentials(accountID: UUID) {
        storage.removeValue(forKey: accountID)
    }
}

private struct IPTVCredentialPayload: Codable {
    var username: String
    var password: String
}
