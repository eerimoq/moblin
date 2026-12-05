import SwiftUI

private struct DisplayPickerView: View {
    let model: Model
    @ObservedObject var screenCapture: SettingsScreenCapture
    let displays: [MacScreenCaptureDisplay]

    private func uuids() -> [String] {
        var uuids = displays.map(\.uuid)
        if !screenCapture.displayUuid.isEmpty, !uuids.contains(screenCapture.displayUuid) {
            uuids.append(screenCapture.displayUuid)
        }
        return uuids
    }

    private func name(uuid: String) -> String {
        if let index = displays.firstIndex(where: { $0.uuid == uuid }) {
            String(localized: "Display \(index + 1) (\(displays[index].width)x\(displays[index].height))")
        } else {
            unknownSad
        }
    }

    private func setDisplayUuid(displayUuid: String) {
        screenCapture.displayUuid = displayUuid
        model.screenCaptureSettingsUpdated(id: screenCapture.id)
    }

    var body: some View {
        Picker("Display", selection: Binding(get: { screenCapture.displayUuid }, set: setDisplayUuid)) {
            Text("-- None --")
                .tag("")
            ForEach(uuids(), id: \.self) {
                Text(name(uuid: $0))
            }
        }
    }
}

private struct ApplicationPickerView: View {
    let model: Model
    @ObservedObject var screenCapture: SettingsScreenCapture
    let applications: [MacScreenCaptureApplication]

    private func items() -> [MacScreenCaptureApplication] {
        var applications = applications
        if !screenCapture.bundleIdentifier.isEmpty,
           !applications.contains(where: { $0.bundleIdentifier == screenCapture.bundleIdentifier })
        {
            applications.append(MacScreenCaptureApplication(
                bundleIdentifier: screenCapture.bundleIdentifier,
                name: screenCapture.applicationName
            ))
        }
        return applications
    }

    private func setBundleIdentifier(bundleIdentifier: String) {
        screenCapture.bundleIdentifier = bundleIdentifier
        screenCapture.applicationName = applications
            .first(where: { $0.bundleIdentifier == bundleIdentifier })?.name ?? ""
        model.screenCaptureSettingsUpdated(id: screenCapture.id)
    }

    var body: some View {
        Picker(
            "Application",
            selection: Binding(get: { screenCapture.bundleIdentifier }, set: setBundleIdentifier)
        ) {
            Text("-- None --")
                .tag("")
            ForEach(items(), id: \.bundleIdentifier) {
                Text($0.name)
            }
        }
    }
}

private struct WindowPickerView: View {
    let model: Model
    @ObservedObject var screenCapture: SettingsScreenCapture
    let windows: [MacScreenCaptureWindow]

    private func items() -> [MacScreenCaptureWindow] {
        var windows = windows
        let windowId = screenCapture.windowId
        if windowId != 0, findMacScreenCaptureWindow(windows: windows,
                                                     bundleIdentifier: screenCapture.bundleIdentifier,
                                                     id: windowId) == nil
        {
            windows.removeAll { $0.id == windowId }
            windows.append(MacScreenCaptureWindow(id: windowId,
                                                  bundleIdentifier: screenCapture.bundleIdentifier,
                                                  applicationName: screenCapture.applicationName,
                                                  title: screenCapture.windowTitle))
        }
        return windows
    }

    private func setWindowId(windowId: UInt32) {
        let window = windows.first(where: { $0.id == windowId })
        screenCapture.windowId = windowId
        screenCapture.bundleIdentifier = window?.bundleIdentifier ?? ""
        screenCapture.applicationName = window?.applicationName ?? ""
        screenCapture.windowTitle = window?.title ?? ""
        model.screenCaptureSettingsUpdated(id: screenCapture.id)
    }

    var body: some View {
        Picker("Window", selection: Binding(get: { screenCapture.windowId }, set: setWindowId)) {
            Text("-- None --")
                .tag(UInt32(0))
            ForEach(items(), id: \.id) {
                Text("\($0.applicationName) — \($0.title)")
                    .tag($0.id)
            }
        }
    }
}

struct ScreenCaptureTargetView: View {
    let model: Model
    @ObservedObject var screenCapture: SettingsScreenCapture
    @State private var content = MacScreenCaptureContent()

    private func refresh() {
        Task { @MainActor in
            content = await model.listScreenCaptureContent()
        }
    }

    private func setType(type: SettingsScreenCaptureType) {
        guard type != screenCapture.type else {
            return
        }
        screenCapture.setType(type: type)
        model.screenCaptureSettingsUpdated(id: screenCapture.id)
    }

    private func setShowCursor(showCursor: Bool) {
        screenCapture.showCursor = showCursor
        model.screenCaptureSettingsUpdated(id: screenCapture.id)
    }

    var body: some View {
        Section {
            Picker("Type", selection: Binding(get: { screenCapture.type }, set: setType)) {
                ForEach(SettingsScreenCaptureType.allCases, id: \.self) {
                    Text($0.toString())
                }
            }
            .onAppear {
                refresh()
            }
            switch screenCapture.type {
            case .display:
                DisplayPickerView(model: model,
                                  screenCapture: screenCapture,
                                  displays: content.displays)
            case .application:
                ApplicationPickerView(model: model,
                                      screenCapture: screenCapture,
                                      applications: content.applications)
            case .window:
                WindowPickerView(model: model,
                                 screenCapture: screenCapture,
                                 windows: content.windows)
            }
            Toggle("Show cursor", isOn: Binding(get: { screenCapture.showCursor }, set: setShowCursor))
        } footer: {
            if screenCapture.type == .window {
                Text("""
                A window is captured until it is closed. Select a window again to capture \
                another one.
                """)
            }
        }
        Section {
            TextButtonView("Refresh") {
                refresh()
            }
        }
    }
}

struct ScreenCaptureSettingsView: View {
    let model: Model
    @ObservedObject var screenCaptures: SettingsScreenCaptures
    @ObservedObject var screenCapture: SettingsScreenCapture

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    NameEditView(name: $screenCapture.name, existingNames: screenCaptures.captures)
                        .onChange(of: screenCapture.name) { _ in
                            model.updateScreenCaptureVideoSources()
                        }
                }
                ScreenCaptureTargetView(model: model, screenCapture: screenCapture)
            }
            .navigationTitle("Screen capture")
        } label: {
            Text(screenCapture.name)
        }
    }
}
