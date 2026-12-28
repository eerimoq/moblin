import SwiftUI

private struct CreateWhipServerStreamView: View {
    let model: Model
    let whipServer: SettingsWhipServer
    @Binding var presenting: Bool
    @State private var existingNames: [String] = []
    @State private var name = ""
    @State private var streamKey = ""
    @State private var existingStreamKeys: [String] = []

    private func idError() -> String? {
        streamKeyInUseError(streamKey: streamKey.trim(), existingStreamKeys: existingStreamKeys)
    }

    private func create() {
        let stream = SettingsWhipServerStream()
        stream.name = makeCreateName(
            name: name,
            baseName: SettingsWhipServerStream.baseName,
            existingNames: whipServer.streams
        )
        stream.streamKey = streamKey.trim()
        whipServer.streams.append(stream)
        model.updateWhipVideoSourcesAndMics()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsWhipServerStream.baseName,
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
                existingNames = whipServer.streams.map(\.name)
                existingStreamKeys = whipServer.streams.map(\.streamKey)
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

struct WhipServerSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var whipServer: SettingsWhipServer
    @State private var presentingCreate = false

    private func submitPort(value: String) {
        guard let port = UInt16(value) else {
            return
        }
        whipServer.port = port
        model.reloadWhipServer()
    }

    private func status() -> String {
        if whipServer.enabled {
            String(whipServer.streams.count)
        } else {
            "0"
        }
    }

    private func deleteStream(at indexes: IndexSet) {
        whipServer.streams.remove(atOffsets: indexes)
        model.reloadWhipServer()
        model.updateWhipVideoSourcesAndMics()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Text("The WHIP server allows Moblin to receive video streams over the network.")
                }
                Section {
                    Toggle("Enabled", isOn: $whipServer.enabled)
                        .onChange(of: whipServer.enabled) { _ in
                            model.reloadWhipServer()
                        }
                }
                if whipServer.enabled {
                    InfoBannerView(text: "Disable the WHIP server to change its settings.")
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "Port"),
                        value: String(whipServer.port),
                        onChange: isValidPort,
                        onSubmit: submitPort,
                        keyboardType: .numbersAndPunctuation
                    )
                    .disabled(whipServer.enabled)
                } footer: {
                    Text("The TCP port the WHIP server listens for WHIP streams on.")
                }
                Section {
                    List {
                        let list = ForEach(whipServer.streams) { stream in
                            WhipServerStreamSettingsView(
                                status: model.statusOther,
                                whipServer: whipServer,
                                stream: stream
                            )
                            .contextMenuDeleteButton(disabled: whipServer.enabled) {
                                if let offsets = makeOffsets(whipServer.streams, stream.id) {
                                    deleteStream(at: offsets)
                                }
                            }
                        }
                        if !whipServer.enabled {
                            list.onDelete(perform: deleteStream)
                        } else {
                            list
                        }
                    }
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .disabled(whipServer.enabled)
                    .sheet(isPresented: $presentingCreate) {
                        CreateWhipServerStreamView(
                            model: model,
                            whipServer: whipServer,
                            presenting: $presentingCreate
                        )
                    }
                } header: {
                    Text("Streams")
                } footer: {
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a stream"))
                }
            }
            .navigationTitle("WHIP server")
        } label: {
            HStack {
                Text("WHIP server")
                Spacer()
                GrayTextView(text: status())
            }
        }
    }
}
