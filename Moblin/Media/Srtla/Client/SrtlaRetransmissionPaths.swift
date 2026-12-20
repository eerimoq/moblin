import Foundation

private let lostPathCacheSize = 4096
private let alternateMinimumScoreDivisor = 4

func isSrtRetransmittedDataPacket(packet: Data) -> Bool {
    packet.count >= 16 && isSrtDataPacket(packet: packet) && (packet[packet.startIndex + 4] & 0x04) != 0
}

struct SrtlaLostPathCache {
    private var sequenceNumbers: [UInt32]
    private var paths: [ObjectIdentifier?]

    init() {
        sequenceNumbers = .init(repeating: 0, count: lostPathCacheSize)
        paths = .init(repeating: nil, count: lostPathCacheSize)
    }

    mutating func recordLoss(sn: UInt32, path: ObjectIdentifier) {
        let index = Int(sn % UInt32(lostPathCacheSize))
        sequenceNumbers[index] = sn
        paths[index] = path
    }

    mutating func remove(path: ObjectIdentifier) {
        for index in paths.indices where paths[index] == path {
            paths[index] = nil
        }
    }

    func lostPath(sn: UInt32) -> ObjectIdentifier? {
        let index = Int(sn % UInt32(lostPathCacheSize))
        guard sequenceNumbers[index] == sn else {
            return nil
        }
        return paths[index]
    }
}

struct SrtlaPathCandidate {
    let score: Int
    let stalled: Bool
    let avoided: Bool
}

func selectSrtlaPath<Link>(
    links: [Link],
    candidate: (Link) -> SrtlaPathCandidate
) -> Link? {
    var best: Link?
    var bestScore = -1
    var alternate: Link?
    var alternateScore = -1
    var fallback: Link?
    var fallbackScore = -1
    for link in links {
        let path = candidate(link)
        guard path.score >= 0 else {
            continue
        }
        if path.stalled {
            if path.score > fallbackScore {
                fallback = link
                fallbackScore = path.score
            }
            continue
        }
        if path.score > bestScore {
            best = link
            bestScore = path.score
        }
        if !path.avoided, path.score > alternateScore {
            alternate = link
            alternateScore = path.score
        }
    }
    guard let best else {
        return fallback
    }
    if let alternate, alternateScore * alternateMinimumScoreDivisor >= bestScore {
        return alternate
    }
    return best
}
