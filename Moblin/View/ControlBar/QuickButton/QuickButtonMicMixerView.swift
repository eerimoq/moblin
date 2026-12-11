import SwiftUI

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

    private func iosMicId() -> Binding<String> {
        Binding(get: {
            model.getAudioMixerIosMic()?.id ?? ""
        }, set: {
            model.setAudioMixerIosMic(id: $0)
        })
    }

    var body: some View {
        Form {
            Section {
                Toggle("iOS mic", isOn: Binding(get: {
                    mics.mixerIosMicMixed
                }, set: {
                    model.setAudioMixerIosMicMixed(mixed: $0)
                }))
                Picker("Mic", selection: iosMicId()) {
                    ForEach(makeAudioMixerIosMics(mics: mics.mics)) { mic in
                        Text(mic.name)
                            .tag(mic.id)
                    }
                }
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
