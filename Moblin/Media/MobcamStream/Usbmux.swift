import Foundation
import Network

private let usbmuxdPath = "/var/run/usbmuxd"
private let usbmuxHeaderSize = 16
private let usbmuxMaximumReplySize = 4 * 1024 * 1024
private let usbmuxVersionPlist: UInt32 = 1
private let usbmuxTypePlist: UInt32 = 8

struct UsbmuxDevice: Equatable {
    let deviceId: Int
    let serial: String
}

enum UsbmuxError: Error {
    case encode
    case decode
    case replyTooBig(Int)
}

func createUsbmuxRequest(messageType: String) -> [String: Any] {
    [
        "ClientVersionString": "moblin",
        "ProgName": "moblin",
        "kLibUSBMuxVersion": 3,
        "MessageType": messageType,
    ]
}

func createUsbmuxConnectRequest(deviceId: Int, port: UInt16) -> [String: Any] {
    var request = createUsbmuxRequest(messageType: "Connect")
    request["DeviceID"] = deviceId
    request["PortNumber"] = Int(port.bigEndian)
    return request
}

func packUsbmuxRequest(tag: UInt32, body: [String: Any]) throws -> Data {
    guard let plist = try? PropertyListSerialization.data(fromPropertyList: body, format: .xml, options: 0)
    else {
        throw UsbmuxError.encode
    }
    let writer = ByteWriter()
    writer.writeUInt32Le(UInt32(usbmuxHeaderSize + plist.count))
    writer.writeUInt32Le(usbmuxVersionPlist)
    writer.writeUInt32Le(usbmuxTypePlist)
    writer.writeUInt32Le(tag)
    writer.writeBytes(plist)
    return writer.data
}

func unpackUsbmuxReplyPayloadSize(header: Data) throws -> Int {
    let size = try Int(ByteReader(data: header).readUInt32Le())
    guard size >= usbmuxHeaderSize else {
        throw UsbmuxError.decode
    }
    guard size <= usbmuxMaximumReplySize else {
        throw UsbmuxError.replyTooBig(size)
    }
    return size - usbmuxHeaderSize
}

func unpackUsbmuxReply(payload: Data) throws -> [String: Any] {
    guard let reply = try? PropertyListSerialization.propertyList(from: payload, format: nil),
          let reply = reply as? [String: Any]
    else {
        throw UsbmuxError.decode
    }
    return reply
}

func parseUsbmuxDeviceList(reply: [String: Any]) -> [UsbmuxDevice] {
    guard let devices = reply["DeviceList"] as? [[String: Any]] else {
        return []
    }
    return devices.compactMap { device in
        guard let deviceId = device["DeviceID"] as? Int,
              let properties = device["Properties"] as? [String: Any],
              let serial = properties["SerialNumber"] as? String
        else {
            return nil
        }
        if let connectionType = properties["ConnectionType"] as? String, connectionType != "USB" {
            return nil
        }
        return UsbmuxDevice(deviceId: deviceId, serial: serial)
    }
}

func isUsbmuxReplySuccess(reply: [String: Any]) -> Bool {
    reply["Number"] as? Int == 0
}

class UsbmuxClient: @unchecked Sendable {
    private let connection: NWConnection
    private let queue: DispatchQueue
    private var nextTag: UInt32 = 0
    private var onFailed: (@Sendable () -> Void)?

    init(queue: DispatchQueue) {
        self.queue = queue
        connection = NWConnection(to: .unix(path: usbmuxdPath), using: .tcp)
    }

    func start(onReady: @escaping @Sendable () -> Void, onFailed: @escaping @Sendable () -> Void) {
        self.onFailed = onFailed
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                onReady()
            case .waiting, .failed:
                self?.failed()
            default:
                break
            }
        }
        connection.start(queue: queue)
    }

    func cancel() {
        onFailed = nil
        connection.stateUpdateHandler = nil
        connection.cancel()
    }

    func request(_ body: [String: Any], onReply: @escaping @Sendable ([String: Any]) -> Void) {
        nextTag += 1
        guard let request = try? packUsbmuxRequest(tag: nextTag, body: body) else {
            failed()
            return
        }
        connection.send(content: request, completion: .idempotent)
        receive(size: usbmuxHeaderSize) { [weak self] header in
            guard let self else {
                return
            }
            guard let payloadSize = try? unpackUsbmuxReplyPayloadSize(header: header) else {
                failed()
                return
            }
            receive(size: payloadSize) { [weak self] payload in
                guard let reply = try? unpackUsbmuxReply(payload: payload) else {
                    self?.failed()
                    return
                }
                onReply(reply)
            }
        }
    }

    func takeConnection() -> NWConnection {
        onFailed = nil
        connection.stateUpdateHandler = nil
        return connection
    }

    private func receive(size: Int, onComplete: @escaping @Sendable (Data) -> Void) {
        connection.receive(minimumIncompleteLength: size, maximumLength: size) { [weak self] data, _, _, _ in
            guard let data, data.count == size else {
                self?.failed()
                return
            }
            onComplete(data)
        }
    }

    private func failed() {
        let onFailed = onFailed
        cancel()
        onFailed?()
    }
}

func listUsbmuxDevices(onCompleted: @escaping @Sendable ([UsbmuxDevice]) -> Void) {
    let queue = DispatchQueue.main
    let client = UsbmuxClient(queue: queue)
    client.start(onReady: {
        client.request(createUsbmuxRequest(messageType: "ListDevices")) { reply in
            client.cancel()
            onCompleted(parseUsbmuxDeviceList(reply: reply))
        }
    }, onFailed: {
        onCompleted([])
    })
}
