import Foundation
import Security

struct APISettings: Codable, Equatable {
    var address = "https://api.dify.ai/v1"
    var key = ""
}

struct CredentialStore {
    static let dify = CredentialStore(service: "local.scenestudio.SceneStudio.api")

    let service: String

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "api-settings"]
    }

    func load() throws -> APISettings {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return APISettings() }
        guard status == errSecSuccess, let data = result as? Data else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return try JSONDecoder().decode(APISettings.self, from: data)
    }

    func save(_ settings: APISettings) throws {
        // Both fields live in the protected value, never in searchable attributes.
        let value = [kSecValueData as String: try JSONEncoder().encode(settings)]
        var status = SecItemUpdate(query as CFDictionary, value as CFDictionary)
        if status == errSecItemNotFound {
            var item = query
            item[kSecValueData as String] = value[kSecValueData as String]
            item[kSecAttrLabel as String] = "商品场景图 API"
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}
