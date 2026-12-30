import SwiftUI

private struct MediaShareModeWarningView: View {
    @ObservedObject var browser: SettingsWidgetBrowser

    var body: some View {
        if browser.mode != .audioAndVideoOnly || browser.localOnly {
            Text("⚠️ Configure the browser widget as audio and video only, with local only off.")
        }
    }
}

private struct LoginButtonView: View {
    let logo: String
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack {
                Image(logo)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 25)
                Text(title)
            }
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
                HStack(spacing: 12) {
                    Image("MoblinCloudLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 60)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Moblin Cloud")
                            .font(.headline)
                        Text("Let viewers interact with your stream from your own page.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                if moblinCloud.key.isEmpty {
                    LoginButtonView(logo: "TwitchLogo", title: "Twitch") {
                        model.moblinCloudLogin(platform: .twitch)
                    }
                    LoginButtonView(logo: "KickLogo", title: "Kick") {
                        model.moblinCloudLogin(platform: .kick)
                    }
                    LoginButtonView(logo: "GoogleLogo", title: "Google") {
                        model.moblinCloudLogin(platform: .google)
                    }
                } else {
                    TextButtonView("Logout") {
                        model.moblinCloudLogout()
                    }
                }
            } header: {
                if moblinCloud.key.isEmpty {
                    Text("Login")
                }
            } footer: {
                if moblinCloud.key.isEmpty {
                    Text("Login with the account you use at [cloud.moblin.app](https://cloud.moblin.app).")
                }
            }
            if !moblinCloud.key.isEmpty {
                Section {
                    Toggle("Enabled", isOn: $moblinCloud.enabled)
                        .onChange(of: moblinCloud.enabled) { _ in
                            model.reloadMoblinCloud()
                        }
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
                    } header: {
                        Text("Travels")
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
                } header: {
                    Text("Widgets")
                } footer: {
                    Text("""
                    Viewers can only spin the wheel or request videos while a widget is picked. \
                    Create widgets in Settings → Scenes and add them to your scenes.
                    """)
                }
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
                .id(moblinCloud.url)
                if moblinCloud.url != moblinCloudApiUrl {
                    TextButtonView("Reset") {
                        moblinCloud.url = moblinCloudApiUrl
                        model.reloadMoblinCloud()
                    }
                }
            } footer: {
                Text("Moblin Cloud API server.")
            }
            Section {
                Link(destination: URL(string: "https://moblin.app/docs/#guides/moblin-cloud")!) {
                    Label("Read the guide", systemImage: "book")
                }
            }
        }
        .navigationTitle("Moblin Cloud")
        .onAppear {
            model.moblinCloudLoadPlaces()
        }
    }
}
