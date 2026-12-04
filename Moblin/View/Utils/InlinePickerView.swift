import SwiftUI

struct InlinePickerItem: Identifiable {
    let id: String
    let text: String
}

private struct InlinePickerSectionView: View {
    @Environment(\.dismiss) var dismiss
    var onChange: (String) -> Void
    var footers: [String]
    var items: [InlinePickerItem]
    @State var selectedId: String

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
                dismiss()
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } footer: {
            VStack(alignment: .leading) {
                ForEach(footers, id: \.self) { footer in
                    Text(footer)
                }
            }
        }
    }
}

struct InlinePickerView: View {
    var title: LocalizedStringKey
    var onChange: (String) -> Void
    var footers: [String] = []
    var items: [InlinePickerItem]
    let selectedId: String

    var body: some View {
        Form {
            InlinePickerSectionView(
                onChange: onChange,
                footers: footers,
                items: items,
                selectedId: selectedId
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
    let selectedId: String

    var body: some View {
        Form {
            InlinePickerSectionView(
                onChange: onChange,
                footers: footers,
                items: items,
                selectedId: selectedId
            )
            ShortcutSectionView {
                IngestsShortcutView(model: model)
            }
        }
        .navigationTitle(title)
    }
}
