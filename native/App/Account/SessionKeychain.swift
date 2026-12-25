import Foundation
import LoepeKit
import Security

/// Innloggingen ligger i nøkkelringen på denne telefonen, og følger ikke med i sikkerhetskopier.
enum SessionKeychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "no.loepeintervaller.app.session",
        kSecAttrAccount as String: "supabase",
    ]

    static func load() -> CloudSession? {
        var search = query
        search[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess, let data = result as? Data
        else { return nil }
        return try? JSONDecoder().decode(CloudSession.self, from: data)
    }

    static func save(_ session: CloudSession?) {
        SecItemDelete(query as CFDictionary)
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        var item = query
        item[kSecValueData as String] = data
        // Må kunne leses når en økt slutter med låst skjerm.
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        if status != errSecSuccess { print("Kunne ikke lagre innloggingen: \(status)") }
    }
}
