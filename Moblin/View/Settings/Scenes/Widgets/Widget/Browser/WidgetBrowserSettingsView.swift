import SwiftUI

struct WidgetBrowserSettingsView: View {
    @EnvironmentObject var model: Model
    let widget: SettingsWidget
    @ObservedObject var browser: SettingsWidgetBrowser

    private func submitUrl(value: String) {
        guard URL(string: value.trim()) != nil else {
            return
        }
        browser.url = value.trim()
        model.resetSelectedScene(changeScene: false)
    }

    private func submitStyleSheet(value: String) {
        browser.styleSheet = value.trim()
        model.resetSelectedScene(changeScene: false)
    }

    private func changeWidthHeight(value: String) -> String? {
        guard let width = Int(value) else {
            return String(localized: "Not a number")
        }
        guard width > 0 else {
            return String(localized: "Too small")
        }
        guard width < 4000 else {
            return String(localized: "Too big")
        }
        return nil
    }

    private func submitWidth(value: String) {
        guard let width = Int(value) else {
            return
        }
        browser.width = width
        model.resetSelectedScene(changeScene: false)
    }

    private func submitHeight(value: String) {
        guard let height = Int(value) else {
            return
        }
        browser.height = height
        model.resetSelectedScene(changeScene: false)
    }

    private func submitFps(value: Float) {
        browser.baseFps = value
        model.resetSelectedScene(changeScene: false)
    }

    private func formatFps(value: Float) -> String {
        formatOneDecimal(value)
    }

    var body: some View {
        Section {
            Picker("Source", selection: $browser.source) {
                ForEach(SettingsWidgetBrowserSource.allCases, id: \.self) { source in
                    Text(source.toString())
                }
            }
            .onChange(of: browser.source) { _ in
                model.resetSelectedScene(changeScene: false)
            }
            if browser.source == .url {
                TextEditNavigationView(title: "URL",
                                       value: browser.url,
                                       onChange: isValidHttpUrl,
                                       onSubmit: submitUrl)
            }
        }
        if browser.source == .files {
            WidgetBrowserFilesPickerView(model: model, browser: browser) {
                model.resetSelectedScene(changeScene: false)
            }
        }
        Section {
            MultiLineTextFieldNavigationView(
                title: String(localized: "Style sheet"),
                placeholder: "body {}",
                value: browser.styleSheet,
                onSubmit: submitStyleSheet,
                footers: [
                    String(localized: "For example:"),
                    "",
                    "body {background-color: powderblue;}",
                    "h1 {color: blue;}",
                    "p {color: red;}",
                ]
            )
        }
        Section {
            Picker("Resolution", selection: $browser.resolution) {
                ForEach(SettingsWidgetBrowserResolution.allCases, id: \.self) { resolution in
                    Text(resolution.toString())
                }
            }
            .onChange(of: browser.resolution) { _ in
                model.resetSelectedScene(changeScene: false)
            }
            switch browser.resolution {
            case .manual:
                TextEditNavigationView(
                    title: String(localized: "Width"),
                    value: String(browser.width),
                    onChange: changeWidthHeight,
                    onSubmit: submitWidth,
                    keyboardType: .numbersAndPunctuation
                )
                TextEditNavigationView(title: String(localized: "Height"),
                                       value: String(browser.height),
                                       onChange: changeWidthHeight,
                                       onSubmit: submitHeight,
                                       keyboardType: .numbersAndPunctuation)
            case .stream, .widgetFrame:
                TextItemLocalizedView(name: "Width", value: String(browser.width))
                TextItemLocalizedView(name: "Height", value: String(browser.height))
            }
        } footer: {
            switch browser.resolution {
            case .manual:
                Text("The webpage is rendered at the given width and height.")
            case .stream:
                Text("""
                The webpage is rendered at the stream resolution, which is useful for full \
                screen overlays.
                """)
            case .widgetFrame:
                Text("""
                The webpage is rendered at the size of the widget's frame in the scene. Resize \
                the frame in the scene editor or with the width and height in the scene's widget \
                settings.
                """)
            }
        }
        Section {
            Toggle("Local only", isOn: $browser.localOnly)
                .onChange(of: browser.localOnly) { _ in
                    model.resetSelectedScene(changeScene: false)
                }
            let image = Image(systemName: "hand.tap")
            if browser.localOnly {
                Toggle("\(image) Interactive browser widgets", isOn: Binding(get: {
                    model.interactiveBrowsers
                }, set: {
                    model.setInteractiveBrowserWidgets(on: $0)
                }))
                if !model.interactiveBrowsers {
                    Text("""
                    ⚠️ Tap the \(image) Interactive browser widgets quick button to \
                    hide/show browsers, or enable the toggle above.
                    """)
                }
            }
        }
        if !browser.localOnly {
            Section {
                NavigationLink {
                    InlinePickerView(
                        title: "Mode",
                        onChange: { value in
                            browser
                                .mode = SettingsWidgetBrowserMode(rawValue: value) ?? .periodicAudioAndVideo
                            model.resetSelectedScene(changeScene: false)
                        },
                        items: SettingsWidgetBrowserMode.allCases
                            .map { .init(id: $0.rawValue, text: $0.toString()) },
                        selectedId: browser.mode.rawValue
                    )
                } label: {
                    HStack {
                        Text("Mode")
                        Spacer()
                        Text(browser.mode.toString()).foregroundStyle(.gray)
                    }
                }
                if browser.mode == .periodicAudioAndVideo {
                    HStack {
                        Text("Base FPS")
                        SliderView(
                            value: browser.baseFps,
                            minimum: 1,
                            maximum: 15,
                            step: 1,
                            onSubmit: submitFps,
                            width: 60,
                            format: formatFps
                        )
                    }
                }
            } footer: {
                VStack(alignment: .leading) {
                    Text("""
                    When \"Audio and video only\" mode is selected, images, text, GIFs etc. \
                    will only be shown when a video (.mp4/.mov) is playing, reducing overall \
                    energy consumption.
                    """)
                    Text("")
                    Text("""
                    When \"Audio only\" mode is selected, no video will be rendered at all. \
                    Only audio will play.
                    """)
                }
            }
        }
        Section {
            Toggle("Moblin access", isOn: $browser.moblinAccess)
                .onChange(of: browser.moblinAccess) { _ in
                    model.resetSelectedScene(changeScene: false)
                }
            if browser.moblinAccess {
                Toggle("Speech to text", isOn: $browser.speechToText)
                    .onChange(of: browser.speechToText) { _ in
                        model.resetSelectedScene(changeScene: false)
                    }
            }
        } footer: {
            Text(
                "Give the webpage access to various data in Moblin, for example chat messages and your location."
            )
        }
        WidgetEffectsView(model: model, widget: widget)
    }
}
