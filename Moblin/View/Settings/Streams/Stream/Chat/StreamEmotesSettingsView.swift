import SwiftUI

struct StreamEmotesSettingsView: View {
    @EnvironmentObject var model: Model
    let stream: SettingsStream

    @State private var options = ChatterinoOptions()

    private func option(_ key: WritableKeyPath<ChatterinoOptions, Bool>) -> Binding<Bool> {
        Binding(get: { options[keyPath: key] }, set: { value in
            options[keyPath: key] = value
            stream.chat.chatterinoPlus = options
            if stream.enabled {
                model.updateChatterinoPlus()
            }
        })
    }

    var body: some View {
        Form {
            Section {
                Toggle("BTTV", isOn: Binding(get: {
                    stream.chat.bttvEmotes
                }, set: { value in
                    stream.chat.bttvEmotes = value
                    if stream.enabled {
                        model.bttvEmotesEnabledUpdated()
                    }
                }))
                Toggle("FFZ", isOn: Binding(get: {
                    stream.chat.ffzEmotes
                }, set: { value in
                    stream.chat.ffzEmotes = value
                    if stream.enabled {
                        model.ffzEmotesEnabledUpdated()
                    }
                }))
                Toggle("7TV", isOn: Binding(get: {
                    stream.chat.seventvEmotes
                }, set: { value in
                    stream.chat.seventvEmotes = value
                    if stream.enabled {
                        model.seventvEmotesEnabledUpdated()
                    }
                }))
            }
            Section {
                Toggle("Chatterino+", isOn: option(\.enabled))
                if options.enabled {
                    Toggle("Badges", isOn: option(\.badges))
                    Toggle("Username paints", isOn: option(\.paints))
                    Toggle("Emote effects", isOn: option(\.effects))
                    Toggle("Chatterino+ animations", isOn: option(\.animations))
                }
            }
        }
        .onAppear { options = stream.chat.chatterinoPlus ?? ChatterinoOptions() }
        .navigationTitle("Emotes")
    }
}
