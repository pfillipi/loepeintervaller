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
    var countdownSeconds = 3
    var language = Language.preferred()
    var theme = Theme.auto
}

extension AppSettings {
    /// Felter som mangler får standardverdien, så lagrede innstillinger overlever nye versjoner.
    init(from decoder: Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        beeps = try values.decodeIfPresent(Bool.self, forKey: .beeps) ?? beeps
        voice = try values.decodeIfPresent(Bool.self, forKey: .voice) ?? voice
        countdown = try values.decodeIfPresent(Bool.self, forKey: .countdown) ?? countdown
        countdownSeconds = try values.decodeIfPresent(Int.self, forKey: .countdownSeconds) ?? countdownSeconds
        language = try values.decodeIfPresent(Language.self, forKey: .language) ?? language
        theme = try values.decodeIfPresent(Theme.self, forKey: .theme) ?? theme
    }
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
