import Foundation
@testable import Moblin
import Testing

private func makeDevice(deviceId: Int, serial: String, connectionType: String?) -> [String: Any] {
    var properties: [String: Any] = ["SerialNumber": serial]
    if let connectionType {
        properties["ConnectionType"] = connectionType
    }
    return ["DeviceID": deviceId, "Properties": properties]
}

private func makeReplyHeader(size: UInt32) -> Data {
    let writer = ByteWriter()
    writer.writeUInt32Le(size)
    writer.writeUInt32Le(1)
    writer.writeUInt32Le(8)
    writer.writeUInt32Le(1)
    return writer.data
}

struct UsbmuxSuite {
    @Test
    func packRequestHeader() throws {
        let request = try packUsbmuxRequest(tag: 7, body: createUsbmuxRequest(messageType: "ListDevices"))
        let reader = ByteReader(data: request)
        #expect(try reader.readUInt32Le() == UInt32(request.count))
        #expect(try reader.readUInt32Le() == 1)
        #expect(try reader.readUInt32Le() == 8)
        #expect(try reader.readUInt32Le() == 7)
    }

    @Test
    func packRequestBody() throws {
        let request = try packUsbmuxRequest(tag: 1, body: createUsbmuxRequest(messageType: "ListDevices"))
        let body = try unpackUsbmuxReply(payload: request.subdata(in: 16 ..< request.count))
        #expect(body["MessageType"] as? String == "ListDevices")
        #expect(body["kLibUSBMuxVersion"] as? Int == 3)
    }

    @Test
    func connectRequestPortIsBigEndian() {
        let request = createUsbmuxConnectRequest(deviceId: 5, port: 7790)
        #expect(request["MessageType"] as? String == "Connect")
        #expect(request["DeviceID"] as? Int == 5)
        #expect(request["PortNumber"] as? Int == 0x6E1E)
    }

    struct ReplySizeCase: CustomTestStringConvertible {
        let testDescription: String
        let size: UInt32
        let payloadSize: Int?
    }

    @Test(arguments: [
        ReplySizeCase(testDescription: "header only", size: 16, payloadSize: 0),
        ReplySizeCase(testDescription: "with payload", size: 116, payloadSize: 100),
        ReplySizeCase(testDescription: "smaller than header", size: 15, payloadSize: nil),
        ReplySizeCase(testDescription: "too big", size: 4 * 1024 * 1024 + 1, payloadSize: nil),
    ])
    func replyPayloadSize(testCase: ReplySizeCase) {
        #expect((try? unpackUsbmuxReplyPayloadSize(header: makeReplyHeader(size: testCase.size)))
            == testCase.payloadSize)
    }

    @Test
    func deviceListKeepsUsbDevices() {
        let reply: [String: Any] = ["DeviceList": [
            makeDevice(deviceId: 1, serial: "usb", connectionType: "USB"),
            makeDevice(deviceId: 2, serial: "network", connectionType: "Network"),
            makeDevice(deviceId: 3, serial: "unknown", connectionType: nil),
            ["DeviceID": 4],
        ]]
        #expect(parseUsbmuxDeviceList(reply: reply) == [
            UsbmuxDevice(deviceId: 1, serial: "usb"),
            UsbmuxDevice(deviceId: 3, serial: "unknown"),
        ])
    }

    @Test
    func deviceListMissing() {
        #expect(parseUsbmuxDeviceList(reply: [:]).isEmpty)
    }

    struct ReplySuccessCase: CustomTestStringConvertible {
        let testDescription: String
        let reply: [String: Int]
        let success: Bool
    }

    @Test(arguments: [
        ReplySuccessCase(testDescription: "number zero", reply: ["Number": 0], success: true),
        ReplySuccessCase(testDescription: "connection refused", reply: ["Number": 3], success: false),
        ReplySuccessCase(testDescription: "no number", reply: [:], success: false),
    ])
    func replySuccess(testCase: ReplySuccessCase) {
        #expect(isUsbmuxReplySuccess(reply: testCase.reply) == testCase.success)
    }
}
