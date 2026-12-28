import Foundation

enum MacScreenCaptureTargetKind: Equatable {
    case firstDisplay
    case display(uuid: String)
    case application(bundleIdentifier: String)
    case window(bundleIdentifier: String, id: UInt32)
}

struct MacScreenCaptureTarget: Equatable {
    let id: UUID
    let name: String
    let kind: MacScreenCaptureTargetKind
    let showCursor: Bool
}

protocol MacScreenCapturing: AnyObject {
    var target: MacScreenCaptureTarget { get }
    func stop()
}

struct MacScreenCaptureDisplay {
    let uuid: String
    let width: Int
    let height: Int
}

struct MacScreenCaptureApplication {
    let bundleIdentifier: String
    let name: String
}

struct MacScreenCaptureWindow {
    let id: UInt32
    let bundleIdentifier: String
    let applicationName: String
    let title: String
}

struct MacScreenCaptureContent {
    var displays: [MacScreenCaptureDisplay] = []
    var applications: [MacScreenCaptureApplication] = []
    var windows: [MacScreenCaptureWindow] = []
}

func findMacScreenCaptureWindow(windows: [MacScreenCaptureWindow],
                                bundleIdentifier: String,
                                id: UInt32) -> Int?
{
    windows.firstIndex { $0.bundleIdentifier == bundleIdentifier && $0.id == id }
}
