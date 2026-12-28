import CoreMedia

let nalUnitStartCode = Data([0x00, 0x00, 0x00, 0x01])

struct NalUnitInfo {
    let startCodeOffset: Int
    let startCodeLength: Int
    let dataLength: Int

    func dataOffset() -> Int {
        startCodeOffset + startCodeLength
    }
}

func getNalUnits(data: Data) -> [NalUnitInfo] {
    var nalUnits: [NalUnitInfo] = []
    parseNalUnits(data) { startCodeIndex, startCodeLength, dataLength in
        nalUnits.append(NalUnitInfo(startCodeOffset: startCodeIndex,
                                    startCodeLength: startCodeLength,
                                    dataLength: dataLength))
    }
    return nalUnits
}

func addNalUnitStartCodes(_ data: inout Data) {
    var index = 0
    while index + 3 < data.count {
        let length = data.getFourBytesBe(offset: index)
        data.replaceSubrange(index ..< index + 4, with: nalUnitStartCode)
        index += Int(length) + 4
    }
}

func removeNalUnitStartCodes(_ data: inout Data, _ nalUnits: [NalUnitInfo]) {
    var numberOfThreeBytesStartCodes = nalUnits.count(where: { $0.startCodeLength != 4 })
    if numberOfThreeBytesStartCodes == 0 {
        for nalUnit in nalUnits {
            data.replaceSubrange(nalUnit.startCodeOffset ..< nalUnit.startCodeOffset + 4,
                                 with: Int32(nalUnit.dataLength).bigEndian.data)
        }
    } else {
        data += Data(count: numberOfThreeBytesStartCodes)
        var endOffset = data.count
        for nalUnit in nalUnits {
            let dataOffset = nalUnit.dataOffset()
            if numberOfThreeBytesStartCodes > 0,
               // Require iOS 18 and later for now.
               #available(iOS 18, *)
            {
                data.moveSubranges(.init(dataOffset ..< dataOffset + nalUnit.dataLength), to: endOffset)
            }
            endOffset -= nalUnit.dataLength
            data.replaceSubrange(endOffset - 4 ..< endOffset, with: Int32(nalUnit.dataLength).bigEndian.data)
            endOffset -= 4
            if nalUnit.startCodeLength != 4 {
                numberOfThreeBytesStartCodes -= 1
            }
        }
    }
}

// Some RTMP cameras, for example Canon PowerShot V1, send each frame as one length followed by
// NAL units separated by start codes, instead of one length per NAL unit. Only frames that begin
// with a start code right after the length are detected, which costs nothing for other cameras.
// A possible improvement is to do as FFmpeg and split on start codes anywhere within each length,
// at the cost of scanning every frame from every camera.
func removeLengthPrefixedNalUnitStartCodes(data: Data, offset: Int) -> Data? {
    guard data.count > offset + 8,
          data[offset + 4] == 0,
          data[offset + 5] == 0,
          data[offset + 6] == 1 || (data[offset + 6] == 0 && data[offset + 7] == 1)
    else {
        return nil
    }
    var payload = data.subdata(in: offset + 4 ..< data.count)
    removeNalUnitStartCodes(&payload, getNalUnits(data: payload))
    return payload
}

protocol NalUnit {
    init?(data: Data, offset: Int)
}

func readH264NalUnits(data: Data, nalUnits: [NalUnitInfo], filter: [AvcNalUnitType]) -> [AvcNalUnit] {
    readNalUnits(data, nalUnits) { byte in
        filter.contains(AvcNalUnitType(rawValue: byte & 0x1F) ?? .unspec)
    }
}

func readH265NalUnits(data: Data, nalUnits: [NalUnitInfo], filter: [HevcNalUnitType]) -> [HevcNalUnit] {
    readNalUnits(data, nalUnits) { byte in
        filter.contains(HevcNalUnitType(rawValue: (byte & 0x7E) >> 1) ?? .unspec)
    }
}

private func readNalUnits<TNalUnit: NalUnit>(_ data: Data,
                                             _ nalUnits: [NalUnitInfo],
                                             _ filter: (UInt8) -> Bool) -> [TNalUnit]
{
    var units: [TNalUnit] = []
    for nalUnit in nalUnits {
        let dataOffset = nalUnit.dataOffset()
        if filter(data[dataOffset]), let nalUnit = TNalUnit(
            data: data.subdata(in: dataOffset ..< dataOffset + nalUnit.dataLength),
            offset: 0
        ) {
            units.append(nalUnit)
        }
    }
    return units
}

private func parseNalUnits(_ data: Data, _ onNalUnit: (Int, Int, Int) -> Void) {
    var lastIndexOf = data.count - 1
    var index = lastIndexOf - 2
    while index >= 0 {
        guard data[index] <= 1 else {
            index -= 3
            continue
        }
        guard data[index + 2] == 1, data[index + 1] == 0, data[index] == 0 else {
            index -= 1
            continue
        }
        let startCodeLength = index - 1 >= 0 && data[index - 1] == 0 ? 4 : 3
        let dataLength = lastIndexOf - index - 2
        guard dataLength > 0 else {
            index -= 1
            continue
        }
        let startCodeIndex = index + 3 - startCodeLength
        onNalUnit(startCodeIndex, startCodeLength, dataLength)
        lastIndexOf = startCodeIndex - 1
        index = lastIndexOf
    }
}
