import Foundation

private let djiTechnologyCoLtd = Data([0xAA, 0x08])
private let xtraLtd = Data([0xAA, 0xF7])
private let djiDeviceModelOsmoAction2 = Data([0x10, 0x00])
private let djiDeviceModelOsmoAction3 = Data([0x12, 0x00])
private let djiDeviceModelOsmoAction4 = Data([0x14, 0x00])
private let djiDeviceModelOsmoAction5Pro = Data([0x15, 0x00])
private let djiDeviceModelOsmo360 = Data([0x17, 0x00])
private let djiDeviceModelOsmoAction6 = Data([0x18, 0x00])
private let djiDeviceModelOsmoAction6Variant = Data([0x18, 0x01])
private let djiDeviceModelOsmoPocket3 = Data([0x20, 0x00])
private let djiDeviceModelOsmoPocket4 = Data([0x21, 0x00])
private let djiDeviceModelNone = Data([0x00, 0x00])
private let djiProductTypeOsmoPocket4Pro = Data([0xDA, 0x00])

func djiModelFromManufacturerData(data: Data) -> SettingsDjiDeviceModel {
    guard data.count >= 4 else {
        return .unknown
    }
    switch data[2 ... 3] {
    case djiDeviceModelOsmoAction2:
        return .osmoAction2
    case djiDeviceModelOsmoAction3:
        return .osmoAction3
    case djiDeviceModelOsmoAction4:
        return .osmoAction4
    case djiDeviceModelOsmoPocket3:
        return .osmoPocket3
    case djiDeviceModelOsmoPocket4:
        return .osmoPocket4
    case djiDeviceModelOsmoAction5Pro:
        return .osmoAction5Pro
    case djiDeviceModelOsmo360:
        return .osmo360
    case djiDeviceModelOsmoAction6, djiDeviceModelOsmoAction6Variant:
        return .osmoAction6
    case djiDeviceModelNone:
        return fromNoneDevice(data: data)
    default:
        return .unknown
    }
}

func isDjiDevice(manufacturerData: Data) -> Bool {
    let companyId = manufacturerData.prefix(2)
    return companyId == djiTechnologyCoLtd || companyId == xtraLtd
}

private func fromNoneDevice(data: Data) -> SettingsDjiDeviceModel {
    guard data.count >= 14 else {
        return .unknown
    }
    switch data[12 ... 13] {
    case djiProductTypeOsmoPocket4Pro:
        return .osmoPocket4Pro
    default:
        return .unknown
    }
}
