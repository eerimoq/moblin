import SwiftUI

private struct CreateRtmpServerStreamView: View {
    let model: Model
    let rtmpServer: SettingsRtmpServer
    @Binding var presenting: Bool
    @State private var existingNames: [String] = []
    @State private var name = ""
    @State private var streamKey = ""
    @State private var existingStreamKeys: [String] = []

    private func idError() -> String? {
        streamKeyInUseError(streamKey: streamKey.trim(), existingStreamKeys: existingStreamKeys)
    }

    private func create() {
        let stream = SettingsRtmpServerStream()
        stream.name = makeCreateName(
            name: name,
            baseName: SettingsRtmpServerStream.baseName,
            existingNames: rtmpServer.streams
        )
        stream.streamKey = streamKey.trim()
        rtmpServer.streams.append(stream)
        model.updateRtmpVideoSourcesAndMics()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsRtmpServerStream.baseName,
                                      existingNames: existingNames)
                Section {
                    TextField("", text: $streamKey)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                } header: {
                    Text("Stream key")
                } footer: {
                    FormFieldError(error: idError() ?? "")
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(nameInUseError(name: name.trim(), existingNames: existingNames) != nil
                        || idError() != nil)
                }
            }
            .onAppear {
                existingNames = rtmpServer.streams.map(\.name)
                existingStreamKeys = rtmpServer.streams.map(\.streamKey)
                repeat {
                    streamKey = randomHumanString()
                } while existingStreamKeys.contains(streamKey)
            }
            .navigationTitle("Create stream")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct RtmpServerSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var rtmpServer: SettingsRtmpServer
    @State private var presentingCreate = false

    private func submitPort(value: String) {
        guard let port = UInt16(value) else {
            return
        }
        rtmpServer.port = port
        model.reloadRtmpServer()
    }

    private func status() -> String {
        if rtmpServer.enabled {
            String(rtmpServer.streams.count)
        } else {
            "0"
        }
    }

    private func deleteStream(at indexes: IndexSet) {
        rtmpServer.streams.remove(atOffsets: indexes)
        model.reloadRtmpServer()
        model.updateRtmpVideoSourcesAndMics()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Text("""
                    The RTMP server allows Moblin to receive video streams over the network. \
                    This allows the use of some drones and other cameras as sources.
                    """)
                }
                Section {
                    Toggle("Enabled", isOn: $rtmpServer.enabled)
                        .onChange(of: rtmpServer.enabled) { _ in
                            model.reloadRtmpServer()
                        }
                }
                if rtmpServer.enabled {
                    InfoBannerView(text: "Disable the RTMP server to change its settings.")
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "Port"),
                        value: String(rtmpServer.port),
                        onChange: isValidPort,
                        onSubmit: submitPort,
                        keyboardType: .numbersAndPunctuation
                    )
                    .disabled(rtmpServer.enabled)
                } footer: {
                    Text("The TCP port the RTMP server listens for RTMP publishers on.")
                }
                Section {
                    List {
                        let list = ForEach(rtmpServer.streams) { stream in
                            RtmpServerStreamSettingsView(
                                status: model.statusOther,
                                rtmpServer: rtmpServer,
                                stream: stream
                            )
                            .contextMenuDeleteButton(disabled: rtmpServer.enabled) {
                                if let offsets = makeOffsets(rtmpServer.streams, stream.id) {
                                    deleteStream(at: offsets)
                                }
                            }
                        }
                        if !rtmpServer.enabled {
                            list.onDelete(perform: deleteStream)
                        } else {
                            list
                        }
                    }
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .disabled(model.rtmpServerEnabled())
                    .sheet(isPresented: $presentingCreate) {
                        CreateRtmpServerStreamView(
                            model: model,
                            rtmpServer: rtmpServer,
                            presenting: $presentingCreate
                        )
                    }
                } header: {
                    Text("Streams")
                } footer: {
                    VStack(alignment: .leading) {
                        Text("Each stream can receive video from one RTMP publisher, typically a drone.")
                        Text("")
                        SwipeLeftToDeleteHelpView(kind: String(localized: "a stream"))
                    }
                }
            }
            .navigationTitle("RTMP server")
        } label: {
            HStack {
                Text("RTMP server")
                Spacer()
                GrayTextView(text: status())
            }
        }
    }
}
