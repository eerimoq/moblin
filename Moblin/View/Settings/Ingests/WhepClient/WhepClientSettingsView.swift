import SwiftUI

struct WhepClientSettingsView: View {
    let model: Model
    @ObservedObject var whepClient: SettingsWhepClient
    @State var numberOfEnabledStreams: Int = 0
    @State private var presentingCreate = false

    private func status() -> String {
        String(numberOfEnabledStreams)
    }

    private func deleteStream(at indexes: IndexSet) {
        whepClient.streams.remove(atOffsets: indexes)
        model.reloadWhepClient()
        model.updateWhepVideoSourcesAndMics()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    Text("The WHEP client allows Moblin to receive video streams from a WHEP endpoint.")
                }
                Section {
                    List {
                        ForEach(whepClient.streams) { stream in
                            WhepClientStreamSettingsView(model: model, whepClient: whepClient, stream: stream)
                                .contextMenuDeleteButton {
                                    if let offsets = makeOffsets(whepClient.streams, stream.id) {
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
                            existingItems: whepClient.streams,
                            baseName: SettingsWhepClientStream.baseName,
                            placeholder: "http://foo.com/whep",
                            allowedSchemes: ["http", "https"],
                            examples: [],
                            presenting: $presentingCreate
                        ) { name, url in
                            let stream = SettingsWhepClientStream()
                            stream.name = name
                            stream.url = url
                            whepClient.streams.append(stream)
                            model.updateWhepVideoSourcesAndMics()
                        }
                    }
                } header: {
                    Text("Streams")
                } footer: {
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a stream"))
                }
            }
            .navigationTitle("WHEP client")
        } label: {
            HStack {
                Text("WHEP client")
                Spacer()
                GrayTextView(text: status())
            }
        }
        .onAppear {
            numberOfEnabledStreams = whepClient.streams.count(where: \.enabled)
        }
    }
}
