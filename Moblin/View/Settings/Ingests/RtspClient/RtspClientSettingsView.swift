import SwiftUI

struct RtspClientSettingsView: View {
    let model: Model
    @ObservedObject var rtspClient: SettingsRtspClient
    @State var numberOfEnabledStreams: Int = 0
    @State private var presentingCreate = false

    private func status() -> String {
        String(numberOfEnabledStreams)
    }

    private func deleteStream(at indexes: IndexSet) {
        rtspClient.streams.remove(atOffsets: indexes)
        model.reloadRtspClient()
        model.updateRtspVideoSources()
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    List {
                        ForEach(rtspClient.streams) { stream in
                            RtspClientStreamSettingsView(model: model, rtspClient: rtspClient, stream: stream)
                                .contextMenuDeleteButton {
                                    if let offsets = makeOffsets(rtspClient.streams, stream.id) {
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
                            existingItems: rtspClient.streams,
                            baseName: SettingsRtspClientStream.baseName,
                            placeholder: "rtsp://192.168.1.83/stream1",
                            allowedSchemes: ["rtsp"],
                            examples: rtspExamples,
                            presenting: $presentingCreate
                        ) { name, url in
                            let stream = SettingsRtspClientStream()
                            stream.name = name
                            stream.url = url
                            rtspClient.streams.append(stream)
                            model.updateRtspVideoSources()
                        }
                    }
                } header: {
                    Text("Streams")
                } footer: {
                    SwipeLeftToDeleteHelpView(kind: String(localized: "a stream"))
                }
            }
            .navigationTitle("RTSP client")
        } label: {
            HStack {
                Text("RTSP client")
                Spacer()
                GrayTextView(text: status())
            }
        }
        .onAppear {
            numberOfEnabledStreams = rtspClient.streams.count(where: \.enabled)
        }
    }
}
