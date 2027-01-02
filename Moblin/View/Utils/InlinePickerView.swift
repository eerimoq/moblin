import SwiftUI

struct InlinePickerItem: Identifiable {
    let id: String
    let text: String
}

private struct InlinePickerSectionView: View {
    var onChange: (String) -> Void
    var footers: [String]
    var items: [InlinePickerItem]
    @Binding var selectedId: String

    var body: some View {
        Section {
            Picker("", selection: $selectedId) {
                ForEach(items) { item in
                    Text(item.text)
                        .tag(item.id)
                }
                if !items.contains(where: { $0.id == selectedId }) {
                    Text("Unknown 😢")
                        .tag(selectedId)
                }
            }
            .onChange(of: selectedId) { item in
                onChange(item)
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } footer: {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(footers, id: \.self) { footer in
                    Text(footer)
                }
            }
        }
    }
}

struct InlinePickerView: View {
    @Environment(\.dismiss) var dismiss
    var title: LocalizedStringKey
    var onChange: (String) -> Void
    var footers: [String] = []
    var items: [InlinePickerItem]
    @State var selectedId: String

    var body: some View {
        Form {
            InlinePickerSectionView(
                onChange: {
                    onChange($0)
                    dismiss()
                },
                footers: footers,
                items: items,
                selectedId: $selectedId
            )
        }
        .navigationTitle(title)
    }
}

struct VideoSourcePickerView: View {
    let model: Model
    var title: LocalizedStringKey = "Video source"
    var onChange: (String) -> Void
    var footers: [String] = []
    var items: [InlinePickerItem]
    @State var selectedId: String

    var body: some View {
        Form {
            InlinePickerSectionView(
                onChange: onChange,
                footers: footers + (isPhone()
                    ? [String(localized: "iPhone does not support USB cameras.")]
                    : []),
                items: items,
                selectedId: $selectedId
            )
            if let screenCapture = model.getScreenCapture(idString: selectedId) {
                ScreenCaptureTargetView(model: model, screenCapture: screenCapture)
            }
            if let stream = model.getMobcamStream(idString: selectedId) {
                MobcamClientStreamDeviceView(model: model,
                                             mobcamClient: model.database.ingests.mobcamClient,
                                             stream: stream)
            }
            ShortcutSectionView {
                IngestsShortcutView(model: model)
                ScreenCapturesShortcutView(model: model)
            }
        }
        .navigationTitle(title)
    }
}
