import SwiftUI

private struct CreateSrtlaServerStreamView: View {
    let model: Model
    let srtlaServer: SettingsSrtlaServer
    @Binding var presenting: Bool
    @State private var existingNames: [String] = []
    @State private var name = ""
    @State private var streamId = ""
    @State private var existingStreamIds: [String] = []
    @State private var identifier: SrtlaStreamIdentifier = .streamId
    @State private var srtPort = ""

    private func idError() -> String? {
        srtlaStreamIdError(streamId: streamId.trim(), existingStreamIds: existingStreamIds)
    }

    private func portError() -> String? {
        srtlaStreamPortError(database: model.database, id: UUID(), value: srtPort.trim())
    }

    private func identifierError() -> String? {
        switch identifier {
        case .streamId:
            idError()
        case .port:
            portError()
        }
    }

    private func makeUniqueStreamId() -> String {
        var streamId: String
        repeat {
            streamId = randomHumanString()
        } while existingStreamIds.contains(streamId)
        return streamId
    }

    private func create() {
        let stream = SettingsSrtlaServerStream()
        stream.name = makeCreateName(
            name: name,
            baseName: SettingsSrtlaServerStream.baseName,
            existingNames: srtlaServer.streams
        )
        switch identifier {
        case .streamId:
            stream.streamId = streamId.trim()
        case .port:
            stream.streamId = makeUniqueStreamId()
            stream.srtPort = UInt16(srtPort.trim())
        }
        srtlaServer.streams.append(stream)
        model.updateSrtlaVideoSourcesAndMics()
        presenting = false
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsSrtlaServerStream.baseName,
                                      existingNames: existingNames)
                Section {
                    SrtlaStreamIdentifierPickerView(identifier: $identifier)
                }
                switch identifier {
                case .streamId:
                    Section {
                        TextField("", text: $streamId)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                    } header: {
                        Text("Stream id")
                    } footer: {
                        VStack(alignment: .leading) {
                            FormFieldError(error: idError() ?? "")
                            Text(srtlaStreamIdHelp())
                        }
                    }
                case .port:
                    Section {
                        TextField("", text: $srtPort)
                            .keyboardType(.numbersAndPunctuation)
                            .disableAutocorrection(true)
                    } header: {
                        Text("SRT port")
                    } footer: {
                        VStack(alignment: .leading) {
                            FormFieldError(error: portError() ?? "")
                            Text(srtlaStreamPortHelp())
                        }
                    }
                }
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(nameInUseError(name: name.trim(), existingNames: existingNames) != nil
                        || identifierError() != nil)
                }
            }
            .onAppear {
                existingNames = srtlaServer.streams.map(\.name)
                existingStreamIds = srtlaServer.streams.map(\.streamId)
                streamId = makeUniqueStreamId()
                srtPort = String(model.database.makeUniqueSrtStreamPort())
            }
            .navigationTitle("Create stream")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

struct SrtlaServerSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var srtlaServer: SettingsSrtlaServer
    @State private var presentingCreate = false

    private func changeSrtPort(value: String) -> String? {
        if let error = isValidPort(value: value) {
            return error
        }
        return model.database.udpPortsInUseError(ports: [UInt16(value)!], owner: .srt)
    }

    private func changeSrtlaPort(value: String) -> String? {
        if let error = isValidSrtlaPort(value: value) {
            return error
        }
        return model.database.udpPortsInUseError(ports: [UInt16(value)!, UInt16(value)! + 1], owner: .srtla)
    }

    private func submitSrtPort(value: String) {
        guard let port = UInt16(value) else {
            return
        }
        srtlaServer.srtPort = port
        model.reloadSrtlaServer()
    }

    private func submitSrtlaPort(value: String) {
        guard let port = UInt16(value) else {
            return
        }
        srtlaServer.srtlaPort = port
        model.reloadSrtlaServer()
    }

    private func status() -> String {
        if srtlaServer.enabled {
            String(srtlaServer.streams.count)
        } else {
            "0"
        }
    }

    private func deleteStream(at indexes: IndexSet) {
        srtlaServer.streams.remove(atOffsets: indexes)
        model.reloadSrtlaServer()
        model.updateSrtlaVideoSourcesAndMics()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Toggle("Enabled", isOn: $srtlaServer.enabled)
                        .onChange(of: srtlaServer.enabled) { _ in
                            model.reloadSrtlaServer()
                        }
                }
                if srtlaServer.enabled {
                    InfoBannerView(text: "Disable the SRT(LA) server to change its settings.")
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "SRT port"),
                        value: String(srtlaServer.srtPort),
                        onChange: changeSrtPort,
                        onSubmit: submitSrtPort,
                        keyboardType: .numbersAndPunctuation
                    )
                    .disabled(srtlaServer.enabled)
                } footer: {
                    Text("The UDP port the SRT(LA) server listens for SRT publishers on.")
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "SRTLA port"),
                        value: String(srtlaServer.srtlaPort),
                        onChange: changeSrtlaPort,
                        onSubmit: submitSrtlaPort,
                        keyboardType: .numbersAndPunctuation
                    )
                    .disabled(srtlaServer.enabled)
                } footer: {
                    VStack(alignment: .leading) {
                        Text("The UDP port the SRT(LA) server listens for SRTLA publishers on.")
                        Text("")
                        Text("The UDP port \(srtlaServer.srtlaSrtPort()) will also be used.")
                    }
                }
                Section {
                    List {
                        let list = ForEach(srtlaServer.streams) { stream in
                            SrtlaServerStreamSettingsView(
                                status: model.statusOther,
                                srtlaServer: srtlaServer,
                                stream: stream
                            )
                            .contextMenuDeleteButton(disabled: model.srtlaServerEnabled()) {
                                if let offsets = makeOffsets(srtlaServer.streams, stream.id) {
                                    deleteStream(at: offsets)
                                }
                            }
                        }
                        if !model.srtlaServerEnabled() {
                            list.onDelete(perform: deleteStream)
                        } else {
                            list
                        }
                    }
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .disabled(srtlaServer.enabled)
                    .sheet(isPresented: $presentingCreate) {
                        CreateSrtlaServerStreamView(
                            model: model,
                            srtlaServer: srtlaServer,
                            presenting: $presentingCreate
                        )
                    }
                } header: {
                    Text("Streams")
                } footer: {
                    VStack(alignment: .leading) {
                        Text("Each stream can receive video from one SRT(LA) publisher.")
                        Text("")
                        SwipeLeftToDeleteHelpView(kind: String(localized: "a stream"))
                    }
                }
            }
            .navigationTitle("SRT(LA) server")
        } label: {
            HStack {
                Text("SRT(LA) server")
                Spacer()
                GrayTextView(text: status())
            }
        }
    }
}
