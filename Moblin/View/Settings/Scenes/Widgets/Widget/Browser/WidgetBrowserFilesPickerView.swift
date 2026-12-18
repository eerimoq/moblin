import SwiftUI

private struct PickerView: UIViewControllerRepresentable {
    @EnvironmentObject var model: Model

    func makeUIViewController(context _: Context) -> UIDocumentPickerViewController {
        let documentPicker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.html, .zip],
            asCopy: true
        )
        documentPicker.delegate = model
        return documentPicker
    }

    func updateUIViewController(_: UIDocumentPickerViewController, context _: Context) {}
}

struct WidgetBrowserFilesPickerView: View {
    let model: Model
    @ObservedObject var browser: SettingsWidgetBrowser
    var onSelected: (() -> Void)?
    @State private var showPicker = false

    private func onUrl(url: URL) {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        DispatchQueue.global().async {
            let root: URL?
            do {
                root = try importBrowserWebsite(from: url, to: directory)
            } catch {
                DispatchQueue.main.async {
                    model.makeErrorToast(title: String(localized: "Failed to load website"),
                                         subTitle: error.localizedDescription)
                }
                return
            }
            DispatchQueue.main.async {
                guard let root else {
                    try? FileManager.default.removeItem(at: directory)
                    model.makeErrorToast(title: String(localized: "No index.html found"))
                    return
                }
                browser.fileName = url.lastPathComponent
                model.browserStorage.add(id: browser.id, url: root)
                try? FileManager.default.removeItem(at: directory)
                onSelected?()
            }
        }
    }

    var body: some View {
        Section {
            TextButtonView(title: browser.fileName.isEmpty ? String(localized: "Select website") : browser
                .fileName)
            {
                showPicker = true
                model.onDocumentPickerUrl = onUrl
            }
            .sheet(isPresented: $showPicker) {
                PickerView()
            }
        } header: {
            Text("Website")
        } footer: {
            Text("A single HTML file, or a zip file with an index.html at its root.")
        }
    }
}
