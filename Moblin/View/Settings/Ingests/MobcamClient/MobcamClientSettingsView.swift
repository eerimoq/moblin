import SwiftUI

private struct CreateMobcamClientStreamView: View {
    let model: Model
    let mobcamClient: SettingsMobcamClient
    @Binding var presenting: Bool
    @State private var existingNames: [String] = []
    @State private var name = ""

    private func create() {
        let stream = SettingsMobcamClientStream()
        stream.name = makeCreateName(
            name: name,
            baseName: SettingsMobcamClientStream.baseName,
            existingNames: mobcamClient.streams
        )
        mobcamClient.streams.append(stream)
        model.updateMobcamVideoSourcesAndMics()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsMobcamClientStream.baseName,
                                      existingNames: existingNames)
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(nameInUseError(name: name.trim(), existingNames: existingNames) != nil)
                }
            }
            .onAppear {
                existingNames = mobcamClient.streams.map(\.name)
            }
            .navigationTitle("Create stream")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct MobcamClientSettingsView: View {
    let model: Model
    @ObservedObject var mobcamClient: SettingsMobcamClient
    @State var numberOfEnabledStreams: Int = 0
    @State private var presentingCreate = false

    private func status() -> String {
        String(numberOfEnabledStreams)
    }

    private func deleteStream(at indexes: IndexSet) {
        mobcamClient.streams.remove(atOffsets: indexes)
        model.reloadMobcamClient()
        model.updateMobcamVideoSourcesAndMics()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Text("""
                    The Mobcam client allows Moblin to receive video and audio from an iPhone or iPad \
                    running Moblin, connected to this computer with a USB cable. Set the stream URL to \
                    mobcam://localhost:7790 in Moblin on the iPhone or iPad.
                    """)
                }
                Section {
                    List {
                        ForEach(mobcamClient.streams) { stream in
                            MobcamClientStreamSettingsView(model: model,
                                                           mobcamClient: mobcamClient,
                                                           stream: stream)
                                .contextMenuDeleteButton {
                                    if let offsets = makeOffsets(mobcamClient.streams, stream.id) {
                                        deleteStream(at: offsets)
                                    }
                                }
                        }
                        .onDelete(perform: deleteStream)
                    }
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .sheet(isPresented: $presentingCreate) {
                        CreateMobcamClientStreamView(model: model,
                                                     mobcamClient: mobcamClient,
                                                     presenting: $presentingCreate)
                    }
                } header: {
                    Text("Streams")
                } footer: {
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a stream"))
                }
            }
            .navigationTitle("Mobcam client")
        } label: {
            HStack {
                Text("Mobcam client")
                Spacer()
                GrayTextView(text: status())
            }
        }
        .onAppear {
            numberOfEnabledStreams = mobcamClient.streams.count(where: \.enabled)
        }
    }
}
