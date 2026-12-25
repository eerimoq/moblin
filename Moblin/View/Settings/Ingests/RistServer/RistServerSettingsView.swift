import SwiftUI

private struct CreateRistServerStreamView: View {
    let model: Model
    let ristServer: SettingsRistServer
    @Binding var presenting: Bool
    @State private var existingNames: [String] = []
    @State private var name = ""
    @State private var virtualPort = ""
    @State private var existingVirtualPorts: [UInt16] = []

    private func idError() -> String? {
        ristVirtualPortError(value: virtualPort.trim(), usedPorts: existingVirtualPorts)
    }

    private func create() {
        let stream = SettingsRistServerStream()
        stream.name = makeCreateName(
            name: name,
            baseName: SettingsRistServerStream.baseName,
            existingNames: ristServer.streams
        )
        stream.virtualDestinationPort = UInt16(virtualPort.trim())!
        ristServer.streams.append(stream)
        model.updateRistVideoSourcesAndMics()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsRistServerStream.baseName,
                                      existingNames: existingNames)
                Section {
                    TextField("", text: $virtualPort)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .keyboardType(.numbersAndPunctuation)
                } header: {
                    Text("Virtual port")
                } footer: {
                    VStack(alignment: .leading) {
                        FormFieldError(error: idError() ?? "")
                        Text("The virtual destination port for this stream.")
                    }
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
                existingNames = ristServer.streams.map(\.name)
                existingVirtualPorts = ristServer.streams.map(\.virtualDestinationPort)
                virtualPort = String(ristServer.makeUniqueVirtualDestinationPort())
            }
            .navigationTitle("Create stream")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct RistServerSettingsView: View {
    let model: Model
    @ObservedObject var ristServer: SettingsRistServer
    @State private var presentingCreate = false

    private func changePort(value: String) -> String? {
        if let error = isValidPort(value: value) {
            return error
        }
        return model.database.udpPortsInUseError(ports: [UInt16(value)!], owner: .rist)
    }

    private func submitPort(value: String) {
        guard let port = UInt16(value) else {
            return
        }
        ristServer.port = port
        model.reloadRistServer()
    }

    private func status() -> String {
        if ristServer.enabled {
            String(ristServer.streams.count)
        } else {
            "0"
        }
    }

    private func deleteStream(at indexes: IndexSet) {
        ristServer.streams.remove(atOffsets: indexes)
        model.reloadRistServer()
        model.updateRistVideoSourcesAndMics()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Text("The RIST server allows Moblin to receive video streams over the network.")
                }
                Section {
                    Toggle("Enabled", isOn: $ristServer.enabled)
                        .onChange(of: ristServer.enabled) { _ in
                            model.reloadRistServer()
                        }
                }
                if ristServer.enabled {
                    InfoBannerView(text: "Disable the RIST server to change its settings.")
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "Port"),
                        value: String(ristServer.port),
                        onChange: changePort,
                        onSubmit: submitPort,
                        keyboardType: .numbersAndPunctuation
                    )
                    .disabled(ristServer.enabled)
                } footer: {
                    Text("The UDP port the RIST server listens for RIST publishers on.")
                }
                Section {
                    List {
                        let list = ForEach(ristServer.streams) { stream in
                            RistServerStreamSettingsView(
                                status: model.statusOther,
                                ristServer: ristServer,
                                stream: stream
                            )
                            .contextMenuDeleteButton(disabled: ristServer.enabled) {
                                if let offsets = makeOffsets(ristServer.streams, stream.id) {
                                    deleteStream(at: offsets)
                                }
                            }
                        }
                        if !ristServer.enabled {
                            list.onDelete(perform: deleteStream)
                        } else {
                            list
                        }
                    }
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .disabled(model.ristServerEnabled())
                    .sheet(isPresented: $presentingCreate) {
                        CreateRistServerStreamView(
                            model: model,
                            ristServer: ristServer,
                            presenting: $presentingCreate
                        )
                    }
                } header: {
                    Text("Streams")
                } footer: {
                    VStack(alignment: .leading) {
                        Text("Each stream can receive video from one RIST publisher.")
                        Text("")
                        SwipeLeftToDeleteHelpView(kind: String(localized: "a stream"))
                    }
                }
            }
            .navigationTitle("RIST server")
        } label: {
            HStack {
                Text("RIST server")
                Spacer()
                GrayTextView(text: status())
            }
        }
    }
}
