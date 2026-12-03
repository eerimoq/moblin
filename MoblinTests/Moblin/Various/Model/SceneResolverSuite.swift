import Foundation
@testable import Moblin
import Testing

private func makeWidget(_ name: String, enabled: Bool = true) -> SettingsWidget {
    let widget = SettingsWidget(name: name)
    widget.enabled = enabled
    return widget
}

private func makeSceneWidget(_ name: String, scene: SettingsScene, enabled: Bool = true) -> SettingsWidget {
    let widget = makeWidget(name, enabled: enabled)
    widget.type = .scene
    widget.scene.sceneId = scene.id
    return widget
}

private func makeScene(_ name: String, _ widgets: [SettingsWidget]) -> SettingsScene {
    let scene = SettingsScene(name: name)
    scene.widgets = widgets.map { SettingsSceneWidget(widgetId: $0.id) }
    return scene
}

struct SceneResolverSuite {
    @Test
    func nestedScene() {
        let text = makeWidget("Text")
        let image = makeWidget("Image")
        let nested = makeScene("Nested", [image])
        let sceneWidget = makeSceneWidget("Scene", scene: nested)
        let main = makeScene("Main", [text, sceneWidget])
        let resolver = SceneResolver(scenes: [main, nested], widgets: [text, image, sceneWidget])
        let resolved = resolver.resolve(main)
        #expect(resolved.widgets.map(\.widget.name) == ["Text", "Scene", "Image"])
        #expect(resolved.widgets.map(\.scene.name) == ["Main", "Main", "Nested"])
    }

    @Test
    func disabledSceneWidget() {
        let image = makeWidget("Image")
        let nested = makeScene("Nested", [image])
        let sceneWidget = makeSceneWidget("Scene", scene: nested, enabled: false)
        let main = makeScene("Main", [sceneWidget])
        let resolver = SceneResolver(scenes: [main, nested], widgets: [image, sceneWidget])
        #expect(resolver.resolve(main).widgets.map(\.widget.name) == ["Scene"])
        #expect(resolver.resolve(main).drawnWidgets().isEmpty)
        let resolved = resolver.resolve(main, includeDisabledSceneWidgets: true)
        #expect(resolved.widgets.map(\.widget.name) == ["Scene", "Image"])
        #expect(resolved.widgets.map(\.enabled) == [false, false])
        #expect(resolved.drawnWidgets().isEmpty)
    }

    @Test
    func disabledNestedSceneWidgetDisablesItsContent() {
        let image = makeWidget("Image")
        let innerScene = makeScene("Inner", [image])
        let innerWidget = makeSceneWidget("Inner scene", scene: innerScene, enabled: false)
        let outerScene = makeScene("Outer", [innerWidget])
        let outerWidget = makeSceneWidget("Outer scene", scene: outerScene)
        let main = makeScene("Main", [outerWidget])
        let resolver = SceneResolver(scenes: [main, outerScene, innerScene],
                                     widgets: [image, innerWidget, outerWidget])
        let resolved = resolver.resolve(main, includeDisabledSceneWidgets: true)
        #expect(resolved.widgets.map(\.widget.name) == ["Outer scene", "Inner scene", "Image"])
        #expect(resolved.widgets.map(\.enabled) == [true, false, false])
        #expect(resolved.drawnWidgets().map(\.widget.name) == ["Outer scene"])
    }

    @Test
    func duplicatedWidgetIsDrawnOnce() {
        let text = makeWidget("Text")
        let nested = makeScene("Nested", [text])
        let sceneWidget = makeSceneWidget("Scene", scene: nested)
        let main = makeScene("Main", [text, sceneWidget])
        let resolver = SceneResolver(scenes: [main, nested], widgets: [text, sceneWidget])
        let resolved = resolver.resolve(main)
        #expect(resolved.widgets.map(\.front) == [false, true, true])
        #expect(resolved.widgets.filter(\.front).map(\.scene.name) == ["Main", "Nested"])
    }

    @Test
    func cyclicScenes() {
        let first = makeScene("First", [])
        let second = makeScene("Second", [])
        let firstWidget = makeSceneWidget("First", scene: first)
        let secondWidget = makeSceneWidget("Second", scene: second)
        first.widgets = [SettingsSceneWidget(widgetId: secondWidget.id)]
        second.widgets = [SettingsSceneWidget(widgetId: firstWidget.id)]
        let resolver = SceneResolver(scenes: [first, second], widgets: [firstWidget, secondWidget])
        #expect(resolver.resolve(first).widgets.map(\.widget.name) == ["Second", "First"])
    }

    @Test
    func remoteWidget() {
        let text = makeWidget("Text")
        let remoteImage = makeWidget("Remote image")
        let remoteScene = makeScene("Remote", [remoteImage])
        let remoteWidget = makeSceneWidget("Remote scene", scene: remoteScene)
        let main = makeScene("Main", [text])
        let resolver = SceneResolver(scenes: [main, remoteScene],
                                     widgets: [text, remoteImage, remoteWidget],
                                     remoteWidgetId: remoteWidget.id)
        #expect(resolver.resolve(main).widgets.map(\.widget.name) == ["Text"])
        let resolved = resolver.resolve(main, includeRemote: true)
        #expect(resolved.widgets.map(\.widget.name) == ["Text", "Remote scene", "Remote image"])
        #expect(resolved.widgets.map(\.remote) == [false, true, true])
        #expect(resolved.localDrawnWidgets().map(\.widget.name) == ["Text"])
    }

    @Test
    func addableWidgets() {
        let text = makeWidget("Text")
        let image = makeWidget("Image")
        let nested = makeScene("Nested", [image])
        let sceneWidget = makeSceneWidget("Scene", scene: nested)
        let main = makeScene("Main", [text, sceneWidget])
        let other = makeScene("Other", [])
        let resolver = SceneResolver(scenes: [main, nested, other], widgets: [text, image, sceneWidget])
        #expect(resolver.addableWidgets(scene: main).map(\.name) == ["Image"])
        #expect(resolver.addableWidgets(scene: nested).map(\.name) == ["Text"])
        #expect(resolver.addableWidgets(scene: other).map(\.name) == ["Text", "Image", "Scene"])
    }

    struct PriorityCase: CustomTestStringConvertible {
        let testDescription: String
        let scenes: [(String, [String])]
        let frontWidgets: [String]

        init(_ description: String, _ scenes: [(String, [String])], _ frontWidgets: [String]) {
            testDescription = description
            self.scenes = scenes
            self.frontWidgets = frontWidgets
        }
    }

    private struct PriorityFixture {
        let resolver: SceneResolver
        let scenes: [SettingsScene]
        let main: SettingsScene

        init(_ sceneNames: [(String, [String])]) {
            let scenes = sceneNames.map { SettingsScene(name: $0.0) }
            var widgets: [String: SettingsWidget] = [:]
            func widget(_ name: String) -> SettingsWidget {
                if let widget = widgets[name] {
                    return widget
                }
                let widget: SettingsWidget = if let scene = scenes
                    .first(where: { name == "Show \($0.name)" })
                {
                    makeSceneWidget(name, scene: scene)
                } else if let scene = scenes.first(where: { name == "Hide \($0.name)" }) {
                    makeSceneWidget(name, scene: scene, enabled: false)
                } else {
                    makeWidget(name)
                }
                widgets[name] = widget
                return widget
            }
            for (scene, (_, names)) in zip(scenes, sceneNames) {
                scene.widgets = names.map { SettingsSceneWidget(widgetId: widget($0).id) }
            }
            resolver = SceneResolver(scenes: scenes, widgets: Array(widgets.values))
            self.scenes = scenes
            main = scenes[0]
        }
    }

    @Test(arguments: [
        PriorityCase("widget behind scene widget",
                     [("Main", ["Text", "Show Nested"]), ("Nested", ["Text"])],
                     ["Show Nested in Main", "Text in Nested"]),
        PriorityCase("widget in front of scene widget",
                     [("Main", ["Show Nested", "Text"]), ("Nested", ["Text"])],
                     ["Show Nested in Main", "Text in Main"]),
        PriorityCase("deeper nested scene behind",
                     [("Main", ["Show First", "Show Second"]),
                      ("First", ["Show Inner"]),
                      ("Inner", ["Text"]),
                      ("Second", ["Text"])],
                     ["Show First in Main", "Show Inner in First", "Show Second in Main", "Text in Second"]),
        PriorityCase("deeper nested scene in front",
                     [("Main", ["Show Second", "Show First"]),
                      ("First", ["Show Inner"]),
                      ("Inner", ["Text"]),
                      ("Second", ["Text"])],
                     ["Show Second in Main", "Show First in Main", "Show Inner in First", "Text in Inner"]),
        PriorityCase("disabled copy in front of enabled copy",
                     [("Main", ["Show First", "Hide Second"]), ("First", ["Text"]), ("Second", ["Text"])],
                     ["Show First in Main", "Text in First", "Hide Second in Main, disabled"]),
        PriorityCase("scene shown in front and nested behind",
                     [("Main", ["Show First", "Show Second"]),
                      ("First", ["Show Second", "Text"]),
                      ("Second", ["Text"])],
                     ["Show First in Main", "Show Second in Main", "Text in Second"]),
        PriorityCase("scene shown behind and nested in front",
                     [("Main", ["Show Second", "Show First"]),
                      ("First", ["Show Second", "Text"]),
                      ("Second", ["Text"])],
                     ["Show First in Main", "Show Second in First", "Text in First"]),
        PriorityCase("only disabled copies",
                     [("Main", ["Hide First", "Hide Second"]), ("First", ["Text"]), ("Second", ["Text"])],
                     [
                         "Hide First in Main, disabled",
                         "Hide Second in Main, disabled",
                         "Text in Second, disabled",
                     ]),
        PriorityCase("scene shown by enabled and then disabled scene widget",
                     [("Main", ["Show Nested", "Hide Nested"]), ("Nested", ["Text"])],
                     ["Show Nested in Main", "Text in Nested", "Hide Nested in Main, disabled"]),
        PriorityCase("scene shown by disabled and then enabled scene widget",
                     [("Main", ["Hide Nested", "Show Nested"]), ("Nested", ["Text"])],
                     ["Hide Nested in Main, disabled", "Show Nested in Main", "Text in Nested"]),
    ])
    func frontWidgetPriority(_ testCase: PriorityCase) {
        let fixture = PriorityFixture(testCase.scenes)
        #expect(fixture.resolver.resolve(fixture.main, includeDisabledSceneWidgets: true).widgets
            .filter(\.front).map {
                "\($0.widget.name) in \($0.scene.name)\($0.enabled ? "" : ", disabled")"
            } == testCase.frontWidgets)
    }

    struct UniqueCase: CustomTestStringConvertible {
        let testDescription: String
        let scenes: [(String, [String])]
        let widgets: [String]

        init(_ description: String, _ scenes: [(String, [String])], _ widgets: [String]) {
            testDescription = description
            self.scenes = scenes
            self.widgets = widgets
        }
    }

    @Test(arguments: [
        UniqueCase("copies in main and nested scene",
                   [("Main", ["Text", "Show Nested"]), ("Nested", ["Text"])],
                   ["Text in Main, hidden", "Show Nested in Main", "Text in Nested"]),
        UniqueCase("scene shown by disabled and enabled scene widget",
                   [("Main", ["Hide Nested", "Show Nested"]), ("Nested", ["Text"])],
                   ["Hide Nested in Main, disabled", "Show Nested in Main", "Text in Nested"]),
        UniqueCase("hidden copy in scene shown by disabled and enabled scene widget",
                   [("Main", ["Hide Nested", "Show Nested", "Text"]), ("Nested", ["Text"])],
                   [
                       "Hide Nested in Main, disabled",
                       "Show Nested in Main",
                       "Text in Nested, hidden",
                       "Text in Main",
                   ]),
    ])
    func uniqueSceneWidgets(_ testCase: UniqueCase) {
        let fixture = PriorityFixture(testCase.scenes)
        #expect(fixture.resolver.resolve(fixture.main, includeDisabledSceneWidgets: true).uniqueSceneWidgets()
            .map {
                "\($0.widget.name) in \($0.scene.name)\($0.enabled ? "" : ", disabled")\($0.front ? "" : ", hidden")"
            } == testCase.widgets)
    }

    struct ParentCase: CustomTestStringConvertible {
        let testDescription: String
        let scenes: [(String, [String])]
        let widgets: [String]

        init(_ description: String, _ scenes: [(String, [String])], _ widgets: [String]) {
            testDescription = description
            self.scenes = scenes
            self.widgets = widgets
        }
    }

    @Test(arguments: [
        ParentCase("scene shown in front and nested behind",
                   [("Main", ["Show First", "Show Second"]),
                    ("First", ["Show Second", "Text"]),
                    ("Second", ["Text"])],
                   [
                       "Show First in Main",
                       "Show Second in First under Show First in Main",
                       "Text in First under Show First in Main",
                       "Show Second in Main",
                       "Text in Second under Show Second in Main",
                   ]),
        ParentCase("scene shown behind and nested in front",
                   [("Main", ["Show Second", "Show First"]),
                    ("First", ["Show Second", "Text"]),
                    ("Second", ["Text"])],
                   [
                       "Show Second in Main",
                       "Show First in Main",
                       "Show Second in First under Show First in Main",
                       "Text in Second under Show Second in First",
                       "Text in First under Show First in Main",
                   ]),
    ])
    func parentSceneWidgets(_ testCase: ParentCase) {
        let fixture = PriorityFixture(testCase.scenes)
        let resolved = fixture.resolver.resolve(fixture.main)
        #expect(resolved.widgets.map { widget in
            let parent = resolved.widgets.first { $0.sceneWidget === widget.parentSceneWidget }
            return "\(widget.widget.name) in \(widget.scene.name)"
                + (parent.map { " under \($0.widget.name) in \($0.scene.name)" } ?? "")
        } == testCase.widgets)
    }

    struct ShowsSceneCase: CustomTestStringConvertible {
        let testDescription: String
        let scenes: [(String, [String])]
        let shownScenes: [String]

        init(_ description: String, _ scenes: [(String, [String])], _ shownScenes: [String]) {
            testDescription = description
            self.scenes = scenes
            self.shownScenes = shownScenes
        }
    }

    @Test(arguments: [
        ShowsSceneCase("no scene widgets",
                       [("Main", ["Text"]), ("Other", ["Text"])],
                       []),
        ShowsSceneCase("nested scene",
                       [("Main", ["Show Nested"]), ("Nested", []), ("Other", [])],
                       ["Nested"]),
        ShowsSceneCase("deeper nested scene",
                       [("Main", ["Show Nested"]), ("Nested", ["Show Inner"]), ("Inner", [])],
                       ["Nested", "Inner"]),
        ShowsSceneCase("scene in disabled scene widget",
                       [("Main", ["Hide Nested"]), ("Nested", ["Show Inner"]), ("Inner", [])],
                       []),
    ])
    func showsScene(_ testCase: ShowsSceneCase) {
        let fixture = PriorityFixture(testCase.scenes)
        let resolved = fixture.resolver.resolve(fixture.main)
        #expect(fixture.scenes.filter { resolved.showsScene($0) }.map(\.name) == testCase.shownScenes)
    }

    @Test
    func sceneWidgetShowingSceneIsNotAddable() {
        let text = makeWidget("Text")
        let scene = makeScene("Scene", [])
        let sceneWidget = makeSceneWidget("Scene widget", scene: scene)
        let resolver = SceneResolver(scenes: [scene], widgets: [text, sceneWidget])
        #expect(resolver.addableWidgets(scene: scene).map(\.name) == ["Text"])
    }

    @Test
    func addableWidgetsWithOldDuplicates() {
        let text = makeWidget("Text")
        let image = makeWidget("Image")
        let main = makeScene("Main", [text, text])
        let resolver = SceneResolver(scenes: [main], widgets: [text, image])
        #expect(resolver.addableWidgets(scene: main).map(\.name) == ["Image"])
    }

    @Test
    func sceneWidgetWithoutScene() {
        let sceneWidget = makeWidget("Scene")
        sceneWidget.type = .scene
        let main = makeScene("Main", [sceneWidget])
        let resolver = SceneResolver(scenes: [main], widgets: [sceneWidget])
        let resolved = resolver.resolve(main)
        #expect(resolved.widgets.map(\.widget.name) == ["Scene"])
    }
}
