import Foundation
@testable import Moblin
import Testing

private let sceneId = UUID()
private let deletedSceneId = UUID()
private let switcherId = UUID()
private let presetId = UUID()
private let djiDeviceId = UUID()

private func modified(_ macros: SettingsMacros,
                      _ edit: (SettingsMacros) -> Void = { _ in }) -> [SettingsMacrosMacro]
{
    let macros = try! JSONDecoder().decode(SettingsMacros.self, from: JSONEncoder().encode(macros))
    edit(macros)
    return macros.macros
}

private func encoded(_ value: some Encodable) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try! String(bytes: encoder.encode(value), encoding: .utf8)!
}

private func macro(_ name: String, _ actions: [SettingsMacrosAction] = []) -> SettingsMacrosMacro {
    let macro = SettingsMacrosMacro()
    macro.name = name
    macro.actions = actions
    return macro
}

private func action(_ function: SettingsMacrosActionFunction) -> SettingsMacrosAction {
    let action = SettingsMacrosAction()
    action.function = function
    return action
}

struct RemoteControlMacrosValidationSuite {
    final class Fixture {
        let database = Database()

        init() {
            let scene = SettingsScene(name: "Main")
            scene.id = sceneId
            database.scenes = [scene]
            let switcher = SettingsAutoSceneSwitcher()
            switcher.id = switcherId
            database.autoSceneSwitchers.switchers = [switcher]
            let preset = SettingsGimbalPreset()
            preset.id = presetId
            database.gimbal.presets = [preset]
            let device = SettingsDjiDevice()
            device.id = djiDeviceId
            database.djiDevices.devices = [device]
            let dangling = action(.scene)
            dangling.sceneId = deletedSceneId
            dangling.sceneIds = [deletedSceneId]
            dangling.delay = 0
            database.macros.macros = [macro("Intro", [dangling, action(.delay)]), macro("Loop")]
        }
    }

    struct MacrosCase: CustomTestStringConvertible {
        let testDescription: String
        let edit: @Sendable (SettingsMacros) -> Void

        init(_ description: String, edit: @escaping @Sendable (SettingsMacros) -> Void) {
            testDescription = description
            self.edit = edit
        }
    }

    @Test
    func echoIsAccepted() {
        let fixture = Fixture()
        #expect(isValidRemoteControlMacrosUpdate(database: fixture.database,
                                                 new: modified(fixture.database.macros)))
    }

    @Test(arguments: [
        MacrosCase("Empty name") { $0.macros[0].name = "" },
        MacrosCase("Name of another macro") { $0.macros[1].name = "Intro" },
        MacrosCase("New macro with the name of another") { $0.macros.append(macro("Loop")) },
        MacrosCase("Two macros with the same id") { $0.macros[1].id = $0.macros[0].id },
        MacrosCase("Repeat count zero") { $0.macros[0].repeatCount = 0 },
        MacrosCase("Repeat count too big") { $0.macros[0].repeatCount = 1_000_001 },
        MacrosCase("Two actions with the same id") { $0.macros[0].actions[1].id = $0.macros[0].actions[0].id
        },
        MacrosCase("Zoom too small") { $0.macros[0].actions[1].zoomX = 0.4 },
        MacrosCase("Zoom not finite") { $0.macros[0].actions[1].zoomX = .infinity },
        MacrosCase("Delay too short") { $0.macros[0].actions[1].delay = 0.5 },
        MacrosCase("Delay too long") { $0.macros[0].actions[1].delay = 61 },
        MacrosCase("New action with delay too long") {
            let delay = action(.delay)
            delay.delay = 61
            $0.macros[1].actions.append(delay)
        },
        MacrosCase("No actions to run") { $0.macros[0].actions[1].ifRunCount = 0 },
        MacrosCase("Too many actions to run") { $0.macros[0].actions[1].ifRunCount = 11 },
        MacrosCase("Unknown scene") { $0.macros[0].actions[1].sceneId = deletedSceneId },
        MacrosCase("Unknown event scene") { $0.macros[0].actions[1].eventSceneId = UUID() },
        MacrosCase("Unknown scene enabled") { $0.macros[0].actions[1].sceneIds = [UUID()] },
        MacrosCase("Unknown auto scene switcher") { $0.macros[0].actions[1].autoSceneSwitcherId = UUID() },
        MacrosCase("Unknown gimbal preset") { $0.macros[0].actions[1].gimbalPresetId = UUID() },
        MacrosCase("Unknown sound") { $0.macros[0].actions[1].soundId = UUID() },
        MacrosCase("Unknown macro") { $0.macros[0].actions[1].macroId = UUID() },
        MacrosCase("Unknown DJI device") { $0.macros[0].actions[1].djiDevices = [UUID()] },
        MacrosCase("Button that is not a filter") { $0.macros[0].actions[1].filters = [.torch] },
    ])
    func invalidChangeIsRefused(testCase: MacrosCase) {
        let fixture = Fixture()
        #expect(!isValidRemoteControlMacrosUpdate(database: fixture.database,
                                                  new: modified(fixture.database.macros,
                                                                testCase.edit)))
    }

    @Test(arguments: [
        MacrosCase("Renamed") { $0.macros[0].name = "Outro" },
        MacrosCase("Names swapped") {
            $0.macros[0].name = "Loop"
            $0.macros[1].name = "Intro"
        },
        MacrosCase("New macro") { $0.macros.append(macro("My macro")) },
        MacrosCase("Macro deleted") { $0.macros.removeFirst() },
        MacrosCase("Macros reordered") { $0.macros.reverse() },
        MacrosCase("Repeat count at the limits") { $0.macros[0].repeatCount = 1_000_000 },
        MacrosCase("Zoom at the lower limit") { $0.macros[0].actions[1].zoomX = 0.5 },
        MacrosCase("Delay at the limits") { $0.macros[0].actions[1].delay = 60 },
        MacrosCase("Actions to run at the upper limit") { $0.macros[0].actions[1].ifRunCount = 10 },
        MacrosCase("Kept unknown scene and delay out of range") { $0.macros[0].actions[0].function = .delay },
        MacrosCase("Unknown scene enabled kept while another is added") {
            $0.macros[0].actions[0].sceneIds.insert(sceneId)
        },
        MacrosCase("Scene") { $0.macros[0].actions[1].sceneId = sceneId },
        MacrosCase("No scene") { $0.macros[0].actions[0].sceneId = nil },
        MacrosCase("Auto scene switcher") { $0.macros[0].actions[1].autoSceneSwitcherId = switcherId },
        MacrosCase("Gimbal preset") { $0.macros[0].actions[1].gimbalPresetId = presetId },
        MacrosCase("DJI device") { $0.macros[0].actions[1].djiDevices = [djiDeviceId] },
        MacrosCase("Filters") { $0.macros[0].actions[1].filters = [.movie, .poll] },
        MacrosCase("Itself") { $0.macros[0].actions[1].macroId = $0.macros[0].id },
        MacrosCase("New macro run by another") {
            let new = macro("New")
            $0.macros.append(new)
            $0.macros[0].actions[1].macroId = new.id
        },
        MacrosCase("Negative minimum amount") { $0.macros[0].actions[1].eventMinimumAmount = -1 },
        MacrosCase("Action moved") { $0.macros[0].actions.reverse() },
    ])
    func validChangeIsAccepted(testCase: MacrosCase) {
        let fixture = Fixture()
        #expect(isValidRemoteControlMacrosUpdate(database: fixture.database,
                                                 new: modified(fixture.database.macros,
                                                               testCase.edit)))
    }

    @Test
    func existingMacrosAndActionsAreUpdatedInPlace() {
        let fixture = Fixture()
        let intro = fixture.database.macros.macros[0]
        let delay = intro.actions[1]
        let new = modified(fixture.database.macros) {
            $0.macros[0].name = "Outro"
            $0.macros[0].repeatMode = .forever
            $0.macros[0].runAtAppStart = true
            $0.macros[0].actions[1].delay = 10
            $0.macros[0].actions.append(action(.snapshot))
            $0.macros.reverse()
        }
        updateMacros(fixture.database.macros, new)
        #expect(fixture.database.macros.macros[1] === intro)
        #expect(intro.actions[1] === delay)
        #expect(encoded(fixture.database.macros.macros) == encoded(new))
    }

    @Test
    func everyActionFieldIsUpdated() {
        let action = SettingsMacrosAction()
        let new = SettingsMacrosAction()
        new.id = action.id
        new.function = .waitForEvent
        new.sceneId = UUID()
        new.sceneIds = [UUID()]
        new.autoSceneSwitcherId = UUID()
        new.zoomX = 2
        new.gimbalPresetId = UUID()
        new.chatMessage = "Hi"
        new.notificationMessage = "Hello"
        new.soundId = UUID()
        new.delay = 7
        new.macroId = UUID()
        new.djiDevices = [UUID()]
        new.filters = [.movie]
        new.record = false
        new.mute = false
        new.torch = false
        new.reaction = .poop
        new.ifValue = "{city}"
        new.ifComparison = .contains
        new.ifOtherValue = "Stockholm"
        new.ifRunCount = 3
        new.event = .kickRaid
        new.eventMinimumAmount = 5
        new.eventText = "Reward"
        new.eventSceneId = UUID()
        updateMacroAction(action, new)
        #expect(encoded(action) == encoded(new))
    }

    struct OrderCase: CustomTestStringConvertible {
        let testDescription: String
        let ids: @Sendable ([UUID]) -> [UUID]

        init(_ description: String, ids: @escaping @Sendable ([UUID]) -> [UUID]) {
            testDescription = description
            self.ids = ids
        }
    }

    @Test(arguments: [
        OrderCase("Same order") { $0 },
        OrderCase("Reversed") { $0.reversed() },
    ])
    func orderIsAccepted(testCase: OrderCase) {
        let macros = Fixture().database.macros.macros
        #expect(isValidRemoteControlMacrosOrder(macros: macros, ids: testCase.ids(macros.map(\.id))))
    }

    @Test(arguments: [
        OrderCase("Macro left out") { [$0[0]] },
        OrderCase("Unknown macro") { $0 + [UUID()] },
        OrderCase("Unknown macro instead of another") { [$0[0], UUID()] },
        OrderCase("Same macro twice") { [$0[0], $0[0]] },
        OrderCase("No macros") { _ in [] },
    ])
    func orderIsRefused(testCase: OrderCase) {
        let macros = Fixture().database.macros.macros
        #expect(!isValidRemoteControlMacrosOrder(macros: macros, ids: testCase.ids(macros.map(\.id))))
    }
}
