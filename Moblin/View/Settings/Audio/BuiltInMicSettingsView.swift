import SwiftUI

struct SelectedMicView: View {
    let selected: Bool

    var body: some View {
        Image(systemName: "checkmark")
            .foregroundStyle(selected ? .blue : .clear)
            .bold()
    }
}

struct BuiltInMicItemView: View {
    @ObservedObject var mic: SettingsMicsMic
    let selected: Bool

    var body: some View {
        HStack {
            Image(systemName: mic.connected ? "cable.connector" : "cable.connector.slash")
            Text(mic.name)
                .lineLimit(1)
            Spacer()
            SelectedMicView(selected: selected)
        }
        .contentShape(Rectangle())
    }
}

struct BuiltInMicSettingsView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(makeAudioMixerBuiltInMics(mics: mics.mics)) { mic in
                        BuiltInMicItemView(mic: mic, selected: mic.id == mics.mixerBuiltInMicId)
                            .onTapGesture {
                                if mic.connected {
                                    model.setAudioMixerDefaultBuiltInMic(id: mic.id)
                                }
                            }
                            .deleteDisabled(mic.id == mics.mixerBuiltInMicId)
                            .contextMenuDeleteButton(disabled: mic.id == mics.mixerBuiltInMicId) {
                                mics.mics.removeAll { $0.id == mic.id }
                            }
                    }
                    .onDelete { offsets in
                        let builtInMics = makeAudioMixerBuiltInMics(mics: mics.mics)
                        let ids = offsets.map { builtInMics[$0].id }
                        mics.mics.removeAll { ids.contains($0.id) }
                    }
                }
            } footer: {
                VStack(alignment: .leading) {
                    Text("Used in all scenes that do not select another built-in mic.")
                    Text("")
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a mic"))
                }
            }
        }
        .navigationTitle("Default built-in mic")
    }
}
