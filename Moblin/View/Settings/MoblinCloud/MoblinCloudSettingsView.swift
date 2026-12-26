import SwiftUI

private struct MediaShareModeWarningView: View {
    @ObservedObject var browser: SettingsWidgetBrowser

    var body: some View {
        if browser.mode != .audioAndVideoOnly || browser.localOnly {
            Text("⚠️ Configure the browser widget as audio and video only, with local only off.")
        }
    }
}

struct MoblinCloudSettingsView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var moblinCloud: SettingsMoblinCloud

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    Image("MoblinCloudLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 110)
                    Text("Moblin Cloud")
                        .font(.title2)
                        .bold()
                    Text("Let viewers interact with your stream from your own page.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            Section {
                Label {
                    Text("Sign in at [cloud.moblin.app](https://cloud.moblin.app) and set up your page.")
                } icon: {
                    Image(systemName: "1.circle.fill")
                }
                Label {
                    Text(
                        "Scan the QR code in the dashboard's Moblin section, or paste your Moblin Cloud key below."
                    )
                } icon: {
                    Image(systemName: "2.circle.fill")
                }
                Label {
                    Text(
                        "Pick the alerts widget that shows messages and the wheel of luck widget that viewers spin."
                    )
                } icon: {
                    Image(systemName: "3.circle.fill")
                }
            } header: {
                Text("Get started")
            }
            Section {
                Link(destination: URL(string: "https://moblin.app/docs/#guides/moblin-cloud")!) {
                    Label("Read the guide", systemImage: "book")
                }
            }
            Section {
                Toggle("Enabled", isOn: $moblinCloud.enabled)
                    .onChange(of: moblinCloud.enabled) { _ in
                        model.reloadMoblinCloud()
                    }
                TextEditNavigationView(
                    title: String(localized: "Moblin Cloud key"),
                    value: moblinCloud.key,
                    onSubmit: {
                        moblinCloud.key = $0
                        model.reloadMoblinCloud()
                    },
                    sensitive: true
                )
            } footer: {
                Text("Keep the Moblin Cloud key to yourself.")
            }
            if moblinCloud.enabled {
                Section {
                    QuickButtonLivePlaceView(model: model, places: model.moblinCloudPlaces)
                    Toggle("Add a place when going live", isOn: $moblinCloud.addPlaceWhenGoingLive)
                    if moblinCloud.addPlaceWhenGoingLive {
                        MoblinCloudPlaceLocationView(
                            model: model,
                            location: database.location,
                            text: "⚠️ Enable Location to add a place when going live."
                        )
                    }
                } footer: {
                    Text("""
                    Puts the place you are at on your public map when you go live, unless your \
                    current place is within 25 km. Needs location, and never adds a place in a \
                    privacy region.
                    """)
                }
            }
            Section {
                Picker("Message", selection: $moblinCloud.alertsWidgetId) {
                    Text("-- None --")
                        .tag(nil as UUID?)
                    ForEach(database.widgets.filter { $0.type == .alerts }) {
                        Text($0.name)
                            .tag($0.id as UUID?)
                    }
                }
            } footer: {
                Text("""
                Alerts widget that shows messages on stream. Messages always show in chat. \
                Create one in Settings → Scenes and add it to the scenes you stream with.
                """)
            }
            Section {
                Picker("Wheel of luck", selection: $moblinCloud.wheelOfLuckWidgetId) {
                    Text("-- None --")
                        .tag(nil as UUID?)
                    ForEach(database.widgets.filter { $0.type == .wheelOfLuck }) {
                        Text($0.name)
                            .tag($0.id as UUID?)
                    }
                }
                .onChange(of: moblinCloud.wheelOfLuckWidgetId) { _ in
                    model.moblinCloudSendWheelOfLuck()
                }
            } footer: {
                Text("""
                Wheel of luck widget that viewers spin. Viewers can only spin while one is picked. \
                Create one in Settings → Scenes and add it to the scenes you stream with.
                """)
            }
            Section {
                Picker("Media share", selection: $moblinCloud.mediaWidgetId) {
                    Text("-- None --")
                        .tag(nil as UUID?)
                    ForEach(database.widgets.filter { $0.type == .browser }) {
                        Text($0.name)
                            .tag($0.id as UUID?)
                    }
                }
                .onChange(of: moblinCloud.mediaWidgetId) { _ in
                    model.moblinCloudMediaShareWidgetUpdated()
                }
                if let id = moblinCloud.mediaWidgetId, let widget = database.findWidget(id: id) {
                    MediaShareModeWarningView(browser: widget.browser)
                }
            } footer: {
                Text("""
                Browser widget that plays the YouTube videos and Twitch clips viewers \
                request, instead of its own page. Viewers can only request them while one is picked. \
                Sign in to YouTube in Moblin's browser to play videos with your account. Create one \
                in Settings → Scenes and add it to the scenes you stream with.
                """)
            }
            Section {
                TextEditNavigationView(
                    title: String(localized: "URL"),
                    value: moblinCloud.url,
                    onChange: isValidHttpUrl,
                    onSubmit: {
                        moblinCloud.url = $0
                        model.reloadMoblinCloud()
                    }
                )
            } footer: {
                Text("Moblin Cloud API server. Default is \(moblinCloudApiUrl).")
            }
        }
        .navigationTitle("Moblin Cloud")
        .onAppear {
            model.moblinCloudLoadPlaces()
        }
    }
}
