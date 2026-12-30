import Foundation

func isValidChange<T: Equatable>(_ old: T,
                                 _ new: T,
                                 disabled: Bool = false,
                                 _ isValid: (T) -> Bool = { _ in true }) -> Bool
{
    old == new || !disabled && isValid(new)
}

func isValidReference(_ old: UUID?, _ new: UUID?, _ ids: Set<UUID>) -> Bool {
    isValidChange(old, new) { $0.map { ids.contains($0) } ?? true }
}

func isValidRemoteControlName<T: Named & Identifiable>(_ item: T, _ items: [T], _ oldItems: [T]) -> Bool
    where T.ID == UUID
{
    if oldItems.first(where: { $0.id == item.id })?.name == item.name {
        return true
    }
    return !item.name.isEmpty && !items.contains { $0.id != item.id && $0.name == item.name }
}

func hasUniqueRemoteControlIds(_ items: [some Identifiable]) -> Bool {
    Set(items.map(\.id)).count == items.count
}
