import SwiftUI

struct DoinkIngestView: View {
    let ingest: DoinkApiIngest
    @Binding var url: String
    @State private var pings: [String: Int] = [:]

    private func label(region: DoinkApiRegion) -> String {
        if let ping = pings[region.region] {
            "\(region.label) · \(ping) ms"
        } else {
            region.label
        }
    }

    var body: some View {
        Picker("Region", selection: $url) {
            ForEach(ingest.regions, id: \.region) {
                Text(label(region: $0))
                    .tag($0.srtlaUrl)
            }
        }
        .onAppear {
            for region in ingest.regions {
                if let pingUrl = region.pingUrl, let pingUrl = URL(string: pingUrl) {
                    doinkPing(url: pingUrl) {
                        pings[region.region] = $0
                    }
                }
            }
        }
    }
}

private struct DoinkRegionView: View {
    let ingest: DoinkApiIngest?
    let loadError: String?
    @Binding var url: String

    var body: some View {
        if let ingest {
            DoinkIngestView(ingest: ingest, url: $url)
        } else {
            HStack {
                Text("Region")
                Spacer()
                if let loadError {
                    Text(loadError)
                } else {
                    ProgressView()
                }
            }
        }
    }
}

private let platforms = ["twitch", "kick", "custom"]

private func platformName(platform: String) -> String {
    switch platform {
    case "twitch":
        String(localized: "Twitch")
    case "kick":
        String(localized: "Kick")
    default:
        String(localized: "Custom")
    }
}

private struct DoinkTargetName: Named {
    let name: String
}

private struct DoinkCreateTargetView: View {
    let existingNames: [DoinkTargetName]
    @State var name: String
    @State var platform: String
    @State private var url = ""
    @State var key: String
    @Binding var presenting: Bool
    let create: (String, String, String, String) -> Void

    private func createDisabled() -> Bool {
        key.isEmpty || (platform == "custom" && url.isEmpty)
    }

    var body: some View {
        Form {
            Section {
                NameEditView(name: $name, existingNames: existingNames)
            }
            Section {
                Picker("Platform", selection: $platform) {
                    ForEach(platforms, id: \.self) {
                        Text(platformName(platform: $0))
                    }
                }
                if platform == "custom" {
                    NavigationLink {
                        UrlSettingsView(disabled: false,
                                        url: $url,
                                        value: url,
                                        placeholder: "rtmp://foobar.org:3321/app",
                                        allowedSchemes: ["rtmp", "rtmps"],
                                        examples: [("RTMP server", "rtmp://foobar.org:3321/app")],
                                        onSubmitted: {})
                    } label: {
                        TextItemLocalizedView(name: "URL", value: url, sensitive: true)
                    }
                }
                TextEditNavigationView(title: String(localized: "Stream key"),
                                       value: key,
                                       onSubmit: { key = $0 },
                                       sensitive: true)
            }
            Section {
                CreateButtonView {
                    create(name, platform, url, key)
                    presenting = false
                }
                .disabled(createDisabled())
            }
        }
        .navigationTitle("Create destination wizard")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            CloseToolbar(presenting: $presenting)
        }
    }
}

struct DoinkTargetsView: View {
    let api: DoinkApi
    @Binding var info: DoinkApiSettings?
    var platform = "twitch"
    var key = ""
    let onComplete: (DoinkApiResult<DoinkApiOk>) -> Void
    @State private var presentingCreate = false

    var body: some View {
        let targets = info?.targets ?? []
        let enabledLimit = info?.enabledTargetLimit ?? 0
        let enabledLimitReached = targets.filter { $0.enabled != 0 }.count >= enabledLimit
        let existingNames = targets.map {
            DoinkTargetName(name: $0.name ?? platformName(platform: $0.platform))
        }
        Section {
            List {
                ForEach(targets, id: \.target_id) { target in
                    Toggle(isOn: Binding(get: {
                        target.enabled != 0
                    }, set: { enabled in
                        if let index = targets.firstIndex(where: { $0.target_id == target.target_id }) {
                            info?.targets[index].enabled = enabled ? 1 : 0
                        }
                        api.setTargetEnabled(
                            targetId: target.target_id,
                            enabled: enabled,
                            onComplete: onComplete
                        )
                    })) {
                        VStack(alignment: .leading) {
                            Text(target.name ?? platformName(platform: target.platform))
                            Text(target.rtmp_url)
                                .font(.footnote)
                                .foregroundStyle(.gray)
                        }
                    }
                    .disabled(target.enabled == 0 && enabledLimitReached)
                }
                .onDelete { offsets in
                    info?.targets.remove(atOffsets: offsets)
                    for offset in offsets {
                        api.deleteTarget(targetId: targets[offset].target_id, onComplete: onComplete)
                    }
                }
            }
            if targets.count < info?.targetLimit ?? 0 {
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    NavigationStack {
                        DoinkCreateTargetView(
                            existingNames: existingNames,
                            name: makeUniqueName(
                                name: SettingsStreamMultiStreamingDestination.baseName,
                                existingNames: existingNames
                            ),
                            platform: platform,
                            key: key,
                            presenting: $presentingCreate
                        ) { name, platform, url, key in
                            api.addTarget(
                                name: name,
                                platform: platform,
                                url: url,
                                key: key,
                                onComplete: onComplete
                            )
                        }
                    }
                }
            }
        } header: {
            Text("Multi streaming")
        } footer: {
            VStack(alignment: .leading) {
                if info != nil {
                    Text("Up to \(enabledLimit) destinations can be enabled at the same time.")
                }
                SwipeLeftToDeleteHelpView(kind: String(localized: "a destination"))
            }
        }
    }
}

private let fallbackMinutes = [1, 2, 3, 5, 10, 15, 20, 30]

struct DoinkEndStreamView: View {
    let model: Model
    let api: DoinkApi
    @State private var presentingEndStream = false

    var body: some View {
        Section {
            TextButtonView("End stream") {
                presentingEndStream = true
            }
            .confirmationDialog("", isPresented: $presentingEndStream) {
                Button("End stream", role: .destructive) {
                    api.endStream {
                        switch $0 {
                        case .success:
                            model.makeToast(title: String(localized: "Ended"))
                        case .authError:
                            model.makeErrorToast(title: String(localized: "Failed to update doink.tv"))
                        case let .error(message):
                            model.makeErrorToast(
                                title: message ?? String(localized: "Failed to update doink.tv")
                            )
                        }
                    }
                }
            }
        } footer: {
            Text("Ends the doink.tv fallback.")
        }
    }
}

struct DoinkStreamSettingsView: View {
    let model: Model
    @ObservedObject var stream: SettingsStream
    let api: DoinkApi
    @Binding var info: DoinkApiSettings?
    let ingest: DoinkApiIngest?
    @Binding var url: String
    let loadError: String?
    let reload: () -> Void
    let logout: () -> Void
    @State private var presentingRotateStreamKey = false

    private func handle<T>(result: DoinkApiResult<T>, onSuccess: (T) -> Void = { _ in }) {
        switch result {
        case let .success(value):
            onSuccess(value)
        case .authError:
            logout()
        case let .error(message):
            model.makeErrorToast(title: message ?? String(localized: "Failed to update doink.tv"))
            reload()
        }
    }

    private func update(change: (inout DoinkApiSettings) -> Void) {
        guard var info else {
            return
        }
        change(&info)
        self.info = info
        api.updateStream(settings: info) {
            handle(result: $0) { _ in
                reload()
            }
        }
    }

    private func rotateStreamKey() {
        api.rotateStreamKey {
            handle(result: $0) {
                if let streamKey = doinkStreamKey(url: stream.url) {
                    stream.url = stream.url.replacingOccurrences(of: streamKey, with: $0.streamKey)
                    model.reloadStreamIfEnabled(stream: stream)
                }
                reload()
            }
        }
    }

    var body: some View {
        Section {
            if let info {
                TextEditNavigationView(
                    title: String(localized: "Title"),
                    value: info.title,
                    onSubmit: { title in
                        update { $0.title = title }
                    }
                )
            } else {
                HStack {
                    Text("Title")
                    Spacer()
                    if let loadError {
                        Text(loadError)
                    } else {
                        ProgressView()
                    }
                }
            }
        } header: {
            Text("Stream")
        }
        Section {
            DoinkRegionView(ingest: ingest, loadError: loadError, url: $url)
                .disabled(model.isLive || model.isRecording)
            TextButtonView("Rotate stream key") {
                presentingRotateStreamKey = true
            }
            .disabled(model.isLive || model.isRecording)
            .confirmationDialog("", isPresented: $presentingRotateStreamKey) {
                Button("Rotate stream key", role: .destructive) {
                    rotateStreamKey()
                }
            }
        } header: {
            Text("SRT")
        }
        Section {
            Toggle("Enabled", isOn: Binding(get: {
                info?.fallbackEnabled ?? false
            }, set: { enabled in
                update { $0.fallbackEnabled = enabled }
            }))
            Picker("Duration", selection: Binding(get: {
                info?.fallbackMinutes ?? fallbackMinutes[0]
            }, set: { minutes in
                update { $0.fallbackMinutes = minutes }
            })) {
                ForEach(
                    Set(fallbackMinutes + [info?.fallbackMinutes ?? fallbackMinutes[0]]).sorted(),
                    id: \.self
                ) {
                    Text("\($0) min")
                }
            }
        } header: {
            Text("Fallback")
        } footer: {
            Text("Keeps your stream online for this long when you disconnect.")
        }
        .disabled(info == nil)
        if info?.fallbackEnabled == true {
            DoinkEndStreamView(model: model, api: api)
        }
        DoinkTargetsView(api: api, info: $info) {
            handle(result: $0) { _ in
                reload()
            }
        }
    }
}

struct StreamDoinkSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var stream: SettingsStream
    @State private var ingest: DoinkApiIngest?
    @State private var info: DoinkApiSettings?
    @State private var loadError: String?
    @State private var urlToConfirm: String?
    @State private var presentingOverwriteConfirm = false

    private func loggedIn() -> Bool {
        !stream.doinkAccessToken.isEmpty
    }

    private func onLoggedIn() {
        loadIngest(overwriteUrl: true)
    }

    private func logout() {
        model.doinkLogout(stream: stream)
        loadIngest()
    }

    private func loadIngest(overwriteUrl: Bool = false) {
        loadError = nil
        guard loggedIn() else {
            ingest = nil
            info = nil
            return
        }
        DoinkApi(accessToken: stream.doinkAccessToken).getStream {
            switch $0 {
            case let .success(doinkStream):
                ingest = doinkStream.ingest
                info = doinkStream.settings
                stream.doinkChannelName = doinkStream.ingest.handle
                if overwriteUrl, !doinkStream.ingest.regions.contains(where: { $0.srtlaUrl == stream.url }) {
                    setUrl(url: doinkStream.ingest.srtlaUrl)
                }
            case .authError:
                logout()
            case .error:
                loadError = String(localized: "Failed to load")
            }
        }
    }

    private func setUrl(url: String) {
        urlToConfirm = url
        presentingOverwriteConfirm = true
    }

    private func urlBinding() -> Binding<String> {
        Binding(get: {
            stream.url
        }, set: {
            setUrl(url: $0)
        })
    }

    private func applyUrl(url: String) {
        stream.url = url
        model.reloadStreamIfEnabled(stream: stream)
    }

    var body: some View {
        Form {
            Section {
                if loggedIn() {
                    TextButtonView("Logout") {
                        logout()
                    }
                } else if #available(iOS 17.4, *) {
                    TextButtonView("Login") {
                        model.doinkLogin(stream: stream, onComplete: onLoggedIn)
                    }
                    .disabled(model.isLive || model.isRecording)
                } else {
                    Text("Requires iOS 17.4 or later.")
                }
            }
            if loggedIn() {
                DoinkStreamSettingsView(model: model,
                                        stream: stream,
                                        api: DoinkApi(accessToken: stream.doinkAccessToken),
                                        info: $info,
                                        ingest: ingest,
                                        url: urlBinding(),
                                        loadError: loadError,
                                        reload: { loadIngest() },
                                        logout: logout)
            }
        }
        .navigationTitle(String("doink.tv"))
        .alert(
            "Overwrite Settings → Streams → \(stream.name) → URL?",
            isPresented: $presentingOverwriteConfirm
        ) {
            Button("Yes", role: .destructive) {
                if let urlToConfirm {
                    applyUrl(url: urlToConfirm)
                }
            }
            Button("No", role: .cancel) {}
        }
        .onAppear {
            loadIngest()
        }
    }
}
