import CoreMedia
import SwiftUI
import UniformTypeIdentifiers

private struct VideoPickerView: UIViewControllerRepresentable {
    let model: Model

    func makeUIViewController(context _: Context) -> UIDocumentPickerViewController {
        let documentPicker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.movie],
            asCopy: true
        )
        documentPicker.delegate = model
        return documentPicker
    }

    func updateUIViewController(_: UIDocumentPickerViewController, context _: Context) {}
}

private let ffmpegCommand = """
ffmpeg -c:v libvpx-vp9 -i input.webm -c:v hevc_videotoolbox -alpha_quality 1 -vtag hvc1 output.mov
"""

private struct HelpView: View {
    @Binding var presentingHelp: Bool

    var body: some View {
        NavigationView {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        Text("NOTE: Only works on Mac as `hevc_videotoolbox` uses Apple’s encoder.")
                        Text("")
                        CommandCopyView(command: ffmpegCommand)
                    }
                } header: {
                    Text("How to convert `.webm` (VP9) to `.mov` (HEVC) with alpha channel")
                }
            }
            .navigationTitle("Help")
            .toolbar {
                CloseToolbar(presenting: $presentingHelp)
            }
        }
    }
}

private struct StingerView: View {
    let model: Model
    let title: LocalizedStringKey
    @Binding var stinger: SettingsStreamReplayStinger
    @State private var showPicker = false
    @State private var presentingHelp: Bool = false

    private func onUrl(url: URL) {
        stinger.name = url.lastPathComponent
        if let filename = stinger.makeFilename() {
            model.replayTransitionsStorage.remove(filename: filename)
            model.replayTransitionsStorage.add(filename: filename, url: url)
        }
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Button {
                        showPicker = true
                        model.onDocumentPickerUrl = onUrl
                    } label: {
                        HCenter {
                            if stinger.name.isEmpty {
                                Text("Select video")
                            } else {
                                Text(stinger.name)
                            }
                        }
                    }
                    .sheet(isPresented: $showPicker) {
                        VideoPickerView(model: model)
                    }
                } footer: {
                    Text("Use the HEVC/H.265 codec with alpha channel for transparent background.")
                }
                Section {
                    TextButtonView("Help") {
                        presentingHelp = true
                    }
                    .sheet(isPresented: $presentingHelp) {
                        HelpView(presentingHelp: $presentingHelp)
                    }
                }
            }
            .navigationTitle(title)
        } label: {
            HStack {
                Text(title)
                Spacer()
                GrayTextView(text: stinger.name)
            }
        }
    }
}

private struct LayoutView: View {
    let model: Model
    @ObservedObject var replay: SettingsStreamReplay

    private func dimensions() -> CMVideoDimensions {
        model.stream.resolution.dimensions(portrait: model.stream.portrait)
    }

    private func generalAndAlignmentPicker() -> some View {
        HStack {
            HStack {
                CopyPasteLayoutView(layout: $replay.layout, hasCrop: false)
                Spacer()
            }
            Divider()
            AlignmentPickerView(alignment: replay.layout.alignment) { alignment in
                let dimensions = dimensions()
                let canvasSize = CGSize(width: Double(dimensions.width), height: Double(dimensions.height))
                let size = CGSize(width: canvasSize.width * replay.layout.size / 100,
                                  height: canvasSize.height * replay.layout.size / 100)
                replay.layout = sceneEditorAlignedLayout(replay.layout, alignment, size, canvasSize)
            }
        }
    }

    var body: some View {
        Section {
            generalAndAlignmentPicker()
            PositionEditView(
                title: "X",
                number: $replay.layout.x,
                onSubmit: {},
                incrementImageName: "arrow.forward.circle",
                decrementImageName: "arrow.backward.circle",
                mirror: replay.layout.alignment.mirrorPositionHorizontally(),
                total: Double(dimensions().width)
            )
            PositionEditView(
                title: "Y",
                number: $replay.layout.y,
                onSubmit: {},
                incrementImageName: "arrow.down.circle",
                decrementImageName: "arrow.up.circle",
                mirror: replay.layout.alignment.mirrorPositionVertically(),
                total: Double(dimensions().height)
            )
            SizeEditView(
                number: $replay.layout.size,
                total: Double(dimensions().width),
                onSubmit: {}
            )
        } header: {
            Text("Layout")
        }
        .onChange(of: replay.layout) { _ in
            model.replayEffect?.setLayout(layout: replay.layout)
        }
    }
}

struct StreamReplaySettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    let stream: SettingsStream
    @ObservedObject var replay: SettingsStreamReplay

    var body: some View {
        Form {
            Section {
                Toggle("Enabled", isOn: $replay.enabled)
                    .onChange(of: replay.enabled) { _ in
                        if stream.enabled {
                            model.streamReplayEnabledUpdated()
                        }
                    }
            }
            if database.showAllSettings {
                LayoutView(model: model, replay: replay)
                Section {
                    Picker("Transition", selection: $replay.transitionType) {
                        ForEach(SettingsStreamReplayTransitionType.allCases, id: \.self) { transitionType in
                            Text(transitionType.toString())
                        }
                    }
                    switch replay.transitionType {
                    case .fade:
                        EmptyView()
                    case .stingers:
                        StingerView(model: model, title: "In video", stinger: $replay.inStinger)
                        StingerView(model: model, title: "Out video", stinger: $replay.outStinger)
                    case .none:
                        EmptyView()
                    }
                }
                Section {
                    Picker("Post trigger delay", selection: $replay.postTriggerDelay) {
                        ForEach([2, 3, 4, 5], id: \.self) { delay in
                            Text(formatShortDuration(seconds: delay))
                        }
                    }
                } footer: {
                    Text("Seconds to record after the Instant replay/Save replay button is pressed.")
                }
            }
        }
        .navigationTitle("Replay")
    }
}
