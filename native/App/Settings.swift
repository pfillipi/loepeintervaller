import LoepeKit
import SwiftUI

struct AppSettings: Codable, Equatable {
    enum Theme: String, Codable, CaseIterable {
        case auto, light, dark

        var colorScheme: ColorScheme? {
            switch self {
            case .auto: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    var beeps = true
    var voice = true
    var countdown = true
    var language = Language.preferred()
    var theme = Theme.auto
}

/// Liten JSON-lagring i UserDefaults.
enum Storage {
    static let blocks = "loep.blocks.v1"
    static let settings = "loep.settings.v1"

    static func load<T: Decodable>(_ key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func save(_ value: some Encodable, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
