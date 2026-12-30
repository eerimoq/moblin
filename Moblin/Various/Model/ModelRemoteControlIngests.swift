import Foundation

private func isSame<T: Encodable>(_ value: T, _ new: T) -> Bool {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    guard let data = try? encoder.encode(value), let newData = try? encoder.encode(new) else {
        return false
    }
    return data == newData
}

private func updatedStreams<T: Identifiable>(_ streams: [T],
                                             _ new: [T],
                                             _ update: (T, T) -> Void) -> [T] where T.ID == UUID
{
    new.map { newStream in
        guard let stream = streams.first(where: { $0.id == newStream.id }) else {
            return newStream
        }
        update(stream, newStream)
        return stream
    }
}

private func running(_ client: SettingsSrtClient) -> [[String]] {
    client.streams.filter(\.enabled).map { [$0.id.uuidString, $0.url] }
}

private func running(_ client: SettingsRtspClient) -> [[String]] {
    client.streams.filter(\.enabled).map {
        [$0.id.uuidString, $0.url, $0.transport.rawValue, String($0.latency)]
    }
}

private func running(_ client: SettingsWhepClient) -> [[String]] {
    client.streams.filter(\.enabled).map {
        [$0.id.uuidString, $0.url, String($0.latency), String($0.syncTimestamps)]
    }
}

private func running(_ client: SettingsMobcamClient) -> [[String]] {
    client.streams.filter(\.enabled).map {
        [$0.id.uuidString, $0.serial, String($0.port), String($0.latency)]
    }
}

extension Model {
    func remoteControlGetIngests(secrets: Bool) -> RemoteControlIngests? {
        guard let copy = remoteControlIngests().deepCopy() else {
            return nil
        }
        if !secrets {
            copy.removeSecrets()
        }
        return copy
    }

    func remoteControlPatchIngests(patch: RemoteControlJsonValue, secrets: Bool) -> Bool {
        guard let patched = remoteControlPatched(remoteControlIngests(), patch) else {
            return false
        }
        return remoteControlUpdateIngests(ingests: patched, secrets: secrets)
    }

    func remoteControlUpdateIngests(ingests new: RemoteControlIngests, secrets: Bool) -> Bool {
        let ingests = remoteControlIngests()
        if !secrets {
            new.keepSecrets(from: ingests)
        }
        new.cleanChanges(old: ingests)
        new.fillInNewStreams(old: ingests)
        guard isValidRemoteControlIngestsUpdate(ingests: ingests, new: new) else {
            return false
        }
        updateIngestsRtmpServer(new.rtmpServer)
        updateIngestsSrtlaServer(new.srtlaServer)
        updateIngestsSrtClient(new.srtClient)
        updateIngestsRistServer(new.ristServer)
        updateIngestsRtspClient(new.rtspClient)
        updateIngestsWhipServer(new.whipServer)
        updateIngestsWhepClient(new.whepClient)
        if let mobcamClient = new.mobcamClient {
            updateIngestsMobcamClient(mobcamClient)
        }
        if database.ingestsSoftwareVideoDecoding != new.softwareVideoDecoding {
            database.ingestsSoftwareVideoDecoding = new.softwareVideoDecoding
            reloadIngests()
        }
        return true
    }

    private func remoteControlIngests() -> RemoteControlIngests {
        let ingests = RemoteControlIngests()
        ingests.rtmpServer = database.rtmpServer
        ingests.srtlaServer = database.srtlaServer
        ingests.srtClient = database.srtClient
        ingests.ristServer = database.ristServer
        ingests.rtspClient = database.rtspClient
        ingests.whipServer = database.whipServer
        ingests.whepClient = database.whepClient
        ingests.mobcamClient = isMac() ? database.mobcamClient : nil
        ingests.softwareVideoDecoding = database.ingestsSoftwareVideoDecoding
        return ingests
    }

    private func updateIngestsRtmpServer(_ new: SettingsRtmpServer) {
        let server = database.rtmpServer
        guard !isSame(server, new) else {
            return
        }
        let reload = server.enabled || new.enabled
        if reload {
            stopRtmpServer()
        }
        server.enabled = new.enabled
        server.port = new.port
        server.streams = updatedStreams(server.streams, new.streams) { stream, newStream in
            stream.name = newStream.name
            stream.streamKey = newStream.streamKey
            stream.latency = newStream.latency
        }
        if reload {
            reloadRtmpServer()
        }
        updateRtmpVideoSourcesAndMics()
    }

    private func updateIngestsSrtlaServer(_ new: SettingsSrtlaServer) {
        let server = database.srtlaServer
        guard !isSame(server, new) else {
            return
        }
        let reload = server.enabled || new.enabled
        if reload {
            stopSrtlaServer()
        }
        server.enabled = new.enabled
        server.srtPort = new.srtPort
        server.srtlaPort = new.srtlaPort
        server.streams = updatedStreams(server.streams, new.streams) { stream, newStream in
            stream.name = newStream.name
            stream.streamId = newStream.streamId
            stream.srtPort = newStream.srtPort
        }
        if reload {
            reloadSrtlaServer()
        }
        updateSrtlaVideoSourcesAndMics()
    }

    private func updateIngestsRistServer(_ new: SettingsRistServer) {
        let server = database.ristServer
        guard !isSame(server, new) else {
            return
        }
        let reload = server.enabled || new.enabled
        if reload {
            stopRistServer()
        }
        server.enabled = new.enabled
        server.port = new.port
        server.streams = updatedStreams(server.streams, new.streams) { stream, newStream in
            stream.name = newStream.name
            stream.virtualDestinationPort = newStream.virtualDestinationPort
            stream.latency = newStream.latency
        }
        if reload {
            reloadRistServer()
        }
        updateRistVideoSourcesAndMics()
    }

    private func updateIngestsWhipServer(_ new: SettingsWhipServer) {
        let server = database.whipServer
        guard !isSame(server, new) else {
            return
        }
        let reload = server.enabled || new.enabled
        if reload {
            stopWhipServer()
        }
        server.enabled = new.enabled
        server.port = new.port
        server.streams = updatedStreams(server.streams, new.streams) { stream, newStream in
            stream.name = newStream.name
            stream.streamKey = newStream.streamKey
            stream.latency = newStream.latency
            stream.syncTimestamps = newStream.syncTimestamps
        }
        if reload {
            reloadWhipServer()
        }
        updateWhipVideoSourcesAndMics()
    }

    private func updateIngestsSrtClient(_ new: SettingsSrtClient) {
        let client = database.srtClient
        guard !isSame(client, new) else {
            return
        }
        let reload = running(client) != running(new)
        if reload {
            stopSrtClient()
        }
        client.streams = updatedStreams(client.streams, new.streams) { stream, newStream in
            stream.name = newStream.name
            stream.url = newStream.url
            stream.enabled = newStream.enabled
        }
        if reload {
            reloadSrtClient()
        }
        updateSrtClientVideoSourcesAndMics()
    }

    private func updateIngestsRtspClient(_ new: SettingsRtspClient) {
        let client = database.rtspClient
        guard !isSame(client, new) else {
            return
        }
        let reload = running(client) != running(new)
        if reload {
            stopRtspClient()
        }
        client.streams = updatedStreams(client.streams, new.streams) { stream, newStream in
            stream.name = newStream.name
            stream.url = newStream.url
            stream.enabled = newStream.enabled
            stream.latency = newStream.latency
            stream.transport = newStream.transport
        }
        if reload {
            reloadRtspClient()
        }
        updateRtspVideoSources()
    }

    private func updateIngestsWhepClient(_ new: SettingsWhepClient) {
        let client = database.whepClient
        guard !isSame(client, new) else {
            return
        }
        let reload = running(client) != running(new)
        if reload {
            stopWhepClient()
        }
        client.streams = updatedStreams(client.streams, new.streams) { stream, newStream in
            stream.name = newStream.name
            stream.url = newStream.url
            stream.enabled = newStream.enabled
            stream.latency = newStream.latency
            stream.syncTimestamps = newStream.syncTimestamps
        }
        if reload {
            reloadWhepClient()
        }
        updateWhepVideoSourcesAndMics()
    }

    private func updateIngestsMobcamClient(_ new: SettingsMobcamClient) {
        let client = database.mobcamClient
        new.knownDevices = client.knownDevices
        guard !isSame(client, new) else {
            return
        }
        let reload = running(client) != running(new)
        if reload {
            stopMobcamClient()
        }
        client.streams = updatedStreams(client.streams, new.streams) { stream, newStream in
            stream.name = newStream.name
            stream.serial = newStream.serial
            stream.port = newStream.port
            stream.enabled = newStream.enabled
            stream.latency = newStream.latency
        }
        if reload {
            reloadMobcamClient()
        }
        updateMobcamVideoSourcesAndMics()
    }
}
