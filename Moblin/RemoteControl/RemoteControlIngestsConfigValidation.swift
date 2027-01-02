import Foundation

private func isValidStreams<T: Named & Identifiable>(_ streams: [T],
                                                     _ new: [T],
                                                     _ isValid: (T?, T) -> Bool) -> Bool
    where T.ID == UUID
{
    hasUniqueRemoteControlIds(new)
        && new.allSatisfy { newStream in
            isValidRemoteControlName(newStream, new, streams)
                && isValid(streams.first { $0.id == newStream.id }, newStream)
        }
}

private func isUniqueChange<T: Hashable>(_ old: [T], _ new: [T]) -> Bool {
    old == new || Set(new).count == new.count
}

private func isValidLatency(_ old: Int32?, _ new: Int32) -> Bool {
    old == new || isValidIngestLatency(value: String(new)) == nil
}

private func isValidStreamUrl(_ old: String?, _ new: String, _ allowedSchemes: [String]) -> Bool {
    old == new || isValidUrl(url: new, allowedSchemes: allowedSchemes) == nil
}

private func udpPorts(_ ingests: SettingsIngests) -> [UInt16] {
    [
        ingests.srtlaServer.srtPort,
        ingests.srtlaServer.srtlaPort,
        ingests.srtlaServer.srtlaSrtPort(),
        ingests.ristServer.port,
    ] + ingests.srtlaServer.streams.compactMap(\.srtPort)
}

private func isValidUdpPorts(_ ingests: SettingsIngests, _ new: SettingsIngests) -> Bool {
    guard new.srtlaServer.srtlaPort < UInt16.max else {
        return false
    }
    let newPorts = udpPorts(new)
    return !newPorts.contains(0) && isUniqueChange(udpPorts(ingests), newPorts)
}

private func isValidRtmpServer(_ server: SettingsRtmpServer, _ new: SettingsRtmpServer) -> Bool {
    new.port > 0
        && isUniqueChange(server.streams.map(\.streamKey), new.streams.map(\.streamKey))
        && isValidStreams(server.streams, new.streams) { stream, newStream in
            isValidLatency(stream?.latency, newStream.latency)
        }
}

private func isValidSrtlaServer(_ server: SettingsSrtlaServer, _ new: SettingsSrtlaServer) -> Bool {
    isUniqueChange(server.streams.map(\.streamId), new.streams.map(\.streamId))
        && isValidStreams(server.streams, new.streams) { stream, newStream in
            stream?.streamId == newStream.streamId
                || srtlaStreamIdError(streamId: newStream.streamId, existingStreamIds: []) == nil
        }
}

private func isValidRistServer(_ server: SettingsRistServer, _ new: SettingsRistServer) -> Bool {
    isUniqueChange(server.streams.map(\.virtualDestinationPort), new.streams.map(\.virtualDestinationPort))
        && isValidStreams(server.streams, new.streams) { stream, newStream in
            isValidRistVirtualPort(value: String(newStream.virtualDestinationPort)) == nil
                && isValidLatency(stream?.latency, newStream.latency)
        }
}

private func isValidWhipServer(_ server: SettingsWhipServer, _ new: SettingsWhipServer) -> Bool {
    new.port > 0
        && isUniqueChange(server.streams.map(\.streamKey), new.streams.map(\.streamKey))
        && isValidStreams(server.streams, new.streams) { stream, newStream in
            isValidLatency(stream?.latency, newStream.latency)
        }
}

private func isValidSrtClient(_ client: SettingsSrtClient, _ new: SettingsSrtClient) -> Bool {
    isValidStreams(client.streams, new.streams) { stream, newStream in
        isValidStreamUrl(stream?.url, newStream.url, ["srt"])
    }
}

private func isValidRtspClient(_ client: SettingsRtspClient, _ new: SettingsRtspClient) -> Bool {
    isValidStreams(client.streams, new.streams) { stream, newStream in
        isValidStreamUrl(stream?.url, newStream.url, ["rtsp"])
            && isValidLatency(stream?.latency, newStream.latency)
    }
}

private func isValidWhepClient(_ client: SettingsWhepClient, _ new: SettingsWhepClient) -> Bool {
    isValidStreams(client.streams, new.streams) { stream, newStream in
        isValidStreamUrl(stream?.url, newStream.url, ["http", "https"])
            && isValidLatency(stream?.latency, newStream.latency)
    }
}

private func isValidMobcamClient(_ client: SettingsMobcamClient,
                                 _ new: SettingsMobcamClient,
                                 _ isMac: Bool) -> Bool
{
    guard isMac else {
        return isSame(client.streams, new.streams)
    }
    return isValidStreams(client.streams, new.streams) { stream, newStream in
        newStream.port > 0 && isValidLatency(stream?.latency, newStream.latency)
    }
}

func isValidRemoteControlIngestsUpdate(ingests: SettingsIngests, new: SettingsIngests, isMac: Bool) -> Bool {
    isValidUdpPorts(ingests, new)
        && isValidRtmpServer(ingests.rtmpServer, new.rtmpServer)
        && isValidSrtlaServer(ingests.srtlaServer, new.srtlaServer)
        && isValidSrtClient(ingests.srtClient, new.srtClient)
        && isValidRistServer(ingests.ristServer, new.ristServer)
        && isValidRtspClient(ingests.rtspClient, new.rtspClient)
        && isValidWhipServer(ingests.whipServer, new.whipServer)
        && isValidWhepClient(ingests.whepClient, new.whepClient)
        && isValidMobcamClient(ingests.mobcamClient, new.mobcamClient, isMac)
}
