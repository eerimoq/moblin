import Foundation
@testable import Moblin
import Testing

private let widgetId = "3F2B8C1E-5A4D-4E7F-9B6A-1C2D3E4F5A6B"
private let one = "8D1F6A2C-3B4E-4C5D-8E9F-0A1B2C3D4E5F"
private let two = "C7E5A3B1-9D8F-4B6A-A2C4-E6F8091B3D5A"

private func json(_ text: String) -> RemoteControlJsonValue {
    try! JSONDecoder().decode(RemoteControlJsonValue.self, from: Data(text.utf8))
}

private func encoded(_ value: some Encodable) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try! String(bytes: encoder.encode(value), encoding: .utf8)!
}

struct RemoteControlPatchSuite {
    struct MergeCase: CustomTestStringConvertible {
        let testDescription: String
        let value: String
        let patch: String
        let merged: String

        init(_ description: String, _ value: String, _ patch: String, _ merged: String) {
            testDescription = description
            self.value = value
            self.patch = patch
            self.merged = merged
        }
    }

    struct RejectedMergeCase: CustomTestStringConvertible {
        let testDescription: String
        let value: String
        let patch: String

        init(_ description: String, _ value: String, _ patch: String) {
            testDescription = description
            self.value = value
            self.patch = patch
        }
    }

    struct WidgetCase: CustomTestStringConvertible {
        let testDescription: String
        let patch: String

        init(_ description: String, _ patch: String) {
            testDescription = description
            self.patch = patch
        }
    }

    @Test(arguments: [
        MergeCase("empty patch", #"{"a":1,"b":"x"}"#, "{}", #"{"a":1,"b":"x"}"#),
        MergeCase("top level member", #"{"a":1,"b":"x"}"#, #"{"b":"y"}"#, #"{"a":1,"b":"y"}"#),
        MergeCase(
            "enum case",
            #"{"a":{"best":{}},"b":1}"#,
            #"{"a":{"hundredMeters":{}}}"#,
            #"{"a":{"hundredMeters":{}},"b":1}"#
        ),
        MergeCase("same enum case", #"{"a":{"best":{}}}"#, #"{"a":{"best":{}}}"#, #"{"a":{"best":{}}}"#),
        MergeCase(
            "nested member",
            #"{"text":{"fontSize":30,"width":300},"enabled":true}"#,
            #"{"text":{"fontSize":40}}"#,
            #"{"text":{"fontSize":40,"width":300},"enabled":true}"#
        ),
        MergeCase("member the value does not have", #"{"a":1}"#, #"{"b":{"c":2}}"#, #"{"a":1,"b":{"c":2}}"#),
        MergeCase("null member gets a value", #"{"a":null}"#, #"{"a":{"b":1}}"#, #"{"a":{"b":1}}"#),
        MergeCase("null member stays null", #"{"a":null}"#, #"{"a":null}"#, #"{"a":null}"#),
        MergeCase("number is cleared", #"{"a":1,"b":2}"#, #"{"a":null}"#, #"{"a":null,"b":2}"#),
        MergeCase("object is cleared", #"{"a":{"b":1}}"#, #"{"a":null}"#, #"{"a":null}"#),
        MergeCase(
            "array element member is cleared",
            #"{"a":[{"id":"\#(one)","b":1,"c":2}]}"#,
            #"{"a":[{"id":"\#(one)","b":null}]}"#,
            #"{"a":[{"id":"\#(one)","b":null,"c":2}]}"#
        ),
        MergeCase("array of numbers is replaced", #"{"a":[1,2,3]}"#, #"{"a":[4]}"#, #"{"a":[4]}"#),
        MergeCase(
            "array of objects without id is replaced",
            #"{"a":[{"b":1,"c":2}]}"#,
            #"{"a":[{"b":3}]}"#,
            #"{"a":[{"b":3}]}"#
        ),
        MergeCase(
            "array element is merged by id",
            #"{"a":[{"id":"\#(one)","b":1,"c":2},{"id":"\#(two)","b":3,"c":4}]}"#,
            #"{"a":[{"id":"\#(one)"},{"id":"\#(two)","c":5}]}"#,
            #"{"a":[{"id":"\#(one)","b":1,"c":2},{"id":"\#(two)","b":3,"c":5}]}"#
        ),
        MergeCase(
            "array element without id is merged by type",
            #"{"a":[{"type":"x","b":1,"c":2},{"type":"y","b":3,"c":4}]}"#,
            #"{"a":[{"type":"y","c":5},{"type":"x"}]}"#,
            #"{"a":[{"type":"y","b":3,"c":5},{"type":"x","b":1,"c":2}]}"#
        ),
        MergeCase(
            "array elements are reordered",
            #"{"a":[{"id":"\#(one)","b":1},{"id":"\#(two)","b":3}]}"#,
            #"{"a":[{"id":"\#(two)"},{"id":"\#(one)"}]}"#,
            #"{"a":[{"id":"\#(two)","b":3},{"id":"\#(one)","b":1}]}"#
        ),
        MergeCase(
            "array element is merged by lower case id",
            #"{"a":[{"id":"\#(one)","b":1,"c":2}]}"#,
            #"{"a":[{"id":"\#(one.lowercased())","c":5}]}"#,
            #"{"a":[{"id":"\#(one.lowercased())","b":1,"c":5}]}"#
        ),
        MergeCase(
            "array element with unknown id is created",
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[{"id":"\#(one)"},{"id":"\#(two)","b":3}]}"#,
            #"{"a":[{"id":"\#(one)","b":1},{"id":"\#(two)","b":3}]}"#
        ),
        MergeCase(
            "array element left out is deleted",
            #"{"a":[{"id":"\#(one)","b":1},{"id":"\#(two)","b":3}]}"#,
            #"{"a":[{"id":"\#(two)"}]}"#,
            #"{"a":[{"id":"\#(two)","b":3}]}"#
        ),
        MergeCase(
            "all array elements are deleted",
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[]}"#,
            #"{"a":[]}"#
        ),
        MergeCase(
            "empty array gets elements",
            #"{"a":[]}"#,
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[{"id":"\#(one)","b":1}]}"#
        ),
        MergeCase(
            "nested array element is merged by id",
            #"{"a":[{"id":"\#(one)","b":[{"id":"\#(two)","c":1,"d":2}]}]}"#,
            #"{"a":[{"id":"\#(one)","b":[{"id":"\#(two)","d":3}]}]}"#,
            #"{"a":[{"id":"\#(one)","b":[{"id":"\#(two)","c":1,"d":3}]}]}"#
        ),
    ])
    func patchIsMerged(mergeCase: MergeCase) {
        #expect(remoteControlMergePatch(json(mergeCase.value), json(mergeCase.patch)) ==
            json(mergeCase.merged))
    }

    @Test(arguments: [
        RejectedMergeCase("string for a number", #"{"a":1}"#, #"{"a":"big"}"#),
        RejectedMergeCase("number for a bool", #"{"a":true}"#, #"{"a":1}"#),
        RejectedMergeCase("number for an object", #"{"a":{"b":1}}"#, #"{"a":1}"#),
        RejectedMergeCase("object for an array", #"{"a":[1]}"#, #"{"a":{"b":1}}"#),
        RejectedMergeCase("nested string for a number", #"{"a":{"b":1}}"#, #"{"a":{"b":"big"}}"#),
        RejectedMergeCase("array instead of an object", #"{"a":1}"#, "[1]"),
        RejectedMergeCase(
            "array element without id",
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[{"b":2}]}"#
        ),
        RejectedMergeCase(
            "array element with type but without id",
            #"{"a":[{"id":"\#(one)","type":"x"}]}"#,
            #"{"a":[{"id":"\#(one)"},{"type":"y"}]}"#
        ),
        RejectedMergeCase(
            "array element with id that is not a UUID",
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[{"id":"1","b":2}]}"#
        ),
        RejectedMergeCase(
            "same array element twice in different case",
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[{"id":"\#(one)"},{"id":"\#(one.lowercased())"}]}"#
        ),
        RejectedMergeCase(
            "array element without type",
            #"{"a":[{"type":"x","b":1}]}"#,
            #"{"a":[{"b":2}]}"#
        ),
        RejectedMergeCase(
            "array element that is not an object",
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[1]}"#
        ),
        RejectedMergeCase(
            "same array element twice",
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[{"id":"\#(one)"},{"id":"\#(one)"}]}"#
        ),
        RejectedMergeCase(
            "string for a number in an array element",
            #"{"a":[{"id":"\#(one)","b":1}]}"#,
            #"{"a":[{"id":"\#(one)","b":"big"}]}"#
        ),
    ])
    func patchIsRejected(mergeCase: RejectedMergeCase) {
        #expect(remoteControlMergePatch(json(mergeCase.value), json(mergeCase.patch)) == nil)
    }

    @Test(arguments: SettingsWidgetType.allCases)
    func emptyPatchKeepsWidget(type: SettingsWidgetType) throws {
        let widget = SettingsWidget(name: "Widget")
        widget.type = type
        let patched = try #require(try remoteControlPatched(widget, json("{}")))
        #expect(encoded(patched) == encoded(widget))
    }

    @Test
    func nestedWidgetMemberIsPatched() throws {
        let widget = SettingsWidget(name: "Widget")
        widget.text.formatString = "Hello"
        let patched = try #require(try remoteControlPatched(widget, json(#"{"text":{"fontSize":40}}"#)))
        #expect(patched.text.fontSize == 40)
        #expect(patched.text.formatString == "Hello")
        #expect(patched.id == widget.id)
    }

    @Test
    func widgetSecretIsKept() throws {
        let widget = SettingsWidget(name: "Widget")
        widget.type = .alerts
        widget.alerts.ai.apiKey = "secret"
        let patched = try #require(try remoteControlPatched(widget, json(#"{"name":"Other"}"#)))
        #expect(patched.name == "Other")
        #expect(patched.alerts.ai.apiKey == "secret")
    }

    @Test
    func widgetEffectIsPatchedById() throws {
        let widget = SettingsWidget(name: "Widget")
        let first = SettingsVideoEffect()
        let second = SettingsVideoEffect()
        second.enabled = true
        widget.effects = [first, second]
        let patch = #"{"effects":[{"id":"\#(second.id)","enabled":false},{"id":"\#(first.id)"}]}"#
        let patched = try #require(try remoteControlPatched(widget, json(patch)))
        #expect(patched.effects.map(\.id) == [second.id, first.id])
        #expect(!patched.effects[0].enabled)
    }

    @Test(arguments: [
        WidgetCase("unknown member", #"{"title":"Other"}"#),
        WidgetCase("unknown nested member", #"{"text":{"size":40}}"#),
        WidgetCase("member of another widget type", #"{"browser":{"url":"https://example.com"}}"#),
        WidgetCase("string for a number", #"{"text":{"fontSize":"big"}}"#),
        WidgetCase("fraction for an integer", #"{"text":{"fontSize":40.5}}"#),
        WidgetCase("unknown type", #"{"type":"Hologram"}"#),
        WidgetCase("null for a string", #"{"name":null}"#),
        WidgetCase("null for a number", #"{"text":{"fontSize":null}}"#),
        WidgetCase("null for an object", #"{"text":null}"#),
        WidgetCase("null for an array", #"{"effects":null}"#),
        WidgetCase("not an object", #""Other""#),
        WidgetCase("member of neither the old nor the new type", #"{"type":"Browser","map":{}}"#),
    ])
    func widgetPatchIsRejected(widgetCase: WidgetCase) {
        #expect((try? remoteControlPatched(SettingsWidget(name: "Widget"), json(widgetCase.patch))) == nil)
    }

    @Test(arguments: [
        WidgetCase("title", #"{"title":"Other"}"#),
        WidgetCase("browser.name", #"{"type":"Browser","browser":{"name":"Flags"}}"#),
        WidgetCase("browser", #"{"browser":{"url":"https://example.com"}}"#),
        WidgetCase("text.fontSize", #"{"text":{"fontSize":"big"}}"#),
        WidgetCase("effects.0.kind", #"{"effects":[{"kind":"Shape"}]}"#),
    ])
    func refusedFieldsAreNamed(widgetCase: WidgetCase) {
        #expect(throws: "Unknown field or invalid value: \(widgetCase.testDescription).") {
            try remoteControlDecoded(SettingsWidget.self, json(widgetCase.patch))
        }
    }

    @Test
    func refusedFieldsOfAPatchAreNamed() {
        #expect(throws: "Unknown field or invalid value: text.size.") {
            try remoteControlPatched(SettingsWidget(name: "Widget"), json(#"{"text":{"size":40}}"#))
        }
    }

    @Test(arguments: [
        WidgetCase("unknown member", #"{"title":"Other"}"#),
        WidgetCase("unknown nested member", #"{"text":{"size":40}}"#),
        WidgetCase("member of another widget type", #"{"browser":{"url":"https://example.com"}}"#),
        WidgetCase("unknown member in a list", #"{"effects":[{"kind":"Shape"}]}"#),
        WidgetCase("member of another effect type", #"{"effects":[{"type":"sepia","shape":{}}]}"#),
        WidgetCase("null for an unknown member", #"{"title":null}"#),
        WidgetCase("string for a number", #"{"text":{"fontSize":"big"}}"#),
        WidgetCase("fraction for an integer", #"{"text":{"fontSize":40.5}}"#),
        WidgetCase("unknown type", #"{"type":"Hologram"}"#),
        WidgetCase("null for a string", #"{"name":null}"#),
        WidgetCase("not an object", #""Other""#),
    ])
    func widgetIsNotDecoded(widgetCase: WidgetCase) {
        #expect((try? remoteControlDecoded(SettingsWidget.self, json(widgetCase.patch))) == nil)
    }

    @Test
    func widgetWithoutEveryMemberIsDecoded() throws {
        let widget = try #require(try remoteControlDecoded(SettingsWidget.self, json(#"{"name":"Other"}"#)))
        #expect(widget.name == "Other")
        #expect(widget.type == .text)
    }

    @Test
    func widgetMemberOfOldTypeIsDropped() throws {
        let widget = SettingsWidget(name: "Widget")
        let patch = #"{"type":"Browser","browser":{"url":"https://example.com"}}"#
        let patched = try #require(try remoteControlPatched(widget, json(patch)))
        #expect(patched.type == .browser)
        #expect(patched.browser.url == "https://example.com")
    }

    @Test
    func patchWidgetRequestDecodes() throws {
        let request = try JSONDecoder().decode(
            RemoteControlRequest.self,
            from: Data(
                #"{"patchWidget":{"id":"\#(widgetId)","patch":{"text":{"fontSize":40}},"secrets":false}}"#
                    .utf8
            )
        )
        guard case let .patchWidget(id: id, patch: patch, secrets: secrets) = request else {
            Issue.record("Not patchWidget")
            return
        }
        #expect(id.uuidString == widgetId)
        #expect(patch == json(#"{"text":{"fontSize":40}}"#))
        #expect(!secrets)
    }

    @Test
    func emptyPatchKeepsScene() throws {
        let scene = SettingsScene(name: "Scene")
        scene.widgets = [SettingsSceneWidget(widgetId: UUID())]
        let patched = try #require(try remoteControlPatched(scene, json("{}")))
        #expect(encoded(patched) == encoded(scene))
    }

    @Test
    func sceneWidgetIsPatchedById() throws {
        let scene = SettingsScene(name: "Scene")
        let first = SettingsSceneWidget(widgetId: UUID())
        let second = SettingsSceneWidget(widgetId: UUID())
        second.layout.y = 20
        scene.widgets = [first, second]
        let patch = #"{"widgets":[{"id":"\#(first.id)"},{"id":"\#(second.id)","x":10}]}"#
        let patched = try #require(try remoteControlPatched(scene, json(patch)))
        #expect(patched.widgets.map(\.id) == [first.id, second.id])
        #expect(patched.widgets[1].widgetId == second.widgetId)
        #expect(patched.widgets[1].layout.x == 10)
        #expect(patched.widgets[1].layout.y == 20)
    }

    @Test
    func patchSceneRequestDecodes() throws {
        let request = try JSONDecoder().decode(
            RemoteControlRequest.self,
            from: Data(#"{"patchScene":{"id":"\#(widgetId)","patch":{"name":"Other"}}}"#.utf8)
        )
        guard case let .patchScene(id: id, patch: patch) = request else {
            Issue.record("Not patchScene")
            return
        }
        #expect(id.uuidString == widgetId)
        #expect(patch == json(#"{"name":"Other"}"#))
    }

    @Test
    func emptyPatchKeepsStream() throws {
        let stream = SettingsStream(name: "Stream")
        let patched = try #require(try remoteControlPatched(stream, json("{}")))
        #expect(encoded(patched) == encoded(stream))
    }

    @Test
    func nestedStreamMemberIsPatched() throws {
        let stream = SettingsStream(name: "Stream")
        stream.url = "srt://example.com:5000"
        stream.srt.overheadBandwidth = 30
        let patched = try #require(try remoteControlPatched(stream, json(#"{"srt":{"latency":2500}}"#)))
        #expect(patched.srt.latency == 2500)
        #expect(patched.srt.overheadBandwidth == 30)
        #expect(patched.url == "srt://example.com:5000")
    }

    @Test
    func patchStreamRequestDecodes() throws {
        let request = try JSONDecoder().decode(
            RemoteControlRequest.self,
            from: Data(
                #"{"patchStream":{"id":"\#(widgetId)","patch":{"name":"Other"},"secrets":true}}"#.utf8
            )
        )
        guard case let .patchStream(id: id, patch: patch, secrets: secrets) = request else {
            Issue.record("Not patchStream")
            return
        }
        #expect(id.uuidString == widgetId)
        #expect(patch == json(#"{"name":"Other"}"#))
        #expect(secrets)
    }

    @Test
    func emptyPatchKeepsChat() throws {
        let chat = SettingsChat()
        let patched = try #require(try remoteControlPatched(chat, json("{}")))
        #expect(encoded(patched) == encoded(chat))
    }

    @Test
    func chatNicknameIsPatchedById() throws {
        let chat = SettingsChat()
        let nickname = SettingsChatNickname()
        nickname.user = "user"
        nickname.nickname = "Old"
        chat.nicknames.nicknames = [nickname]
        let patch = #"{"fontSize":25.5,"nicknames":{"nicknames":[{"id":"\#(nickname.id)","nickname":"New"}]}}"#
        let patched = try #require(try remoteControlPatched(chat, json(patch)))
        #expect(patched.fontSize == 25.5)
        #expect(patched.nicknames.nicknames.map(\.user) == ["user"])
        #expect(patched.nicknames.nicknames.map(\.nickname) == ["New"])
    }

    @Test
    func patchChatRequestDecodes() throws {
        let request = try JSONDecoder().decode(
            RemoteControlRequest.self,
            from: Data(#"{"patchChat":{"patch":{"name":"Other"},"secrets":false}}"#.utf8)
        )
        guard case let .patchChat(patch: patch, secrets: secrets) = request else {
            Issue.record("Not patchChat")
            return
        }
        #expect(patch == json(#"{"name":"Other"}"#))
        #expect(!secrets)
    }

    @Test
    func emptyPatchKeepsMacro() throws {
        let macro = SettingsMacrosMacro()
        macro.actions = [SettingsMacrosAction()]
        let patched = try #require(try remoteControlPatched(macro, json("{}")))
        #expect(encoded(patched) == encoded(macro))
    }

    @Test
    func macroActionIsPatchedById() throws {
        let macro = SettingsMacrosMacro()
        let first = SettingsMacrosAction()
        first.function = .delay
        let second = SettingsMacrosAction()
        second.function = .ifCondition
        second.ifValue = "Hi"
        macro.actions = [first, second]
        let patch = #"{"actions":[{"id":"\#(first.id)"},{"id":"\#(second.id)","ifRunCount":10}]}"#
        let patched = try #require(try remoteControlPatched(macro, json(patch)))
        #expect(patched.actions.map(\.id) == [first.id, second.id])
        #expect(patched.actions[1].ifRunCount == 10)
        #expect(patched.actions[1].ifValue == "Hi")
    }

    @Test
    func macroWithSeveralScenesIsPatched() throws {
        let macro = SettingsMacrosMacro()
        let action = SettingsMacrosAction()
        action.function = .enableDisableScenes
        action.sceneIds = [UUID(), UUID(), UUID(), UUID(), UUID()]
        macro.actions = [action]
        let patched = try #require(try remoteControlPatched(macro, json(#"{"name":"Other"}"#)))
        #expect(patched.name == "Other")
        #expect(patched.actions[0].sceneIds == action.sceneIds)
    }

    @Test
    func newAlertWithoutEveryMemberKeepsTheOthers() throws {
        let widget = SettingsWidget(name: "Widget")
        widget.type = .alerts
        let first = SettingsWidgetAlertsCheerBitsAlert()
        first.bits = 100
        let second = SettingsWidgetAlertsCheerBitsAlert()
        second.bits = 500
        widget.alerts.twitch.cheerBits = [first, second]
        let patch = """
        {"alerts":{"twitch":{"cheerBits":[{"id":"\(first.id)"},{"id":"\(second.id)"},
        {"id":"\(widgetId)","bits":1000}]}}}
        """
        let patched = try #require(try remoteControlPatched(widget, json(patch)))
        #expect(patched.alerts.twitch.cheerBits.map(\.bits) == [100, 500, 1000])
        #expect(patched.alerts.twitch.cheerBits[2].comparisonOperator == .greaterEqual)
    }

    @Test
    func squareWithoutEveryMemberKeepsTheOthers() throws {
        let widget = SettingsWidget(name: "Widget")
        widget.type = .bingoCard
        let patch = #"{"bingoCard":{"squares":[{"text":"First","checked":true},{"text":"Second"}]}}"#
        let patched = try #require(try remoteControlPatched(widget, json(patch)))
        #expect(patched.bingoCard.squares.map(\.text) == ["First", "Second"])
        #expect(patched.bingoCard.squares.map(\.checked) == [true, false])
    }

    @Test
    func slideWithoutWidgetIsKept() throws {
        let widget = SettingsWidget(name: "Widget")
        widget.type = .slideshow
        widget.slideshow.slides = [SettingsWidgetSlideshowSlide()]
        let patched = try #require(try remoteControlPatched(widget, json(#"{"name":"Other"}"#)))
        #expect(patched.name == "Other")
        #expect(patched.slideshow.slides.map(\.widgetId) == [nil])
    }

    @Test
    func macroActionOptionalMemberIsCleared() throws {
        let macro = SettingsMacrosMacro()
        let action = SettingsMacrosAction()
        action.function = .waitForEvent
        action.eventSceneId = UUID()
        action.eventText = "Hi"
        macro.actions = [action]
        let patch = #"{"actions":[{"id":"\#(action.id)","eventSceneId":null}]}"#
        let patched = try #require(try remoteControlPatched(macro, json(patch)))
        #expect(patched.actions[0].eventSceneId == nil)
        #expect(patched.actions[0].function == .waitForEvent)
        #expect(patched.actions[0].eventText == "Hi")
    }

    @Test
    func macroActionFunctionIsChanged() throws {
        let macro = SettingsMacrosMacro()
        let action = SettingsMacrosAction()
        action.function = .sendChatMessage
        action.chatMessage = "Hi"
        macro.actions = [action]
        let patch = #"{"actions":[{"id":"\#(action.id)","function":"Zoom","zoomX":2}]}"#
        let patched = try #require(try remoteControlPatched(macro, json(patch)))
        #expect(patched.actions[0].function == .zoom)
        #expect(patched.actions[0].zoomX == 2)
        #expect(patched.actions[0].chatMessage == "")
    }

    @Test(arguments: [
        WidgetCase("member of another function", #"{"delay":5}"#),
        WidgetCase("member of the old function", #"{"function":"Zoom","chatMessage":"Hi"}"#),
        WidgetCase("member of neither function", #"{"function":"Zoom","delay":5}"#),
    ])
    func macroActionPatchIsRejected(widgetCase: WidgetCase) {
        let action = SettingsMacrosAction()
        action.function = .sendChatMessage
        #expect((try? remoteControlPatched(action, json(widgetCase.patch))) == nil)
    }

    @Test
    func chatOptionalMemberIsCleared() throws {
        let chat = SettingsChat()
        chat.textToSpeechDefaultLanguage = "en"
        let patch = #"{"textToSpeechDefaultLanguage":null}"#
        let patched = try #require(try remoteControlPatched(chat, json(patch)))
        #expect(patched.textToSpeechDefaultLanguage == nil)
    }

    @Test
    func patchMacroRequestDecodes() throws {
        let request = try JSONDecoder().decode(
            RemoteControlRequest.self,
            from: Data(#"{"patchMacro":{"id":"\#(widgetId)","patch":{"name":"Other"}}}"#.utf8)
        )
        guard case let .patchMacro(id: id, patch: patch) = request else {
            Issue.record("Not patchMacro")
            return
        }
        #expect(id.uuidString == widgetId)
        #expect(patch == json(#"{"name":"Other"}"#))
    }

    @Test
    func textToSpeechVoiceIsSet() throws {
        let patch = json(
            #"{"textToSpeechLanguageVoices":{"sv":{"type":"apple","apple":{"voice":"Alva"}}}}"#
        )
        let chat = try #require(try remoteControlPatched(SettingsChat(), patch))
        #expect(chat.textToSpeechLanguageVoices["sv"]?.apple.voice == "Alva")
        let alert = try #require(try remoteControlPatched(SettingsWidgetAlertsAlert(), patch))
        #expect(alert.textToSpeechLanguageVoices["sv"]?.apple.voice == "Alva")
    }

    @Test
    func textToSpeechVoiceIsRemovedWithNull() throws {
        let patch = json(#"{"textToSpeechLanguageVoices":{"sv":null,"de":null}}"#)
        let chat = SettingsChat()
        chat.textToSpeechLanguageVoices = ["sv": SettingsVoice(), "en": SettingsVoice()]
        let patchedChat = try #require(try remoteControlPatched(chat, patch))
        #expect(Array(patchedChat.textToSpeechLanguageVoices.keys) == ["en"])
        let alert = SettingsWidgetAlertsAlert()
        alert.textToSpeechLanguageVoices = ["sv": SettingsVoice(), "en": SettingsVoice()]
        let patchedAlert = try #require(try remoteControlPatched(alert, patch))
        #expect(Array(patchedAlert.textToSpeechLanguageVoices.keys) == ["en"])
    }

    @Test
    func nullForAllTextToSpeechVoicesIsRefused() {
        let patch = json(#"{"textToSpeechLanguageVoices":null}"#)
        #expect((try? remoteControlPatched(SettingsChat(), patch)) == nil)
    }
}
