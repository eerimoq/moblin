import Foundation

extension CodingUserInfoKey {
    static let remoteControl = CodingUserInfoKey(rawValue: "remoteControl")!
}

func makeRemoteControlEncoder() -> JSONEncoder {
    let encoder = JSONEncoder()
    encoder.userInfo[.remoteControl] = true
    return encoder
}

enum RemoteControlJsonValue: Codable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([RemoteControlJsonValue])
    case object([String: RemoteControlJsonValue])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([RemoteControlJsonValue].self) {
            self = .array(value)
        } else {
            self = try .object(container.decode([String: RemoteControlJsonValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null:
            try container.encodeNil()
        case let .bool(value):
            try container.encode(value)
        case let .number(value):
            try container.encode(value)
        case let .string(value):
            try container.encode(value)
        case let .array(value):
            try container.encode(value)
        case let .object(value):
            try container.encode(value)
        }
    }
}

func remoteControlMergePatch(_ value: RemoteControlJsonValue,
                             _ patch: RemoteControlJsonValue) -> RemoteControlJsonValue?
{
    switch (value, patch) {
    case let (.object(members), .object(patchMembers)):
        isEnumCase(members) && isEnumCase(patchMembers) ? patch : mergeObject(members, patchMembers)
    case let (.array(elements), .array(patchElements)):
        mergeArray(elements, patchElements)
    case (.null, _), (_, .null), (.bool, .bool), (.number, .number), (.string, .string):
        patch
    default:
        nil
    }
}

private func isEnumCase(_ members: [String: RemoteControlJsonValue]) -> Bool {
    members.count == 1 && members.values.first == .object([:])
}

private func mergeObject(_ members: [String: RemoteControlJsonValue],
                         _ patchMembers: [String: RemoteControlJsonValue]) -> RemoteControlJsonValue?
{
    var members = members
    for (name, patchMember) in patchMembers {
        guard let member = remoteControlMergePatch(members[name] ?? .null, patchMember) else {
            return nil
        }
        members[name] = member
    }
    return .object(members)
}

private func mergeArray(_ elements: [RemoteControlJsonValue],
                        _ patchElements: [RemoteControlJsonValue]) -> RemoteControlJsonValue?
{
    let ids = elements.compactMap { elementId($0) }
    guard !elements.isEmpty, ids.count == elements.count else {
        return .array(patchElements)
    }
    let patchIds = patchElements.compactMap { elementId($0) }
    guard patchIds.count == patchElements.count, Set(patchIds).count == patchIds.count else {
        return nil
    }
    var mergedElements: [RemoteControlJsonValue] = []
    for (id, patchElement) in zip(patchIds, patchElements) {
        guard let index = ids.firstIndex(of: id) else {
            mergedElements.append(patchElement)
            continue
        }
        guard let element = remoteControlMergePatch(elements[index], patchElement) else {
            return nil
        }
        mergedElements.append(element)
    }
    return .array(mergedElements)
}

private func elementId(_ element: RemoteControlJsonValue) -> String? {
    guard case let .object(members) = element, case let .string(id) = members["id"] else {
        return nil
    }
    return id
}

func remoteControlPatched<T: Codable>(_ object: T, _ patch: RemoteControlJsonValue) -> T? {
    guard case .object = patch,
          let value = jsonValue(object),
          let merged = remoteControlMergePatch(value, patch),
          let data = try? JSONEncoder().encode(merged),
          let patched = try? JSONDecoder().decode(T.self, from: data),
          let patchedValue = jsonValue(patched),
          isKept(merged, in: patchedValue)
    else {
        return nil
    }
    return patched
}

private func jsonValue(_ object: some Encodable) -> RemoteControlJsonValue? {
    guard let data = try? makeRemoteControlEncoder().encode(object) else {
        return nil
    }
    return try? JSONDecoder().decode(RemoteControlJsonValue.self, from: data)
}

private func isKept(_ value: RemoteControlJsonValue, in decoded: RemoteControlJsonValue) -> Bool {
    switch (value, decoded) {
    case let (.object(members), .object(decodedMembers)):
        members.allSatisfy { name, member in
            isKept(member, in: decodedMembers[name] ?? .null)
        }
    case let (.array(elements), .array(decodedElements)):
        elements.count == decodedElements.count
            && zip(elements, decodedElements).allSatisfy { isKept($0, in: $1) }
    case let (.number(number), .number(decodedNumber)):
        number == decodedNumber || Float(number) == Float(decodedNumber)
    default:
        value == decoded
    }
}
