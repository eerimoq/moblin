import Foundation

func isValidRemoteControlDisplayUpdate(display: SettingsDisplay, new: SettingsDisplay) -> Bool {
    isValidChange(display.portraitVideoOffsetFromTop, new.portraitVideoOffsetFromTop) {
        (0 ... 1).contains($0)
    }
        && new.buttons.count == display.buttons.count
        && hasUniqueRemoteControlIds(new.buttons)
        && new.buttons.allSatisfy { isValidButton(display, $0) }
        && hasUniqueRemoteControlIds(new.networkInterfaceNames)
        && new.networkInterfaceNames.allSatisfy { isValidNetworkInterfaceName(display, $0) }
}

private func isValidButton(_ display: SettingsDisplay, _ new: SettingsQuickButton) -> Bool {
    guard let button = display.buttons.first(where: { $0.id == new.id }) else {
        return false
    }
    return isValidChange(button.page, new.page) { SettingsQuickButton.isValidPage(page: $0) }
        && isValidChange(button.enabled, new.enabled) { $0 || !button.isOn }
}

private func isValidNetworkInterfaceName(_ display: SettingsDisplay,
                                         _ new: SettingsNetworkInterfaceName) -> Bool
{
    display.networkInterfaceNames.contains { $0.id == new.id && $0.interfaceName == new.interfaceName }
}
