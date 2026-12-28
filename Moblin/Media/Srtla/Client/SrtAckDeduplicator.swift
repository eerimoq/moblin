import Foundation

struct SrtAckDeduplicator {
    private var latestNumber: UInt32?
    private var latestSn: UInt32?

    mutating func isDuplicate(number: UInt32, sn: UInt32) -> Bool {
        if number != 0 {
            if let latestNumber, !isSrtSnAcked(sn: latestNumber, ackSn: number) {
                return true
            }
            latestNumber = number
            if isNewerSn(sn: sn) {
                latestSn = sn
            }
            return false
        } else {
            guard isNewerSn(sn: sn) else {
                return true
            }
            latestSn = sn
            return false
        }
    }

    private func isNewerSn(sn: UInt32) -> Bool {
        guard let latestSn else {
            return true
        }
        return isSrtSnAcked(sn: latestSn, ackSn: sn)
    }
}
