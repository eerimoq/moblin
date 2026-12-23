import Network
import SwiftUI

func srtlaStreamIdHelp() -> String {
    String(localized: "May only contain letters and digits.")
}

func srtlaStreamIdError(streamId: String, existingStreamIds: [String]) -> String? {
    guard streamId.wholeMatch(of: /[a-zA-Z0-9]*/) != nil else {
        return String(localized: "Bad character")
    }
    guard !existingStreamIds.contains(streamId) else {
        return String(localized: "Already in use")
    }
    return nil
}

func srtlaServerPortError(value: String, usedPorts: [UInt16]) -> String? {
    if let error = isValidPort(value: value) {
        return error
    }
    if usedPorts.contains(UInt16(value)!) {
        return String(localized: "Already in use")
    }
    return nil
}

struct SrtlaServerStreamSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var status: StatusOther
    @ObservedObject var srtlaServer: SettingsSrtlaServer
    @ObservedObject var stream: SettingsSrtlaServerStream

    private func changeStreamId(value: String) -> String? {
        srtlaStreamIdError(streamId: value.trim(), existingStreamIds: srtlaServer.streams.map(\.streamId))
    }

    private func submitStreamId(value: String) {
        let streamId = value.trim()
        guard srtlaStreamIdError(
            streamId: streamId,
            existingStreamIds: srtlaServer.streams.map(\.streamId)
        ) ==
            nil
        else {
            return
        }
        stream.streamId = streamId
    }

    private func changeSrtPort(value: String) -> String? {
        guard !value.isEmpty else {
            return nil
        }
        let otherStreamsPorts = srtlaServer.streams.filter { $0.id != stream.id }.compactMap(\.srtPort)
        return srtlaServerPortError(
            value: value,
            usedPorts: [srtlaServer.srtPort, srtlaServer.srtlaPort, srtlaServer.srtlaSrtPort()]
                + otherStreamsPorts
        )
    }

    private func formatSrtUrl(ip: String) -> String {
        if let port = stream.srtPort {
            return "srt://\(ip):\(port)"
        }
        return formatUrl(proto: "srt", ip: ip, port: srtlaServer.srtPort)
    }

    private func formatUrl(proto: String, ip: String, port: UInt16) -> String {
        var url = "\(proto)://\(ip):\(port)"
        if !stream.streamId.isEmpty {
            url += "?streamid=\(stream.streamId)"
        }
        return url
    }

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    NameEditView(name: $stream.name, existingNames: srtlaServer.streams)
                        .onChange(of: stream.name) { _ in
                            model.updateSrtlaVideoSourcesAndMics()
                        }
                        .disabled(srtlaServer.enabled)
                    TextEditNavigationView(
                        title: String(localized: "Stream id"),
                        value: stream.streamId,
                        onChange: changeStreamId,
                        onSubmit: submitStreamId,
                        footers: [srtlaStreamIdHelp()]
                    )
                    .disabled(srtlaServer.enabled)
                } footer: {
                    Text("The stream name is shown in the list of cameras in scene settings.")
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "SRT port"),
                        value: stream.srtPort.map(String.init) ?? "",
                        onChange: changeSrtPort,
                        onSubmit: { stream.srtPort = UInt16($0) },
                        keyboardType: .numbersAndPunctuation
                    )
                    .disabled(srtlaServer.enabled)
                } footer: {
                    Text("""
                    Only needed for cameras that cannot send a stream id. Any stream id is accepted \
                    on this port.
                    """)
                }
                Section {
                    UrlsView(
                        status: status,
                        title: String(localized: "SRT URLs"),
                        formatUrl: formatSrtUrl
                    )
                    UrlsView(
                        status: status,
                        title: String(localized: "SRTLA URLs"),
                        formatUrl: { formatUrl(proto: "srtla", ip: $0, port: srtlaServer.srtlaPort) }
                    )
                } header: {
                    Text("Publish URLs")
                } footer: {
                    VStack(alignment: .leading) {
                        Text("""
                        Enter one of the URLs into the SRT(LA) publisher device to send video \
                        to this stream. Usually enter the WiFi or Personal Hotspot URL.
                        """)
                    }
                }
            }
            .navigationTitle("Stream")
        } label: {
            IngestStreamItemView(name: stream.name,
                                 connected: model.isSrtlaStreamConnected(streamId: stream.streamId))
        }
    }
}
