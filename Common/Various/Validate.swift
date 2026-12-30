import Foundation

func streamKeyInUseError(streamKey: String, existingStreamKeys: [String]) -> String? {
    if existingStreamKeys.contains(streamKey) {
        return String(localized: "Already in use")
    }
    return nil
}

func isValidNonEmpty(value: String) -> String? {
    if value.isEmpty {
        return String(localized: "Empty")
    }
    return nil
}

func isValidIngestLatency(value: String) -> String? {
    guard let latency = Int32(value) else {
        return String(localized: "Not a number")
    }
    guard latency >= 5 else {
        return String(localized: "Too small")
    }
    guard latency <= 10000 else {
        return String(localized: "Too big")
    }
    return nil
}

func isValidScoreboardClockMaximum(value: String) -> String? {
    guard let maximum = Int(value) else {
        return String(localized: "Not a number")
    }
    guard maximum > 0 else {
        return String(localized: "Too small")
    }
    guard maximum <= 180 else {
        return String(localized: "Too big")
    }
    return nil
}

func isValidRistVirtualPort(value: String) -> String? {
    if let error = isValidPort(value: value) {
        return error
    }
    guard UInt(value)! % 2 == 0 else {
        return String(localized: "Must be even")
    }
    return nil
}

func isValidSrtlaPort(value: String) -> String? {
    if let error = isValidPort(value: value) {
        return error
    }
    if UInt16(value) == UInt16.max {
        return String(localized: "Too big")
    }
    return nil
}

func isValidPort(value: String) -> String? {
    guard let port = UInt(value) else {
        return String(localized: "Not a number")
    }
    guard port > 0 else {
        return String(localized: "Too small")
    }
    guard port <= UInt16.max else {
        return String(localized: "Too big")
    }
    return nil
}

func isValidRtmpUrl(url: String, rtmpStreamKeyRequired: Bool) -> String? {
    if !rtmpStreamKeyRequired {
        return nil
    }
    if makeRtmpUri(url: url) == "" {
        return String(localized: "Malformed RTMP URL")
    }
    if makeRtmpStreamKey(url: url) == "" {
        return String(localized: "RTMP stream key missing")
    }
    return nil
}

private func isValidSrtUrl(url: String) -> String? {
    guard let url = URL(string: url) else {
        return String(localized: "Malformed SRT(LA) URL")
    }
    if url.port == nil {
        return String(localized: "SRT(LA) port number missing")
    }
    return nil
}

private func isValidRistUrl(url: String) -> String? {
    guard let url = URL(string: url) else {
        return String(localized: "Malformed RIST URL")
    }
    if url.port == nil {
        return String(localized: "RIST port number missing")
    }
    return nil
}

private func isValidWhipUrl(url: String) -> String? {
    guard URL(string: url) != nil else {
        return String(localized: "Malformed WHIP URL")
    }
    return nil
}

private func isValidMobcamUrl(url: String) -> String? {
    guard let url = URL(string: url) else {
        return String(localized: "Malformed Mobcam URL")
    }
    guard let host = url.host(), ["localhost", "127.0.0.1"].contains(host.lowercased()) else {
        return String(localized: "Mobcam host must be localhost")
    }
    if url.port == nil {
        return String(localized: "Mobcam port number missing")
    }
    return nil
}

private func isValidRtspUrl(url: String) -> String? {
    guard URL(string: url) != nil else {
        return String(localized: "Malformed RTSP URL")
    }
    return nil
}

func isValidUrl(url value: String,
                allowedSchemes: [String]? = nil,
                rtmpStreamKeyRequired: Bool = true) -> String?
{
    guard let url = URL(string: value) else {
        return String(localized: "Malformed URL")
    }
    if url.host() == nil {
        return String(localized: "Host missing")
    }
    if let port = url.port {
        guard port > 0, port <= UInt16.max else {
            return String(localized: "Bad port")
        }
    }
    guard URLComponents(url: url, resolvingAgainstBaseURL: false) != nil else {
        return String(localized: "Malformed URL")
    }
    if let allowedSchemes, let scheme = url.scheme, !allowedSchemes.contains(scheme) {
        return "Only \(allowedSchemes.joined(separator: " and ")) allowed, not \(scheme)"
    }
    switch url.scheme {
    case "rtmp":
        if let message = isValidRtmpUrl(url: value, rtmpStreamKeyRequired: rtmpStreamKeyRequired) {
            return message
        }
    case "rtmps":
        if let message = isValidRtmpUrl(url: value, rtmpStreamKeyRequired: rtmpStreamKeyRequired) {
            return message
        }
    case "srt":
        if let message = isValidSrtUrl(url: value) {
            return message
        }
    case "srtla":
        if let message = isValidSrtUrl(url: value) {
            return message
        }
    case "rist":
        if let message = isValidRistUrl(url: value) {
            return message
        }
    case "whip":
        if let message = isValidWhipUrl(url: value) {
            return message
        }
    case "whips":
        if let message = isValidWhipUrl(url: value) {
            return message
        }
    case "mobcam":
        if let message = isValidMobcamUrl(url: value) {
            return message
        }
    case "http":
        if let message = isValidHttpUrl(url: value) {
            return message
        }
    case "https":
        if let message = isValidHttpUrl(url: value) {
            return message
        }
    case "rtsp":
        if let message = isValidRtspUrl(url: value) {
            return message
        }
    case nil:
        return String(localized: "Scheme missing")
    default:
        return String(localized: "Unsupported scheme \(url.scheme!)")
    }
    return nil
}

func isValidWebSocketUrl(url value: String) -> String? {
    if value.isEmpty {
        return nil
    }
    guard let url = URL(string: value) else {
        return String(localized: "Malformed URL")
    }
    if url.host() == nil {
        return String(localized: "Host missing")
    }
    guard URLComponents(url: url, resolvingAgainstBaseURL: false) != nil else {
        return String(localized: "Malformed URL")
    }
    switch url.scheme {
    case "ws":
        break
    case "wss":
        break
    case nil:
        return String(localized: "Scheme missing")
    default:
        return String(localized: "Unsupported scheme \(url.scheme!)")
    }
    return nil
}

func isValidHttpUrl(url value: String) -> String? {
    if value.isEmpty {
        return nil
    }
    guard let url = URL(string: value) else {
        return String(localized: "Malformed URL")
    }
    if url.host() == nil {
        return String(localized: "Host missing")
    }
    guard URLComponents(url: url, resolvingAgainstBaseURL: false) != nil else {
        return String(localized: "Malformed URL")
    }
    switch url.scheme {
    case "http":
        break
    case "https":
        break
    case nil:
        return String(localized: "Scheme missing")
    default:
        return String(localized: "Unsupported scheme \(url.scheme!)")
    }
    return nil
}
