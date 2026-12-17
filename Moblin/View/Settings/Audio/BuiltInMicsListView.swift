import SwiftUI

private struct BuiltInMicItemView: View {
    let model: Model
    @ObservedObject var mic: SettingsMicsMic
    let priority: Int

    var body: some View {
        HStack {
            DraggableItemPrefixView()
            Text(String(priority))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(minWidth: 20, alignment: .trailing)
            VStack(alignment: .leading) {
                Text(mic.name)
                    .lineLimit(1)
                    .foregroundStyle(mic.connected ? .primary : .secondary)
                if !mic.connected {
                    Text("Disconnected")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if mic.connected, priority > 1 {
                Button("Use") {
                    model.moveAudioMixerBuiltInMicToTop(mic: mic)
                }
                .buttonStyle(.borderless)
            }
        }
    }
}

private struct BuiltInMicsListView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics

    var body: some View {
        let builtInMics = makeAudioMixerBuiltInMics(mics: mics.mics)
        ForEach(Array(builtInMics.enumerated()), id: \.element.id) { index, mic in
            BuiltInMicItemView(model: model, mic: mic, priority: index + 1)
                .deleteDisabled(mic.connected)
                .contextMenuDeleteButton(disabled: mic.connected) {
                    mics.mics.removeAll { $0.id == mic.id }
                }
        }
        .onDelete { offsets in
            let ids = offsets.map { builtInMics[$0].id }
            mics.mics.removeAll { ids.contains($0.id) }
        }
        .onMove { froms, to in
            model.moveAudioMixerBuiltInMics(fromOffsets: froms, toOffset: to)
        }
    }
}

struct BuiltInMicsView: View {
    let model: Model
    let mics: SettingsMics

    var body: some View {
        Section {
            BuiltInMicsListView(model: model, mics: mics)
        } header: {
            Text("Mic priority, all scenes")
        } footer: {
            Text("""
            Only one of these mics can be used at a time. The highest priority connected mic \
            is used, unless a scene overrides it.
            """)
        }
    }
}
