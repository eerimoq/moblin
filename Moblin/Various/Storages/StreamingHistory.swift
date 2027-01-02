import AVFoundation
import Foundation
import SwiftUI

enum ThermalState: Int, Codable, Comparable {
    case nominal = 0
    case fair = 1
    case serious = 2
    case critical = 3

    init(from: ProcessInfo.ThermalState) {
        switch from {
        case .nominal:
            self = .nominal
        case .fair:
            self = .fair
        case .serious:
            self = .serious
        case .critical:
            self = .critical
        @unknown default:
            self = .nominal
        }
    }

    static func < (lhs: ThermalState, rhs: ThermalState) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    func toProcessInfo() -> ProcessInfo.ThermalState {
        switch self {
        case .nominal:
            .nominal
        case .fair:
            .fair
        case .serious:
            .serious
        case .critical:
            .critical
        }
    }
}

class StreamingHistoryStream: Identifiable, Codable {
    var id = UUID()
    var settings: SettingsStream
    var startTime: Date = .init()
    var stopTime: Date = .init()
    var totalBytes: UInt64 = 0
    var highestThermalState: ThermalState = .nominal
    var lowestBatteryLevel: Double = 1.0
    var highestBitrate: Int64 = .min

    init(settings: SettingsStream) {
        self.settings = settings
    }

    enum CodingKeys: CodingKey {
        case id
        case settings
        case startTime
        case stopTime
        case totalBytes
        case highestThermalState
        case lowestBatteryLevel
        case highestBitrate
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.settings, settings)
        try container.encode(.startTime, startTime)
        try container.encode(.stopTime, stopTime)
        try container.encode(.totalBytes, totalBytes)
        try container.encode(.highestThermalState, highestThermalState)
        try container.encode(.lowestBatteryLevel, lowestBatteryLevel)
        try container.encode(.highestBitrate, highestBitrate)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        settings = try container.decode(SettingsStream.self, forKey: .settings)
        startTime = container.decode(.startTime, Date.self, .init())
        stopTime = container.decode(.stopTime, Date.self, .init())
        totalBytes = container.decode(.totalBytes, UInt64.self, 0)
        highestThermalState = container.decode(.highestThermalState, ThermalState.self, .nominal)
        lowestBatteryLevel = container.decode(.lowestBatteryLevel, Double.self, 1.0)
        highestBitrate = container.decode(.highestBitrate, Int64.self, .min)
    }

    func updateBitrate(bitrate: Int64) {
        if bitrate > highestBitrate {
            highestBitrate = bitrate
        }
    }

    func averageBitrateString() -> String {
        let bitrate = Int64(8 * totalBytes / UInt64(max(duration().components.seconds, 1)))
        return formatBytesPerSecond(speed: bitrate)
    }

    func highestBitrateString() -> String {
        formatBytesPerSecond(speed: highestBitrate)
    }

    func updateHighestThermalState(thermalState: ThermalState) {
        if thermalState > highestThermalState {
            highestThermalState = thermalState
        }
    }

    func updateLowestBatteryLevel(level: Double) {
        if level < lowestBatteryLevel {
            lowestBatteryLevel = level
        }
    }

    func lowestBatteryPercentageString() -> String {
        "\(Int(100 * lowestBatteryLevel))%"
    }

    func duration() -> Duration {
        .seconds(stopTime.timeIntervalSince(startTime))
    }
}

class StreamingHistoryDatabase: Codable, ObservableObject {
    @Published var totalTime: Duration = .seconds(0)
    @Published var totalBytes: UInt64 = 0
    @Published var totalStreams: UInt64 = 0
    @Published var streams: [StreamingHistoryStream] = []

    init() {}

    enum CodingKeys: CodingKey {
        case totalTime
        case totalBytes
        case totalStreams
        case streams
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.totalTime, totalTime)
        try container.encode(.totalBytes, totalBytes)
        try container.encode(.totalStreams, totalStreams)
        try container.encode(.streams, streams)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        totalTime = container.decode(.totalTime, Duration.self, .seconds(0))
        totalBytes = container.decode(.totalBytes, UInt64.self, 0)
        totalStreams = container.decode(.totalStreams, UInt64.self, 0)
        streams = container.decode(.streams, [StreamingHistoryStream].self, [])
    }

    static func fromString(settings: String) throws -> StreamingHistoryDatabase {
        try JSONDecoder().decode(
            StreamingHistoryDatabase.self,
            from: settings.data(using: .utf8)!
        )
    }

    func toString() throws -> String {
        try String.fromUtf8(data: JSONEncoder().encode(self))
    }
}

private let storage = SimpleStringStorage(key: "streamingHistory")

final class StreamingHistory {
    private var realDatabase = StreamingHistoryDatabase()
    var database: StreamingHistoryDatabase {
        realDatabase
    }

    func load() {
        do {
            try tryLoad(settings: storage.get())
        } catch {
            logger.info("streaming-history: Failed to load with error \(error). Using default.")
            realDatabase = StreamingHistoryDatabase()
        }
    }

    private func tryLoad(settings: String) throws {
        realDatabase = try StreamingHistoryDatabase.fromString(settings: settings)
    }

    func store() {
        do {
            try storage.set(realDatabase.toString())
        } catch {
            logger.info("streaming-history: Failed to store.")
        }
    }

    func append(stream: StreamingHistoryStream) {
        while database.streams.count > 100 {
            database.streams.removeLast()
        }
        database.totalTime += stream.duration()
        database.totalBytes += stream.totalBytes
        database.totalStreams += 1
        database.streams.insert(stream, at: 0)
    }
}
