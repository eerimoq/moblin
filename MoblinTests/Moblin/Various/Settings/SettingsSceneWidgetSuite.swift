import Foundation
@testable import Moblin
import Testing

struct SettingsSceneWidgetSuite {
    private func decode(_ json: String) throws -> SettingsSceneWidget {
        try JSONDecoder().decode(SettingsSceneWidget.self, from: Data(json.utf8))
    }

    @Test
    func oldCenteredWidgetGetsZeroCenterOffset() throws {
        let sceneWidget = try decode(#"{"x": 10, "y": 20, "alignment": "Center"}"#)
        #expect(sceneWidget.layout.x == 0)
        #expect(sceneWidget.layout.y == 0)
    }

    @Test
    func oldHorizontallyCenteredWidgetKeepsVerticalOffset() throws {
        let sceneWidget = try decode(#"{"x": 10, "y": 20, "alignment": "TopCenter"}"#)
        #expect(sceneWidget.layout.x == 0)
        #expect(sceneWidget.layout.y == 20)
    }

    @Test
    func oldCornerWidgetKeepsOffsets() throws {
        let sceneWidget = try decode(#"{"x": 10, "y": 20, "alignment": "BottomRight"}"#)
        #expect(sceneWidget.layout.x == 10)
        #expect(sceneWidget.layout.y == 20)
    }

    @Test
    func centerOffsetSurvivesRoundTrip() throws {
        let sceneWidget = SettingsSceneWidget(widgetId: .init())
        sceneWidget.layout.x = 10
        sceneWidget.layout.y = 20
        sceneWidget.layout.alignment = .center
        let decoded = try JSONDecoder().decode(SettingsSceneWidget.self,
                                               from: JSONEncoder().encode(sceneWidget))
        #expect(decoded.layout.x == 10)
        #expect(decoded.layout.y == 20)
    }

    @Test
    func oldCenteredReplayGetsZeroCenterOffset() throws {
        let json = #"{"x": 10, "y": 20, "alignment": "Center"}"#
        let replay = try JSONDecoder().decode(SettingsStreamReplay.self, from: Data(json.utf8))
        #expect(replay.layout.x == 0)
        #expect(replay.layout.y == 0)
    }

    @Test
    func oldWidgetIsNotCropped() throws {
        let sceneWidget = try decode(#"{"x": 10, "y": 20, "alignment": "TopLeft"}"#)
        #expect(sceneWidget.layout.crop.isFull())
    }

    @Test
    func cropSurvivesRoundTrip() throws {
        let sceneWidget = SettingsSceneWidget(widgetId: .init())
        sceneWidget.layout.crop = .init(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        let decoded = try JSONDecoder().decode(SettingsSceneWidget.self,
                                               from: JSONEncoder().encode(sceneWidget))
        #expect(decoded.layout.crop == SettingsWidgetLayoutCrop(x: 0.1, y: 0.2, width: 0.3, height: 0.4))
    }

    @Test
    func cloneKeepsCrop() {
        let sceneWidget = SettingsSceneWidget(widgetId: .init())
        sceneWidget.layout.crop = .init(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        #expect(sceneWidget.clone().layout.crop == sceneWidget.layout.crop)
    }

    final class ShapeCropFixture {
        let database = Database()
        let widget = SettingsWidget(name: "Widget")
        let effect = SettingsVideoEffect()
        let firstScene = SettingsScene(name: "First")
        let secondScene = SettingsScene(name: "Second")

        init(type: SettingsWidgetType = .image) {
            widget.type = type
            effect.type = .shape
            effect.shape.cropEnabled = true
            effect.shape.cropX = 0.1
            effect.shape.cropY = 0.2
            effect.shape.cropWidth = 0.3
            effect.shape.cropHeight = 0.4
            widget.effects = [effect]
            firstScene.widgets = [SettingsSceneWidget(widgetId: widget.id)]
            secondScene.widgets = [
                SettingsSceneWidget(widgetId: .init()),
                SettingsSceneWidget(widgetId: widget.id),
            ]
            database.widgets = [widget]
            database.scenes = [firstScene, secondScene]
        }
    }

    @Test
    func shapeEffectCropMigratesToLayoutInEveryScene() {
        let fixture = ShapeCropFixture()
        fixture.database.migrateShapeEffectCropsToLayouts()
        let crop = SettingsWidgetLayoutCrop(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        #expect(fixture.firstScene.widgets[0].layout.crop == crop)
        #expect(fixture.secondScene.widgets[1].layout.crop == crop)
    }

    @Test
    func shapeEffectCropMigrationLeavesOtherWidgetsUncropped() {
        let fixture = ShapeCropFixture()
        fixture.database.migrateShapeEffectCropsToLayouts()
        #expect(fixture.secondScene.widgets[0].layout.crop.isFull())
    }

    @Test
    func shapeEffectCropIsDisabledAfterMigration() {
        let fixture = ShapeCropFixture()
        fixture.database.migrateShapeEffectCropsToLayouts()
        #expect(!fixture.effect.shape.cropEnabled)
    }

    @Test
    func disabledShapeEffectCropIsNotMigrated() {
        let fixture = ShapeCropFixture()
        fixture.effect.enabled = false
        fixture.database.migrateShapeEffectCropsToLayouts()
        #expect(fixture.firstScene.widgets[0].layout.crop.isFull())
    }

    @Test
    func shapeEffectCropOfMirroredVideoSourceIsMirrored() {
        let fixture = ShapeCropFixture(type: .videoSource)
        fixture.widget.videoSource.mirror = true
        fixture.database.migrateShapeEffectCropsToLayouts()
        let crop = fixture.firstScene.widgets[0].layout.crop
        #expect(areEqual([crop.x, crop.y, crop.width, crop.height], [0.6, 0.2, 0.3, 0.4], epsilon: 0.001))
    }

    struct ChatWidthCase: CustomTestStringConvertible {
        let resolution: SettingsStreamResolution
        let portrait: Bool
        let expected: Double

        var testDescription: String {
            "\(resolution.rawValue)\(portrait ? " portrait" : "")"
        }
    }

    final class ChatSizeFixture {
        let database = Database()
        let widget = SettingsWidget(name: "Chat")
        let stream = SettingsStream(name: "Stream")
        let scene = SettingsScene(name: "Scene")
        let sceneWidget: SettingsSceneWidget

        init(sceneWidgetJson: String = "{}") throws {
            widget.type = .chat
            widget.chat = try JSONDecoder().decode(SettingsWidgetChat.self,
                                                   from: Data(#"{"fontSize": 24, "height": 0.5}"#.utf8))
            sceneWidget = try JSONDecoder().decode(SettingsSceneWidget.self, from: Data(sceneWidgetJson.utf8))
            sceneWidget.widgetId = widget.id
            stream.enabled = true
            scene.widgets = [sceneWidget]
            database.widgets = [widget]
            database.streams = [stream]
            database.scenes = [scene]
        }
    }

    @Test(arguments: [
        ChatWidthCase(resolution: .r1920x1080, portrait: false, expected: 25),
        ChatWidthCase(resolution: .r1920x1080, portrait: true, expected: 48000 / 1080),
        ChatWidthCase(resolution: .r1280x720, portrait: false, expected: 37.5),
    ])
    func oldChatSceneWidgetWidthIsMigratedFromFontSize(_ testCase: ChatWidthCase) throws {
        let fixture = try ChatSizeFixture()
        fixture.stream.resolution = testCase.resolution
        fixture.stream.portrait = testCase.portrait
        fixture.database.migrateChatWidgetSizesToLayouts()
        #expect(areEqual([fixture.sceneWidget.layout.width], [testCase.expected], epsilon: 0.0001))
    }

    @Test
    func oldChatSceneWidgetHeightIsMigratedFromChatHeight() throws {
        let fixture = try ChatSizeFixture()
        fixture.database.migrateChatWidgetSizesToLayouts()
        #expect(fixture.sceneWidget.layout.height == 50)
    }

    @Test
    func migratedChatSceneWidgetIsNotMigratedAgain() throws {
        let fixture = try ChatSizeFixture(
            sceneWidgetJson: #"{"width": 60, "height": 70, "widthAndHeightMigrated": true}"#
        )
        fixture.database.migrateChatWidgetSizesToLayouts()
        #expect(fixture.sceneWidget.layout.width == 60)
        #expect(fixture.sceneWidget.layout.height == 70)
    }

    @Test
    func newChatSceneWidgetIsNotMigrated() throws {
        let fixture = try ChatSizeFixture()
        let sceneWidget = SettingsSceneWidget(widget: fixture.widget)
        fixture.scene.widgets = [sceneWidget]
        fixture.database.migrateChatWidgetSizesToLayouts()
        #expect(sceneWidget.layout.width == 20)
        #expect(sceneWidget.layout.height == 100)
    }

    @Test
    func widthAndHeightSurviveRoundTrip() throws {
        let sceneWidget = SettingsSceneWidget(widgetId: .init())
        sceneWidget.layout.width = 30
        sceneWidget.layout.height = 40
        let decoded = try JSONDecoder().decode(SettingsSceneWidget.self,
                                               from: JSONEncoder().encode(sceneWidget))
        #expect(decoded.layout.width == 30)
        #expect(decoded.layout.height == 40)
        #expect(decoded.widthAndHeightMigrated)
    }

    @Test
    func shapeEffectCropIsNotEncoded() throws {
        let fixture = ShapeCropFixture()
        let json = try #require(try String(data: JSONEncoder().encode(fixture.effect.shape), encoding: .utf8))
        #expect(!json.contains("crop"))
    }
}
