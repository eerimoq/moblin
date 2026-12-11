import SwiftUI

private struct AudioMixerBuiltInMicView: View {
    let model: Model
    @ObservedObject var mic: SettingsMicsMic
    let selected: Bool

    var body: some View {
        HStack {
            Image(systemName: mic.connected ? "cable.connector" : "cable.connector.slash")
            Text(mic.name)
                .lineLimit(1)
            Spacer()
            Image(systemName: "checkmark")
                .foregroundStyle(selected ? .blue : .clear)
                .bold()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if mic.connected {
                model.setAudioMixerBuiltInMic(id: mic.id)
            }
        }
    }
}

private struct AudioMixerMicView: View {
    let model: Model
    @ObservedObject var mic: SettingsMicsMic

    var body: some View {
        HStack {
            Image(systemName: mic.connected ? "cable.connector" : "cable.connector.slash")
            Text(mic.name)
                .lineLimit(1)
            Spacer()
            Image(systemName: "checkmark")
                .foregroundStyle(mic.mixed ? .blue : .clear)
                .bold()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            model.setMicMixed(mic: mic, mixed: !mic.mixed)
        }
    }
}

struct QuickButtonMicMixerView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics

    var body: some View {
        let builtInMic = model.getAudioMixerBuiltInMic()
        Form {
            Section {
                Toggle("Built-in mic", isOn: Binding(get: {
                    mics.mixerBuiltInMicMixed
                }, set: {
                    model.setAudioMixerBuiltInMicMixed(mixed: $0)
                }))
                List {
                    ForEach(makeAudioMixerBuiltInMics(mics: mics.mics)) { mic in
                        AudioMixerBuiltInMicView(model: model, mic: mic, selected: mic == builtInMic)
                            .deleteDisabled(mic == builtInMic)
                            .contextMenuDeleteButton(disabled: mic == builtInMic) {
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
                SwipeLeftToDeleteHelpView(kind: String(localized: "a mic"))
            }
            Section {
                ForEach(mics.mics.filter { !$0.isAudioSession() }) { mic in
                    AudioMixerMicView(model: model, mic: mic)
                }
            } footer: {
                Text("A mic that is not connected is mixed when it connects.")
            }
        }
        .navigationTitle("Mic")
    }
}
