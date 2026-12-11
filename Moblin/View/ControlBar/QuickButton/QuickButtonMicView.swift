import Foundation
import SwiftUI

private struct QuickButtonMicMicView: View {
    let model: Model
    @ObservedObject var mic: SettingsMicsMic
    @ObservedObject var modelMic: Mic

    var body: some View {
        HStack {
            DraggableItemPrefixView()
            Image(systemName: mic.connected ? "cable.connector" : "cable.connector.slash")
            Text(mic.name)
                .lineLimit(1)
            Spacer()
            Image(systemName: "checkmark")
                .foregroundStyle(mic == modelMic.current ? .blue : .clear)
                .bold()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if mic.connected {
                model.manualSelectMicById(id: mic.id)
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

private struct AudioMixerMicsView: View {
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

struct QuickButtonMicView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics
    @ObservedObject var modelMic: Mic

    var body: some View {
        if model.database.debug.audioMixer {
            AudioMixerMicsView(model: model, mics: mics)
        } else {
            QuickButtonMicListView(model: model, mics: mics, modelMic: modelMic)
        }
    }
}

private struct QuickButtonMicListView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics
    @ObservedObject var modelMic: Mic

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(mics.mics) { mic in
                        QuickButtonMicMicView(model: model, mic: mic, modelMic: modelMic)
                            .deleteDisabled(mic == modelMic.current)
                            .contextMenuDeleteButton(disabled: mic == modelMic.current) {
                                mics.mics.removeAll { $0.id == mic.id }
                            }
                    }
                    .onDelete { offsets in
                        mics.mics.remove(atOffsets: offsets)
                    }
                    .onMove { froms, to in
                        mics.mics.move(fromOffsets: froms, toOffset: to)
                    }
                }
            } footer: {
                VStack(alignment: .leading) {
                    Text("Highest priority mic at the top of the list.")
                    Text("")
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a mic"))
                }
            }
            if false {
                Section {
                    Toggle("Auto switch", isOn: $mics.autoSwitch)
                } footer: {
                    Text("Automatically switch to highest priority mic when plugged in.")
                }
            }
        }
        .navigationTitle("Mic")
    }
}
