import Foundation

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
    guard !elements.isEmpty else {
        return .array(patchElements)
    }
    let ids = elements.compactMap(elementId)
    if ids.count == elements.count {
        return mergeArray(elements, ids, patchElements, patchElements.compactMap(elementId))
    }
    let types = elements.compactMap(elementType)
    if types.count == elements.count {
        return mergeArray(elements, types, patchElements, patchElements.compactMap(elementType))
    }
    return .array(patchElements)
}

private func mergeArray<T: Hashable>(_ elements: [RemoteControlJsonValue],
                                     _ keys: [T],
                                     _ patchElements: [RemoteControlJsonValue],
                                     _ patchKeys: [T]) -> RemoteControlJsonValue?
{
    guard patchKeys.count == patchElements.count, Set(patchKeys).count == patchKeys.count else {
        return nil
    }
    var mergedElements: [RemoteControlJsonValue] = []
    for (key, patchElement) in zip(patchKeys, patchElements) {
        guard let index = keys.firstIndex(of: key) else {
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

private func elementId(_ element: RemoteControlJsonValue) -> UUID? {
    guard case let .object(members) = element, case let .string(id) = members["id"] else {
        return nil
    }
    return UUID(uuidString: id)
}

private func elementType(_ element: RemoteControlJsonValue) -> String? {
    guard case let .object(members) = element, case let .string(type) = members["type"] else {
        return nil
    }
    return type
}

func remoteControlPatched<T: Codable>(_ object: T, _ patch: RemoteControlJsonValue) throws -> T? {
    guard case .object = patch,
          let value = jsonValue(object),
          let merged = remoteControlMergePatch(value, patch)
    else {
        return nil
    }
    return try decoded(T.self, merged, sent: patch)
}

func remoteControlDecoded<T: Decodable>(_ type: T.Type, _ value: RemoteControlJsonValue) throws -> T? {
    try decoded(type, value, sent: value)
}

private func decoded<T: Decodable>(_ type: T.Type,
                                   _ value: RemoteControlJsonValue,
                                   sent: RemoteControlJsonValue) throws -> T?
{
    guard let data = try? JSONEncoder().encode(value) else {
        return nil
    }
    let collector = InvalidMembersCollector()
    let decoder = JSONDecoder()
    decoder.userInfo[InvalidMembersCollector.userInfoKey] = collector
    let decoded = try? decoder.decode(type, from: data)
    let refused = collector.paths.filter { hasMember(sent, $0[...]) }
    guard refused.isEmpty else {
        throw "Unknown field or invalid value: \(refused.map(fieldName).joined(separator: ", "))."
    }
    return decoded
}

private func fieldName(_ path: [any CodingKey]) -> String {
    path.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
}

private func hasMember(_ value: RemoteControlJsonValue, _ path: ArraySlice<any CodingKey>) -> Bool {
    guard let key = path.first else {
        return true
    }
    switch value {
    case let .object(members):
        guard let member = members[key.stringValue] else {
            return false
        }
        return hasMember(member, path.dropFirst())
    case let .array(elements):
        guard let index = key.intValue, elements.indices.contains(index) else {
            return false
        }
        return hasMember(elements[index], path.dropFirst())
    default:
        return false
    }
}

private func jsonValue(_ object: some Encodable) -> RemoteControlJsonValue? {
    guard let data = try? JSONEncoder().encode(object) else {
        return nil
    }
    return try? JSONDecoder().decode(RemoteControlJsonValue.self, from: data)
}
