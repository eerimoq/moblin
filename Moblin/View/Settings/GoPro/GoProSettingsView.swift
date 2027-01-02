import SwiftUI

func qrCodeHeight(_ metrics: GeometryProxy) -> Double {
    metrics.size.width * 0.5
}

private struct GoProLaunchLiveStreamSection: View {
    @ObservedObject var launchLiveStream: SettingsGoProLaunchLiveStream

    var body: some View {
        Section {
            Toggle("HERO 12/13", isOn: $launchLiveStream.isHero12Or13)
            Picker("Resolution", selection: $launchLiveStream.resolution) {
                ForEach(SettingsGoProLaunchLiveStreamResolution.allCases, id: \.self) { resolution in
                    Text(resolution.rawValue)
                }
            }
        }
    }
}

private struct GoProLaunchLiveStreamSettingsView: View {
    @ObservedObject var goPro: SettingsGoPro
    @ObservedObject var launchLiveStream: SettingsGoProLaunchLiveStream
    @State private var qrCode: UIImage?

    private func generate() {
        qrCode = GoPro.generateLaunchLiveStream(isHero12Or13: launchLiveStream.isHero12Or13,
                                                resolution: launchLiveStream.resolution)
    }

    var body: some View {
        GeometryReader { metrics in
            Form {
                Section {
                    NameEditView(name: $launchLiveStream.name, existingNames: goPro.launchLiveStream)
                }
                GoProLaunchLiveStreamSection(launchLiveStream: launchLiveStream)
                if let qrCode {
                    Section {
                        QrCodeImageView(image: qrCode, height: qrCodeHeight(metrics))
                    }
                }
            }
            .onChange(of: launchLiveStream.isHero12Or13) { _ in
                generate()
            }
            .onChange(of: launchLiveStream.resolution) { _ in
                generate()
            }
            .onAppear {
                generate()
            }
            .navigationTitle("Launch live stream")
        }
    }
}

private struct GoProLaunchLiveStreamSettingsEntryView: View {
    @ObservedObject var goPro: SettingsGoPro
    @ObservedObject var launchLiveStream: SettingsGoProLaunchLiveStream

    var body: some View {
        NavigationLink {
            GoProLaunchLiveStreamSettingsView(goPro: goPro, launchLiveStream: launchLiveStream)
        } label: {
            DraggableItemTextView(name: launchLiveStream.name)
        }
    }
}

private struct GoProWifiCredentialsSection: View {
    @ObservedObject var wifiCredentials: SettingsGoProWifiCredentials

    var body: some View {
        Section {
            NavigationLink {
                WiFiSsidEditView(value: wifiCredentials.ssid, required: true) {
                    wifiCredentials.ssid = $0
                }
            } label: {
                TextItemLocalizedView(name: "SSID", value: wifiCredentials.ssid)
            }
            NavigationLink {
                TextEditView(
                    title: String(localized: "Password"),
                    value: wifiCredentials.password,
                    onSubmit: {
                        wifiCredentials.password = $0
                    }
                )
            } label: {
                TextItemLocalizedView(
                    name: "Password",
                    value: wifiCredentials.password,
                    sensitive: true
                )
            }
        }
    }
}

private struct GoProWifiCredentialsSettingsView: View {
    @ObservedObject var goPro: SettingsGoPro
    @ObservedObject var wifiCredentials: SettingsGoProWifiCredentials
    @State var qrCode: UIImage?

    private func generate() {
        qrCode = GoPro.generateWifiCredentialsQrCode(
            ssid: wifiCredentials.ssid,
            password: wifiCredentials.password
        )
    }

    var body: some View {
        GeometryReader { metrics in
            Form {
                Section {
                    NameEditView(name: $wifiCredentials.name, existingNames: goPro.wifiCredentials)
                }
                GoProWifiCredentialsSection(wifiCredentials: wifiCredentials)
                if let qrCode {
                    Section {
                        QrCodeImageView(image: qrCode, height: qrCodeHeight(metrics))
                    }
                }
            }
            .onChange(of: wifiCredentials.ssid) { _ in
                generate()
            }
            .onChange(of: wifiCredentials.password) { _ in
                generate()
            }
            .onAppear {
                generate()
            }
            .navigationTitle("WiFi credentials")
        }
    }
}

private struct GoProWifiCredentialsSettingsEntryView: View {
    @ObservedObject var goPro: SettingsGoPro
    @ObservedObject var wifiCredentials: SettingsGoProWifiCredentials

    var body: some View {
        NavigationLink {
            GoProWifiCredentialsSettingsView(goPro: goPro, wifiCredentials: wifiCredentials)
        } label: {
            DraggableItemTextView(name: wifiCredentials.name)
        }
    }
}

private struct GoProRtmpUrlSection: View {
    @EnvironmentObject var model: Model
    @ObservedObject var status: StatusOther
    @ObservedObject var rtmpUrl: SettingsGoProRtmpUrl

    private func serverUrls() -> [String] {
        guard let stream = model.getRtmpStream(id: rtmpUrl.serverStreamId) else {
            return []
        }
        var serverUrls: [String] = []
        for status in status.ipStatuses.filter({ $0.ipType == .ipv4 }) {
            serverUrls.append(rtmpServerStreamUrl(
                address: status.ipType.formatAddress(status.ip),
                port: model.database.ingests.rtmpServer.port,
                streamKey: stream.streamKey
            ))
        }
        serverUrls.append(rtmpServerStreamUrl(
            address: personalHotspotLocalAddress,
            port: model.database.ingests.rtmpServer.port,
            streamKey: stream.streamKey
        ))
        for status in status.ipStatuses.filter({ $0.ipType == .ipv6 }) {
            serverUrls.append(rtmpServerStreamUrl(
                address: status.ipType.formatAddress(status.ip),
                port: model.database.ingests.rtmpServer.port,
                streamKey: stream.streamKey
            ))
        }
        return serverUrls
    }

    var body: some View {
        Section {
            Picker("Type", selection: $rtmpUrl.type) {
                ForEach(SettingsDjiDeviceUrlType.allCases, id: \.self) {
                    Text($0.toString())
                }
            }
            if rtmpUrl.type == .server {
                if model.database.ingests.rtmpServer.streams.isEmpty {
                    Text("No RTMP server streams exists")
                } else {
                    Picker("Stream", selection: $rtmpUrl.serverStreamId) {
                        ForEach(model.database.ingests.rtmpServer.streams) { stream in
                            Text(stream.name)
                                .tag(stream.id)
                        }
                    }
                    .onChange(of: rtmpUrl.serverStreamId) { _ in
                        rtmpUrl.serverUrl = serverUrls().first ?? ""
                    }
                    Picker("URL", selection: $rtmpUrl.serverUrl) {
                        ForEach(serverUrls(), id: \.self) {
                            Text($0)
                                .tag($0)
                        }
                    }
                    if !model.database.ingests.rtmpServer.enabled {
                        Text("⚠️ The RTMP server is not enabled")
                    }
                }
            } else if rtmpUrl.type == .custom {
                TextEditNavigationView(
                    title: String(localized: "URL"),
                    value: rtmpUrl.customUrl,
                    onChange: isValidNonEmpty,
                    onSubmit: {
                        rtmpUrl.customUrl = $0
                    }
                )
            }
        } header: {
            Text("RTMP")
        } footer: {
            Text("""
            Select \(String(localized: "Server")) if you want the GoPro camera to stream to \
            Moblin's RTMP server on this device. Select \(String(localized: "Custom")) to \
            make the GoPro camera stream to any destination.
            """)
        }
        .onAppear {
            let streams = model.database.ingests.rtmpServer.streams
            if !streams.isEmpty {
                if !streams.contains(where: { $0.id == rtmpUrl.serverStreamId }) {
                    rtmpUrl.serverStreamId = streams.first!.id
                }
                if !serverUrls().contains(where: { $0 == rtmpUrl.serverUrl }) {
                    rtmpUrl.serverUrl = serverUrls().first ?? ""
                }
            }
        }
    }
}

private struct GoProRtmpUrlSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var goPro: SettingsGoPro
    @ObservedObject var status: StatusOther
    @ObservedObject var rtmpUrl: SettingsGoProRtmpUrl
    @State var qrCode: UIImage?

    private func generate() {
        switch rtmpUrl.type {
        case .server:
            qrCode = GoPro.generateRtmpUrlQrCode(url: rtmpUrl.serverUrl)
        case .custom:
            qrCode = GoPro.generateRtmpUrlQrCode(url: rtmpUrl.customUrl)
        }
    }

    var body: some View {
        GeometryReader { metrics in
            Form {
                Section {
                    NameEditView(name: $rtmpUrl.name, existingNames: goPro.rtmpUrls)
                }
                GoProRtmpUrlSection(status: status, rtmpUrl: rtmpUrl)
                ShortcutSectionView {
                    RtmpServerSettingsView(rtmpServer: model.database.ingests.rtmpServer)
                }
                if let qrCode {
                    Section {
                        QrCodeImageView(image: qrCode, height: qrCodeHeight(metrics))
                    }
                }
            }
            .onChange(of: rtmpUrl.type) { _ in
                generate()
            }
            .onChange(of: rtmpUrl.serverUrl) { _ in
                generate()
            }
            .onChange(of: rtmpUrl.customUrl) { _ in
                generate()
            }
            .onAppear {
                generate()
            }
            .navigationTitle("RTMP URL")
        }
    }
}

private struct GoProRtmpUrlSettingsEntryView: View {
    @ObservedObject var goPro: SettingsGoPro
    let status: StatusOther
    @ObservedObject var rtmpUrl: SettingsGoProRtmpUrl

    var body: some View {
        NavigationLink {
            GoProRtmpUrlSettingsView(goPro: goPro, status: status, rtmpUrl: rtmpUrl)
        } label: {
            DraggableItemTextView(name: rtmpUrl.name)
        }
    }
}

private struct GoProCreateLaunchLiveStreamView: View {
    let goPro: SettingsGoPro
    @Binding var presenting: Bool
    let onCreate: (SettingsGoProLaunchLiveStream) -> Void
    @StateObject private var launchLiveStream = SettingsGoProLaunchLiveStream()
    @State private var existingNames: [String] = []
    @State private var name = ""

    private func create() {
        launchLiveStream.name = makeCreateName(
            name: name,
            baseName: SettingsGoProLaunchLiveStream.baseName,
            existingNames: goPro.launchLiveStream
        )
        presenting = false
        onCreate(launchLiveStream)
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsGoProLaunchLiveStream.baseName,
                                      existingNames: existingNames)
                GoProLaunchLiveStreamSection(launchLiveStream: launchLiveStream)
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(nameInUseError(name: name.trim(), existingNames: existingNames) != nil)
                }
            }
            .onAppear {
                existingNames = goPro.launchLiveStream.map(\.name)
            }
            .navigationTitle("Create launch live stream")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

private struct GoProLaunchLiveStream: View {
    @ObservedObject var goPro: SettingsGoPro
    @ObservedObject var goProState: GoProState
    @State private var presentingCreate = false

    private func deleteLaunchLiveStream(at offsets: IndexSet) {
        goPro.launchLiveStream.remove(atOffsets: offsets)
        if !goPro.launchLiveStream.contains(where: { $0.id == goPro.selectedLaunchLiveStream }) {
            goPro.selectedLaunchLiveStream = goPro.launchLiveStream.first?.id
            goProState.launchLiveStreamSelection = goPro.selectedLaunchLiveStream
        }
    }

    var body: some View {
        Section {
            List {
                ForEach(goPro.launchLiveStream) { launchLiveStream in
                    GoProLaunchLiveStreamSettingsEntryView(goPro: goPro, launchLiveStream: launchLiveStream)
                        .contextMenuDeleteButton {
                            if let offsets = makeOffsets(goPro.launchLiveStream, launchLiveStream.id) {
                                deleteLaunchLiveStream(at: offsets)
                            }
                        }
                }
                .onMove { froms, to in
                    goPro.launchLiveStream.move(fromOffsets: froms, toOffset: to)
                }
                .onDelete(perform: deleteLaunchLiveStream)
            }
            CreateButtonView {
                presentingCreate = true
            }
            .sheet(isPresented: $presentingCreate) {
                GoProCreateLaunchLiveStreamView(goPro: goPro,
                                                presenting: $presentingCreate)
                { launchLiveStream in
                    if goPro.launchLiveStream.isEmpty {
                        goPro.selectedLaunchLiveStream = launchLiveStream.id
                        goProState.launchLiveStreamSelection = goPro.selectedLaunchLiveStream
                    }
                    goPro.launchLiveStream.append(launchLiveStream)
                }
            }
        } header: {
            Text("Launch live streams")
        } footer: {
            SwipeLeftToDeleteHelpView(kind: String(localized: "an entry"))
        }
    }
}

private struct GoProCreateWifiCredentialsView: View {
    let goPro: SettingsGoPro
    @Binding var presenting: Bool
    let onCreate: (SettingsGoProWifiCredentials) -> Void
    @StateObject private var wifiCredentials = SettingsGoProWifiCredentials()
    @State private var existingNames: [String] = []
    @State private var name = ""

    private func create() {
        wifiCredentials.name = makeCreateName(
            name: name,
            baseName: SettingsGoProWifiCredentials.baseName,
            existingNames: goPro.wifiCredentials
        )
        presenting = false
        onCreate(wifiCredentials)
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsGoProWifiCredentials.baseName,
                                      existingNames: existingNames)
                GoProWifiCredentialsSection(wifiCredentials: wifiCredentials)
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(nameInUseError(name: name.trim(), existingNames: existingNames) != nil
                        || isValidNonEmpty(value: wifiCredentials.ssid) != nil)
                }
            }
            .onAppear {
                existingNames = goPro.wifiCredentials.map(\.name)
            }
            .navigationTitle("Create WiFi credentials")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

private struct GoProWifiCredentials: View {
    @ObservedObject var goPro: SettingsGoPro
    @ObservedObject var goProState: GoProState
    @State private var presentingCreate = false

    private func deleteWifiCredentials(at offsets: IndexSet) {
        goPro.wifiCredentials.remove(atOffsets: offsets)
        if !goPro.wifiCredentials.contains(where: { $0.id == goPro.selectedWifiCredentials }) {
            goPro.selectedWifiCredentials = goPro.wifiCredentials.first?.id
            goProState.wifiCredentialsSelection = goPro.selectedWifiCredentials
        }
    }

    var body: some View {
        Section {
            List {
                ForEach(goPro.wifiCredentials) { wifiCredentials in
                    GoProWifiCredentialsSettingsEntryView(goPro: goPro, wifiCredentials: wifiCredentials)
                        .contextMenuDeleteButton {
                            if let offsets = makeOffsets(goPro.wifiCredentials, wifiCredentials.id) {
                                deleteWifiCredentials(at: offsets)
                            }
                        }
                }
                .onMove { froms, to in
                    goPro.wifiCredentials.move(fromOffsets: froms, toOffset: to)
                }
                .onDelete(perform: deleteWifiCredentials)
            }
            CreateButtonView {
                presentingCreate = true
            }
            .sheet(isPresented: $presentingCreate) {
                GoProCreateWifiCredentialsView(goPro: goPro,
                                               presenting: $presentingCreate)
                { wifiCredentials in
                    if goPro.wifiCredentials.isEmpty {
                        goPro.selectedWifiCredentials = wifiCredentials.id
                        goProState.wifiCredentialsSelection = goPro.selectedWifiCredentials
                    }
                    goPro.wifiCredentials.append(wifiCredentials)
                }
            }
        } header: {
            Text("WiFi credentials")
        } footer: {
            SwipeLeftToDeleteHelpView(kind: String(localized: "an entry"))
        }
    }
}

private struct GoProCreateRtmpUrlView: View {
    let goPro: SettingsGoPro
    let status: StatusOther
    @Binding var presenting: Bool
    let onCreate: (SettingsGoProRtmpUrl) -> Void
    @StateObject private var rtmpUrl = SettingsGoProRtmpUrl()
    @State private var existingNames: [String] = []
    @State private var name = ""

    private func createDisabled() -> Bool {
        if nameInUseError(name: name.trim(), existingNames: existingNames) != nil {
            return true
        }
        switch rtmpUrl.type {
        case .server:
            return rtmpUrl.serverUrl.isEmpty
        case .custom:
            return isValidNonEmpty(value: rtmpUrl.customUrl) != nil
        }
    }

    private func create() {
        rtmpUrl.name = makeCreateName(
            name: name,
            baseName: SettingsGoProRtmpUrl.baseName,
            existingNames: goPro.rtmpUrls
        )
        presenting = false
        onCreate(rtmpUrl)
    }

    var body: some View {
        NavigationStack {
            Form {
                CreateNameSectionView(name: $name,
                                      baseName: SettingsGoProRtmpUrl.baseName,
                                      existingNames: existingNames)
                GoProRtmpUrlSection(status: status, rtmpUrl: rtmpUrl)
                Section {
                    TextButtonView("Create") {
                        create()
                    }
                    .disabled(createDisabled())
                }
            }
            .onAppear {
                existingNames = goPro.rtmpUrls.map(\.name)
            }
            .navigationTitle("Create RTMP URL")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

private struct GoProRtmpUrls: View {
    @ObservedObject var status: StatusOther
    @ObservedObject var goPro: SettingsGoPro
    @ObservedObject var goProState: GoProState
    @State private var presentingCreate = false

    private func deleteRtmpUrl(at offsets: IndexSet) {
        goPro.rtmpUrls.remove(atOffsets: offsets)
        if !goPro.rtmpUrls.contains(where: { $0.id == goPro.selectedRtmpUrl }) {
            goPro.selectedRtmpUrl = goPro.rtmpUrls.first?.id
            goProState.rtmpUrlSelection = goPro.selectedRtmpUrl
        }
    }

    var body: some View {
        Section {
            List {
                ForEach(goPro.rtmpUrls) { rtmpUrl in
                    GoProRtmpUrlSettingsEntryView(goPro: goPro, status: status, rtmpUrl: rtmpUrl)
                        .contextMenuDeleteButton {
                            if let offsets = makeOffsets(goPro.rtmpUrls, rtmpUrl.id) {
                                deleteRtmpUrl(at: offsets)
                            }
                        }
                }
                .onMove { froms, to in
                    goPro.rtmpUrls.move(fromOffsets: froms, toOffset: to)
                }
                .onDelete(perform: deleteRtmpUrl)
            }
            CreateButtonView {
                presentingCreate = true
            }
            .sheet(isPresented: $presentingCreate) {
                GoProCreateRtmpUrlView(goPro: goPro,
                                       status: status,
                                       presenting: $presentingCreate)
                { rtmpUrl in
                    if goPro.rtmpUrls.isEmpty {
                        goPro.selectedRtmpUrl = rtmpUrl.id
                        goProState.rtmpUrlSelection = goPro.selectedRtmpUrl
                    }
                    goPro.rtmpUrls.append(rtmpUrl)
                }
            }
        } header: {
            Text("RTMP URLs")
        } footer: {
            SwipeLeftToDeleteHelpView(kind: String(localized: "a URL"))
        }
    }
}

private struct GoProQrCodesSettingsView: View {
    @EnvironmentObject var model: Model

    var body: some View {
        Form {
            GoProLaunchLiveStream(goPro: model.database.goPro, goProState: model.goPro)
            GoProWifiCredentials(goPro: model.database.goPro, goProState: model.goPro)
            GoProRtmpUrls(status: model.statusOther, goPro: model.database.goPro, goProState: model.goPro)
        }
        .navigationTitle("QR codes")
    }
}

struct GoProSettingsView: View {
    @EnvironmentObject var model: Model

    var body: some View {
        Form {
            Section {
                IntegrationImageView(imageName: "GoPro", height: 180)
            }
            GoProBleDevicesSettingsSection(goPro: model.database.goPro)
            Section {
                NavigationLink {
                    GoProQrCodesSettingsView()
                } label: {
                    Text("QR codes")
                }
            }
        }
        .navigationTitle("GoPro")
    }
}
