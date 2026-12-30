import Foundation
@testable import Moblin
import Testing

private func json(_ text: String) -> RemoteControlJsonValue {
    try! JSONDecoder().decode(RemoteControlJsonValue.self, from: Data(text.utf8))
}

private func copy(_ display: SettingsDisplay) -> SettingsDisplay {
    try! JSONDecoder().decode(SettingsDisplay.self, from: JSONEncoder().encode(display))
}

private func networkInterfaceName(_ interfaceName: String, _ name: String) -> SettingsNetworkInterfaceName {
    let networkInterfaceName = SettingsNetworkInterfaceName()
    networkInterfaceName.interfaceName = interfaceName
    networkInterfaceName.name = name
    return networkInterfaceName
}

private func makeDisplay() -> SettingsDisplay {
    let display = SettingsDisplay()
    display.buttons = [
        SettingsQuickButton(type: .torch, imageOn: "", isOn: true),
        SettingsQuickButton(type: .mute, imageOn: ""),
    ]
    display.networkInterfaceNames = [networkInterfaceName("en5", "Modem"), networkInterfaceName("en6", "")]
    return display
}

private func isValid(_ edit: (SettingsDisplay) -> Void) -> Bool {
    let display = makeDisplay()
    let new = copy(display)
    edit(new)
    return isValidRemoteControlDisplayUpdate(display: display, new: new)
}

struct RemoteControlDisplayConfigValidationSuite {
    @Test
    func unchangedIsValid() {
        #expect(isValid { _ in })
    }

    @Test
    func togglesAndPickers() {
        #expect(isValid { $0.vibrate = true })
        #expect(isValid { $0.show.chat = false })
        #expect(isValid { $0.quickButtons.bigButtons = true })
        #expect(isValid { $0.externalDisplayContent = .mirror })
        #expect(isValid { $0.zoomAndSceneButtonsLayout = .vertical })
    }

    @Test
    func portraitVideoOffsetInRange() {
        #expect(isValid { $0.portraitVideoOffsetFromTop = 1 })
        #expect(!isValid { $0.portraitVideoOffsetFromTop = 1.1 })
        #expect(!isValid { $0.portraitVideoOffsetFromTop = -0.1 })
    }

    @Test
    func buttonsAreKept() {
        #expect(isValid { $0.buttons.reverse() })
        #expect(!isValid { $0.buttons.removeLast() })
        #expect(!isValid { $0.buttons.append(SettingsQuickButton(type: .record, imageOn: "")) })
        #expect(!isValid { $0.buttons[1] = $0.buttons[0] })
        #expect(!isValid { $0.buttons[1].type = .record })
    }

    @Test
    func buttonPage() {
        #expect(isValid { $0.buttons[0].page = controlBarPages })
        #expect(!isValid { $0.buttons[0].page = 0 })
        #expect(!isValid { $0.buttons[0].page = controlBarPages + 1 })
    }

    @Test
    func buttonEnabled() {
        #expect(isValid { $0.buttons[1].enabled = false })
        #expect(!isValid { $0.buttons[0].enabled = false })
    }

    @Test
    func buttonColor() {
        #expect(isValid { $0.buttons[0].backgroundColor = RgbColor(red: 1, green: 2, blue: 3) })
    }

    @Test
    func networkInterfaceNames() {
        #expect(isValid { $0.networkInterfaceNames[1].name = "Ethernet" })
        #expect(isValid { $0.networkInterfaceNames.removeFirst() })
        #expect(isValid { $0.networkInterfaceNames.reverse() })
        #expect(!isValid { $0.networkInterfaceNames.append(networkInterfaceName("en7", "")) })
        #expect(!isValid { $0.networkInterfaceNames[1].interfaceName = "en7" })
        #expect(!isValid { $0.networkInterfaceNames[1] = $0.networkInterfaceNames[0] })
    }

    @Test
    func responseHasButtonIds() throws {
        let message = RemoteControlMessageToAssistant.response(
            id: 1,
            result: .ok,
            data: .getDisplay(display: makeDisplay())
        )
        let text = try message.toJson()
        #expect(text.contains(#""id":"Torch""#))
        #expect(text.contains(#""id":"Mute""#))
    }

    @Test
    func patchKeepsTheRest() throws {
        let display = makeDisplay()
        display.vibrate = true
        let patch = json("""
        {"show":{"chat":false},"buttons":[{"id":"Mute","page":3},{"id":"Torch"}]}
        """)
        let patched = try #require(remoteControlPatched(display, patch))
        #expect(patched.vibrate)
        #expect(!patched.show.chat)
        #expect(patched.show.viewers)
        #expect(patched.buttons.map(\.type) == [.mute, .torch])
        #expect(patched.buttons.map(\.page) == [3, 1])
        #expect(isValidRemoteControlDisplayUpdate(display: display, new: patched))
    }

    @Test
    func patchWithoutEveryButtonIsInvalid() throws {
        let display = makeDisplay()
        let patch = json(#"{"buttons":[{"id":"Mute","page":3}]}"#)
        let patched = try #require(remoteControlPatched(display, patch))
        #expect(!isValidRemoteControlDisplayUpdate(display: display, new: patched))
    }

    @Test
    func patchCannotChangeButtonType() {
        let patch = json(#"{"buttons":[{"id":"Torch"},{"id":"Mute","type":"Record"}]}"#)
        #expect(remoteControlPatched(makeDisplay(), patch) == nil)
    }

    @Test
    func requestsDecode() throws {
        func decoded(_ text: String) throws -> RemoteControlRequest {
            try JSONDecoder().decode(RemoteControlRequest.self, from: Data(text.utf8))
        }
        guard case .getDisplay = try decoded(#"{"getDisplay":{}}"#) else {
            Issue.record("Not getDisplay")
            return
        }
        guard case let .updateDisplay(display: display) =
            try decoded(#"{"updateDisplay":{"display":{"vibrate":true}}}"#)
        else {
            Issue.record("Not updateDisplay")
            return
        }
        #expect(display.vibrate)
        #expect(display.lowBitrateWarning)
        guard case let .patchDisplay(patch: patch) =
            try decoded(#"{"patchDisplay":{"patch":{"vibrate":true}}}"#)
        else {
            Issue.record("Not patchDisplay")
            return
        }
        #expect(patch == json(#"{"vibrate":true}"#))
    }
}
