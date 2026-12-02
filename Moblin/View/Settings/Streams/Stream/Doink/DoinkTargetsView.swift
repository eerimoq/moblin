import SwiftUI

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

private struct DoinkAddTargetView: View {
    @State private var name = ""
    @State var platform: String
    @State private var url = ""
    @State var key: String
    let add: (String, String, String, String) -> Void
    @Environment(\.dismiss) var dismiss

    private func addDisabled() -> Bool {
        key.trim().isEmpty || (platform == "custom" && url.trim().isEmpty)
    }

    var body: some View {
        Form {
            Section {
                TextEditNavigationView(title: String(localized: "Name"),
                                       value: name,
                                       onSubmit: { name = $0 },
                                       placeholder: String(localized: "Optional"))
                Picker("Platform", selection: $platform) {
                    ForEach(platforms, id: \.self) {
                        Text(platformName(platform: $0))
                    }
                }
                if platform == "custom" {
                    TextEditNavigationView(title: String(localized: "URL"),
                                           value: url,
                                           onSubmit: { url = $0 },
                                           placeholder: "rtmp://foobar.org:3321/app")
                }
                TextEditNavigationView(title: String(localized: "Stream key"),
                                       value: key,
                                       onSubmit: { key = $0 },
                                       sensitive: true)
            }
            Section {
                TextButtonView("Add") {
                    add(name.trim(), platform, url.trim(), key.trim())
                    dismiss()
                }
                .disabled(addDisabled())
            }
        }
        .navigationTitle("Add destination")
    }
}

struct DoinkTargetsView: View {
    let api: DoinkApi
    @Binding var info: DoinkApiSettings?
    var platform = "twitch"
    var key = ""
    let onComplete: (DoinkApiResult<DoinkApiOk>) -> Void

    var body: some View {
        let targets = info?.targets ?? []
        let enabledLimit = info?.enabledTargetLimit ?? 0
        let enabledLimitReached = targets.filter { $0.enabled != 0 }.count >= enabledLimit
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
                NavigationLink {
                    DoinkAddTargetView(platform: platform, key: key) { name, platform, url, key in
                        api.addTarget(
                            name: name,
                            platform: platform,
                            url: url,
                            key: key,
                            onComplete: onComplete
                        )
                    }
                } label: {
                    Text("Add destination")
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
