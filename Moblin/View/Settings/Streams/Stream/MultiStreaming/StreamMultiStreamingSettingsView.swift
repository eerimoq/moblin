import SwiftUI

private struct DestinationView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var stream: SettingsStream
    @ObservedObject var destination: SettingsStreamMultiStreamingDestination

    private func toggleDisabled() -> Bool {
        !stream.supportsMultiStreaming() || (stream.enabled && (model.isLive || model.isRecording))
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    NameEditView(name: $destination.name, existingNames: stream.multiStreaming.destinations)
                }
                Section {
                    NavigationLink {
                        StreamMultiStreamingUrlView(stream: stream, destination: destination)
                            .disabled(stream.enabled && (model.isLive || model.isRecording))
                    } label: {
                        TextItemLocalizedView(name: "URL", value: destination.url, sensitive: true)
                    }
                }
            }
            .navigationTitle("Destination")
        } label: {
            Toggle(isOn: $destination.enabled) {
                Text(destination.name)
            }
            .onChange(of: destination.enabled) { _ in
                model.reloadStreamIfEnabled(stream: stream)
            }
            .disabled(toggleDisabled())
        }
    }
}

struct StreamMultiStreamingSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var stream: SettingsStream
    @ObservedObject var multiStreaming: SettingsStreamMultiStreaming
    @State private var presentingCreate = false

    private func numberOfEnabledDestinations() -> String {
        let count = multiStreaming.destinations.count(where: \.enabled)
        return String(count)
    }

    private func createDisabled() -> Bool {
        !stream.supportsMultiStreaming() || (stream.enabled && (model.isLive || model.isRecording))
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        Text("Stream to additional destinations directly from this device.")
                        Text("")
                        Text("⚠️ This will increase network bandwidth usage, system load and device heat.")
                    }
                }
                if !stream.supportsMultiStreaming() {
                    Section {
                        Text("""
                        Only RTMP streams can have additional destinations. \
                        This stream uses \(stream.protocolString()).
                        """)
                    }
                }
                Section {
                    List {
                        let items = ForEach(multiStreaming.destinations) { destination in
                            DestinationView(stream: stream, destination: destination)
                                .contextMenuDeleteButton(disabled: stream
                                    .enabled && (model.isLive || model.isRecording))
                                {
                                    multiStreaming.destinations
                                        .removeAll { $0.id == destination.id }
                                }
                        }
                        if stream.enabled, model.isLive || model.isRecording {
                            items
                        } else {
                            items
                                .onDelete {
                                    multiStreaming.destinations.remove(atOffsets: $0)
                                }
                        }
                    }
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .disabled(createDisabled())
                    .sheet(isPresented: $presentingCreate) {
                        CreateNameUrlSheetView(
                            title: "Create destination",
                            existingItems: multiStreaming.destinations,
                            baseName: SettingsStreamMultiStreamingDestination.baseName,
                            placeholder: "rtmp://foobar.org:3321/app/5678",
                            allowedSchemes: ["rtmp", "rtmps"],
                            examples: rtmpExamples,
                            presenting: $presentingCreate
                        ) { name, url in
                            let destination = SettingsStreamMultiStreamingDestination()
                            destination.name = name
                            destination.url = url
                            multiStreaming.destinations.append(destination)
                        }
                    }
                } footer: {
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a destination"))
                }
            }
            .navigationTitle("Multi streaming")
        } label: {
            HStack {
                Text("Multi streaming")
                Spacer()
                if stream.supportsMultiStreaming() {
                    GrayTextView(text: numberOfEnabledDestinations())
                }
            }
        }
    }
}
