import Foundation

protocol SettingsEnum: RawRepresentable<String>, CaseIterable, Codable {
    static var legacyNames: [String: Self] { get }
}

private func normalize(name: String) -> String {
    name.lowercased().filter { $0.isLetter || $0.isNumber }
}

extension SettingsEnum {
    static var legacyNames: [String: Self] {
        [:]
    }

    init?(name: String) {
        if let value = Self(rawValue: name) ?? Self.legacyNames[name] {
            self = value
            return
        }
        let normalizedName = normalize(name: name)
        guard let value = Self.allCases.first(where: { normalize(name: $0.rawValue) == normalizedName })
        else {
            return nil
        }
        self = value
    }

    init(from decoder: any Decoder) throws {
        let name = try decoder.singleValueContainer().decode(String.self)
        guard let value = Self(name: name) else {
            throw "Unknown \(Self.self) \(name)"
        }
        self = value
    }
}
