import SwiftUI

struct DeepLinkCreatorStreamsSettingsView: View {
    @ObservedObject var deepLinkCreator: DeepLinkCreator
    @State private var presentingCreate = false

    var body: some View {
        Form {
            Section {
                List {
                    ForEach(deepLinkCreator.streams) { stream in
                        DeepLinkCreatorStreamSettingsView(deepLinkCreator: deepLinkCreator, stream: stream)
                            .contextMenuDeleteButton {
                                deepLinkCreator.streams.removeAll { $0.id == stream.id }
                            }
                    }
                    .onMove { froms, to in
                        deepLinkCreator.streams.move(fromOffsets: froms, toOffset: to)
                    }
                    .onDelete { offsets in
                        deepLinkCreator.streams.remove(atOffsets: offsets)
                    }
                }
                CreateButtonView {
                    presentingCreate = true
                }
                .sheet(isPresented: $presentingCreate) {
                    CreateNameUrlSheetView(
                        title: "Create stream",
                        existingItems: deepLinkCreator.streams,
                        baseName: DeepLinkCreatorStream.baseName,
                        placeholder: deepLinkCreatorStreamUrlPlaceholder,
                        allowedSchemes: nil,
                        examples: deepLinkCreatorStreamUrlExamples,
                        presenting: $presentingCreate
                    ) { name, url in
                        let stream = DeepLinkCreatorStream()
                        stream.name = name
                        stream.url = url
                        deepLinkCreator.streams.append(stream)
                    }
                }
            }
        }
        .navigationTitle("Streams")
    }
}
