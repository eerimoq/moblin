import Foundation
@testable import Moblin
import Testing

private let safari = "com.apple.Safari"
private let notes = "com.apple.Notes"

private let windows = [
    MacScreenCaptureWindow(id: 1, bundleIdentifier: notes, applicationName: "Notes", title: "Notes"),
    MacScreenCaptureWindow(id: 2, bundleIdentifier: safari, applicationName: "Safari", title: "Apple"),
    MacScreenCaptureWindow(id: 3, bundleIdentifier: safari, applicationName: "Safari", title: "Moblin"),
]

struct FindWindowCase: CustomTestStringConvertible {
    let testDescription: String
    let bundleIdentifier: String
    let id: UInt32
    let index: Int?
}

struct SettingsScreenCaptureSuite {
    @Test
    func videoSourceKeepsScreenCaptureId() throws {
        let id = UUID()
        let widget = SettingsWidgetVideoSource()
        widget.videoSource.cameraPosition = .screenCapture
        widget.videoSource.screenCaptureCameraId = id
        let decoded = try JSONDecoder().decode(SettingsWidgetVideoSource.self,
                                               from: JSONEncoder().encode(widget))
        #expect(decoded.videoSource.cameraPosition == .screenCapture)
        #expect(decoded.videoSource.screenCaptureCameraId == id)
    }

    @Test
    func videoSourceWithoutScreenCaptureIdIsDefaultScreenCapture() throws {
        let json = #"{"cameraPosition": "Screen capture"}"#
        let widget = try JSONDecoder().decode(SettingsWidgetVideoSource.self, from: Data(json.utf8))
        #expect(widget.videoSource.cameraPosition == .screenCapture)
        #expect(widget.videoSource.screenCaptureCameraId == defaultScreenCaptureCameraId)
    }

    @Test
    func emptyScreenCaptureDecodesToDefaults() throws {
        let screenCapture = try JSONDecoder().decode(SettingsScreenCapture.self, from: Data("{}".utf8))
        #expect(screenCapture.name == SettingsScreenCapture.baseName)
        #expect(screenCapture.type == .display)
        #expect(screenCapture.bundleIdentifier == "")
        #expect(screenCapture.windowId == 0)
        #expect(screenCapture.windowTitle == "")
        #expect(screenCapture.showCursor)
    }

    @Test
    func unknownScreenCaptureTypeDecodesToDisplay() throws {
        let json = #"{"type": "Region"}"#
        let screenCapture = try JSONDecoder().decode(SettingsScreenCapture.self, from: Data(json.utf8))
        #expect(screenCapture.type == .display)
    }

    @Test
    func windowScreenCaptureTarget() {
        let screenCapture = SettingsScreenCapture()
        screenCapture.type = .window
        screenCapture.bundleIdentifier = safari
        screenCapture.windowId = 3
        #expect(screenCapture.toTarget()?.kind == .window(bundleIdentifier: safari, id: 3))
    }

    @Test
    func windowScreenCaptureIsRestored() throws {
        let screenCapture = SettingsScreenCapture()
        screenCapture.type = .window
        screenCapture.bundleIdentifier = safari
        screenCapture.applicationName = "Safari"
        screenCapture.windowId = 3
        screenCapture.windowTitle = "Moblin"
        let decoded = try JSONDecoder().decode(SettingsScreenCapture.self,
                                               from: JSONEncoder().encode(screenCapture))
        #expect(decoded.toTarget()?.kind == .window(bundleIdentifier: safari, id: 3))
    }

    @Test
    func displayScreenCaptureIsRestored() throws {
        let screenCapture = SettingsScreenCapture()
        screenCapture.displayUuid = "37D8832A-2D66-02CA-B9F7-8F30A301B230"
        let decoded = try JSONDecoder().decode(SettingsScreenCapture.self,
                                               from: JSONEncoder().encode(screenCapture))
        #expect(decoded.toTarget()?.kind == .display(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230"))
    }

    @Test
    func applicationScreenCaptureIsRestored() throws {
        let screenCapture = SettingsScreenCapture()
        screenCapture.type = .application
        screenCapture.bundleIdentifier = safari
        let decoded = try JSONDecoder().decode(SettingsScreenCapture.self,
                                               from: JSONEncoder().encode(screenCapture))
        #expect(decoded.toTarget()?.kind == .application(bundleIdentifier: safari))
    }

    @Test
    func setTypeClearsTarget() {
        let screenCapture = SettingsScreenCapture()
        screenCapture.type = .window
        screenCapture.bundleIdentifier = safari
        screenCapture.windowId = 3
        screenCapture.setType(type: .application)
        #expect(screenCapture.toTarget() == nil)
    }

    @Test
    func hiddenCursorScreenCaptureTarget() throws {
        let screenCapture = SettingsScreenCapture()
        screenCapture.displayUuid = "37D8832A-2D66-02CA-B9F7-8F30A301B230"
        screenCapture.showCursor = false
        let decoded = try JSONDecoder().decode(SettingsScreenCapture.self,
                                               from: JSONEncoder().encode(screenCapture))
        #expect(decoded.toTarget()?.showCursor == false)
    }

    @Test(arguments: [
        FindWindowCase(testDescription: "Window match", bundleIdentifier: safari, id: 3, index: 2),
        FindWindowCase(testDescription: "No window when window is gone",
                       bundleIdentifier: safari,
                       id: 4,
                       index: nil),
        FindWindowCase(testDescription: "Window in other application",
                       bundleIdentifier: safari,
                       id: 1,
                       index: nil),
        FindWindowCase(testDescription: "Application without windows",
                       bundleIdentifier: "com.apple.Music",
                       id: 1,
                       index: nil),
    ])
    func findWindow(testCase: FindWindowCase) {
        #expect(findMacScreenCaptureWindow(windows: windows,
                                           bundleIdentifier: testCase.bundleIdentifier,
                                           id: testCase.id) == testCase.index)
    }
}
