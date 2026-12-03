import SwiftUI

struct SrtClientSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var srtClient: SettingsSrtClient
    @State private var presentingCreate = false

    private func status() -> String {
        String(srtClient.streams.count(where: \.enabled))
    }

    private func deleteStream(at indexes: IndexSet) {
        srtClient.streams.remove(atOffsets: indexes)
        model.reloadSrtClient()
        model.updateSrtClientVideoSourcesAndMics()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    List {
                        ForEach(srtClient.streams) { stream in
                            SrtClientStreamSettingsView(model: model, srtClient: srtClient, stream: stream)
                                .contextMenuDeleteButton {
                                    if let offsets = makeOffsets(srtClient.streams, stream.id) {
                                        deleteStream(at: offsets)
                                    }
                                }
                        }
                        .onDelete(perform: deleteStream)
                    }
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .sheet(isPresented: $presentingCreate) {
                        CreateNameUrlSheetView(
                            title: "Create stream",
                            existingItems: srtClient.streams,
                            baseName: SettingsSrtClientStream.baseName,
                            placeholder: "srt://192.168.1.100:4000",
                            allowedSchemes: ["srt"],
                            examples: srtClientExamples,
                            presenting: $presentingCreate
                        ) { name, url in
                            let stream = SettingsSrtClientStream()
                            stream.name = name
                            stream.url = url
                            srtClient.streams.append(stream)
                            model.updateSrtClientVideoSourcesAndMics()
                        }
                    }
                } header: {
                    Text("Streams")
                } footer: {
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a stream"))
                }
            }
            .navigationTitle("SRT client")
        } label: {
            HStack {
                Text("SRT client")
                Spacer()
                GrayTextView(text: status())
            }
        }
    }
}
