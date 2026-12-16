import SwiftUI

private struct BuiltInMicItemView: View {
    let model: Model
    @ObservedObject var mic: SettingsMicsMic
    let selected: Bool

    var body: some View {
        HStack {
            DraggableItemPrefixView()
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
                model.moveAudioMixerBuiltInMicToTop(mic: mic)
            }
        }
    }
}

struct BuiltInMicsListView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics

    var body: some View {
        let selectedMic = makeAudioMixerBuiltInMic(mics: mics.mics)
        ForEach(makeAudioMixerBuiltInMics(mics: mics.mics)) { mic in
            BuiltInMicItemView(model: model, mic: mic, selected: mic == selectedMic)
                .deleteDisabled(mic.connected)
                .contextMenuDeleteButton(disabled: mic.connected) {
                    mics.mics.removeAll { $0.id == mic.id }
                }
        }
        .onDelete { offsets in
            let builtInMics = makeAudioMixerBuiltInMics(mics: mics.mics)
            let ids = offsets.map { builtInMics[$0].id }
            mics.mics.removeAll { ids.contains($0.id) }
        }
        .onMove { froms, to in
            model.moveAudioMixerBuiltInMics(fromOffsets: froms, toOffset: to)
        }
    }
}

private struct BuiltInMicsHelpView: View {
    var body: some View {
        Text("Highest priority mic at the top of the list. Tap a mic to move it to the top.")
        Text("")
        Text("""
        The highest priority connected mic is used in all scenes, except in scenes with mic override \
        enabled. They only use the selected mic, even if it is not connected.
        """)
    }
}

struct BuiltInMicSettingsView: View {
    let model: Model
    let mics: SettingsMics

    var body: some View {
        Form {
            Section {
                List {
                    BuiltInMicsListView(model: model, mics: mics)
                }
            } footer: {
                VStack(alignment: .leading) {
                    BuiltInMicsHelpView()
                    Text("")
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a mic"))
                }
            }
        }
        .navigationTitle("Built-in mics")
    }
}
