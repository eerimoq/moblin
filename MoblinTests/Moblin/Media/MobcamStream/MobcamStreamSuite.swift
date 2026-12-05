import Foundation
@testable import Moblin
import Testing

private func packVideoFrame(_ presentationTimeStamp: UInt64, _ isSync: Bool, _ units: Data) -> Data {
    units.withUnsafeBytes {
        packMobcamStreamVideoFrame(presentationTimeStamp: presentationTimeStamp, isSync: isSync, units: $0)
    }
}

private func packAudioFrame(_ presentationTimeStamp: UInt64, _ unit: Data) -> Data {
    unit.withUnsafeBytes {
        packMobcamStreamAudioFrame(presentationTimeStamp: presentationTimeStamp, unit: $0)
    }
}

private func readAll(_ reader: MobcamStreamMessageReader) throws -> [(MobcamStreamMessageType, Data)] {
    var messages: [(MobcamStreamMessageType, Data)] = []
    while let message = try reader.read() {
        messages.append(message)
    }
    return messages
}

struct MobcamStreamSuite {
    @Test
    func hostHelloRoundTrip() throws {
        let reader = MobcamStreamMessageReader()
        reader.append(packMobcamStreamHostHello())
        let messages = try readAll(reader)
        #expect(messages.count == 1)
        #expect(messages[0].0 == .hostHello)
        try unpackMobcamStreamHostHello(messages[0].1)
    }

    @Test
    func hostHelloBadVersion() throws {
        var message = packMobcamStreamHostHello()
        message[message.count - 1] = mobcamStreamProtocolVersion + 1
        let reader = MobcamStreamMessageReader()
        reader.append(message)
        let messages = try readAll(reader)
        #expect(throws: MobcamStreamProtocolError.self) {
            try unpackMobcamStreamHostHello(messages[0].1)
        }
    }

    @Test
    func deviceHello() throws {
        let reader = MobcamStreamMessageReader()
        reader.append(packMobcamStreamDeviceHello(MobcamStreamDeviceInfo(name: "Erik", version: "1.2.3")))
        let messages = try readAll(reader)
        #expect(messages.count == 1)
        #expect(messages[0].0 == .deviceHello)
        let payload = ByteReader(data: messages[0].1)
        #expect(try payload.readUInt8() == mobcamStreamProtocolVersion)
        let length = try Int(payload.readUInt32())
        let info = try JSONDecoder().decode(MobcamStreamDeviceInfo.self, from: payload.readBytes(length))
        #expect(info.name == "Erik")
        #expect(info.version == "1.2.3")
    }

    @Test
    func videoConfigAndFrame() throws {
        let reader = MobcamStreamMessageReader()
        reader.append(packMobcamStreamVideoConfig(codec: .hevc,
                                                  width: 1920,
                                                  height: 1080,
                                                  configurationRecord: Data([1, 2, 3])))
        reader.append(packVideoFrame(0x0102_0304_0506_0708, true, Data([9, 8, 7])))
        let messages = try readAll(reader)
        #expect(messages.count == 2)
        #expect(messages[0].0 == .videoConfig)
        let config = ByteReader(data: messages[0].1)
        #expect(try config.readUInt8() == MobcamStreamVideoCodec.hevc.rawValue)
        #expect(try config.readUInt16() == 1920)
        #expect(try config.readUInt16() == 1080)
        #expect(try config.readUInt32() == 3)
        #expect(try config.readBytes(3) == Data([1, 2, 3]))
        #expect(messages[1].0 == .videoFrame)
        let frame = ByteReader(data: messages[1].1)
        #expect(try frame.readUInt64() == 0x0102_0304_0506_0708)
        #expect(try frame.readUInt8() == 1)
        #expect(try frame.readBytes(3) == Data([9, 8, 7]))
    }

    @Test
    func audioConfigAndFrame() throws {
        let reader = MobcamStreamMessageReader()
        reader.append(packMobcamStreamAudioConfig(codec: .aac,
                                                  sampleRate: 48000,
                                                  channels: 2,
                                                  configurationRecord: Data([0x11, 0x90])))
        reader.append(packAudioFrame(42, Data([1, 2])))
        let messages = try readAll(reader)
        #expect(messages.count == 2)
        let config = ByteReader(data: messages[0].1)
        #expect(try config.readUInt8() == MobcamStreamAudioCodec.aac.rawValue)
        #expect(try config.readUInt32() == 48000)
        #expect(try config.readUInt8() == 2)
        #expect(try config.readUInt32() == 2)
        #expect(try config.readBytes(2) == Data([0x11, 0x90]))
        let frame = ByteReader(data: messages[1].1)
        #expect(try frame.readUInt64() == 42)
        #expect(try frame.readBytes(2) == Data([1, 2]))
    }

    @Test
    func opusAudioConfig() throws {
        let reader = MobcamStreamMessageReader()
        reader.append(packMobcamStreamAudioConfig(
            codec: .opus,
            sampleRate: 48000,
            channels: 2,
            configurationRecord: packMobcamStreamOpusHead(sampleRate: 48000, channels: 2)
        ))
        let messages = try readAll(reader)
        #expect(messages.count == 1)
        let config = ByteReader(data: messages[0].1)
        #expect(try config.readUInt8() == MobcamStreamAudioCodec.opus.rawValue)
        #expect(try config.readUInt32() == 48000)
        #expect(try config.readUInt8() == 2)
        #expect(try config.readUInt32() == 19)
        #expect(try config.readBytes(19) == Data([
            0x4F, 0x70, 0x75, 0x73, 0x48, 0x65, 0x61, 0x64,
            1,
            2,
            0, 0,
            0x80, 0xBB, 0x00, 0x00,
            0, 0,
            0,
        ]))
    }

    @Test
    func splitOverManyReceives() throws {
        let message = packVideoFrame(1, false, Data([1, 2, 3]))
        let reader = MobcamStreamMessageReader()
        for byte in message.dropLast() {
            reader.append(Data([byte]))
            #expect(try reader.read() == nil)
        }
        reader.append(Data([message[message.count - 1]]))
        let messages = try readAll(reader)
        #expect(messages.count == 1)
        #expect(messages[0].0 == .videoFrame)
    }

    @Test
    func manyMessagesInOneReceive() throws {
        var data = Data()
        for index in 0 ..< 10 {
            data += packAudioFrame(UInt64(index), Data([UInt8(index)]))
        }
        let reader = MobcamStreamMessageReader()
        reader.append(data)
        let messages = try readAll(reader)
        #expect(messages.count == 10)
        for (index, message) in messages.enumerated() {
            let frame = ByteReader(data: message.1)
            #expect(try frame.readUInt64() == UInt64(index))
            #expect(try frame.readUInt8() == UInt8(index))
        }
    }

    @Test
    func unknownMessageTypeIsSkipped() throws {
        let reader = MobcamStreamMessageReader()
        reader.append(Data([0x7F, 0, 0, 0, 2, 1, 2]))
        reader.append(packAudioFrame(42, Data([1, 2])))
        let messages = try readAll(reader)
        #expect(messages.count == 1)
        #expect(messages[0].0 == .audioFrame)
    }

    struct VideoConfigCase: CustomTestStringConvertible {
        let testDescription: String
        let codec: MobcamStreamVideoCodec
    }

    @Test(arguments: [
        VideoConfigCase(testDescription: "h264", codec: .h264),
        VideoConfigCase(testDescription: "hevc", codec: .hevc),
    ])
    func unpackVideoConfig(testCase: VideoConfigCase) throws {
        let message = packMobcamStreamVideoConfig(codec: testCase.codec,
                                                  width: 1280,
                                                  height: 720,
                                                  configurationRecord: Data([1, 2, 3]))
        let config = try unpackMobcamStreamVideoConfig(Data(message.dropFirst(5)))
        #expect(config.codec == testCase.codec)
        #expect(config.width == 1280)
        #expect(config.height == 720)
        #expect(config.configurationRecord == Data([1, 2, 3]))
    }

    struct VideoFrameCase: CustomTestStringConvertible {
        let testDescription: String
        let isSync: Bool
    }

    @Test(arguments: [
        VideoFrameCase(testDescription: "sync", isSync: true),
        VideoFrameCase(testDescription: "not sync", isSync: false),
    ])
    func unpackVideoFrame(testCase: VideoFrameCase) throws {
        let message = packVideoFrame(0x0102_0304_0506_0708, testCase.isSync, Data([9, 8, 7]))
        let frame = try unpackMobcamStreamVideoFrame(Data(message.dropFirst(5)))
        #expect(frame.presentationTimeStamp == 0x0102_0304_0506_0708)
        #expect(frame.isSync == testCase.isSync)
        #expect(frame.units == Data([9, 8, 7]))
    }

    struct AudioConfigCase: CustomTestStringConvertible {
        let testDescription: String
        let codec: MobcamStreamAudioCodec
        let configurationRecord: Data
    }

    @Test(arguments: [
        AudioConfigCase(testDescription: "aac", codec: .aac, configurationRecord: Data([0x11, 0x90])),
        AudioConfigCase(testDescription: "opus",
                        codec: .opus,
                        configurationRecord: packMobcamStreamOpusHead(sampleRate: 48000, channels: 2)),
    ])
    func unpackAudioConfig(testCase: AudioConfigCase) throws {
        let message = packMobcamStreamAudioConfig(codec: testCase.codec,
                                                  sampleRate: 48000,
                                                  channels: 2,
                                                  configurationRecord: testCase.configurationRecord)
        let config = try unpackMobcamStreamAudioConfig(Data(message.dropFirst(5)))
        #expect(config.codec == testCase.codec)
        #expect(config.sampleRate == 48000)
        #expect(config.channels == 2)
        #expect(config.configurationRecord == testCase.configurationRecord)
    }

    @Test
    func unpackAudioFrame() throws {
        let message = packAudioFrame(42, Data([1, 2]))
        let frame = try unpackMobcamStreamAudioFrame(Data(message.dropFirst(5)))
        #expect(frame.presentationTimeStamp == 42)
        #expect(frame.unit == Data([1, 2]))
    }

    @Test
    func unpackDeviceHello() throws {
        let message = packMobcamStreamDeviceHello(MobcamStreamDeviceInfo(name: "Erik", version: "1.2.3"))
        let info = try unpackMobcamStreamDeviceHello(Data(message.dropFirst(5)))
        #expect(info.name == "Erik")
        #expect(info.version == "1.2.3")
    }

    @Test
    func unpackDeviceHelloBadVersion() {
        var message = packMobcamStreamDeviceHello(MobcamStreamDeviceInfo(name: "Erik", version: "1.2.3"))
        message[5] = mobcamStreamProtocolVersion + 1
        #expect(throws: MobcamStreamProtocolError.self) {
            try unpackMobcamStreamDeviceHello(Data(message.dropFirst(5)))
        }
    }

    struct TruncatedCase: CustomTestStringConvertible {
        let testDescription: String
        let payload: Data
    }

    @Test(arguments: [
        TruncatedCase(testDescription: "empty", payload: Data()),
        TruncatedCase(testDescription: "no record length", payload: Data([0, 0x05, 0x00, 0x02, 0xD0])),
        TruncatedCase(testDescription: "record shorter than length",
                      payload: Data([0, 0x05, 0x00, 0x02, 0xD0, 0, 0, 0, 4, 1, 2])),
    ])
    func unpackVideoConfigTruncated(testCase: TruncatedCase) {
        #expect(throws: (any Error).self) {
            try unpackMobcamStreamVideoConfig(testCase.payload)
        }
    }

    @Test(arguments: [
        TruncatedCase(testDescription: "empty", payload: Data()),
        TruncatedCase(testDescription: "no flags", payload: Data([0, 0, 0, 0, 0, 0, 0, 1])),
    ])
    func unpackVideoFrameTruncated(testCase: TruncatedCase) {
        #expect(throws: (any Error).self) {
            try unpackMobcamStreamVideoFrame(testCase.payload)
        }
    }

    @Test(arguments: [
        TruncatedCase(testDescription: "empty", payload: Data()),
        TruncatedCase(testDescription: "record shorter than length",
                      payload: Data([0, 0, 0, 0xBB, 0x80, 2, 0, 0, 0, 2, 0x11])),
    ])
    func unpackAudioConfigTruncated(testCase: TruncatedCase) {
        #expect(throws: (any Error).self) {
            try unpackMobcamStreamAudioConfig(testCase.payload)
        }
    }

    @Test
    func unpackAudioFrameTruncated() {
        #expect(throws: (any Error).self) {
            try unpackMobcamStreamAudioFrame(Data([0, 0, 0, 1]))
        }
    }

    @Test
    func unpackVideoConfigUnknownCodec() {
        #expect(throws: MobcamStreamProtocolError.self) {
            try unpackMobcamStreamVideoConfig(Data([7, 0x05, 0x00, 0x02, 0xD0, 0, 0, 0, 0]))
        }
    }

    @Test
    func unpackAudioConfigUnknownCodec() {
        #expect(throws: MobcamStreamProtocolError.self) {
            try unpackMobcamStreamAudioConfig(Data([7, 0, 0, 0xBB, 0x80, 2, 0, 0, 0, 0]))
        }
    }

    @Test
    func messageTooBig() {
        let reader = MobcamStreamMessageReader()
        reader.append(Data([MobcamStreamMessageType.videoFrame.rawValue, 0x06, 0x40, 0x00, 0x01]))
        #expect(throws: MobcamStreamProtocolError.self) {
            _ = try reader.read()
        }
    }
}
