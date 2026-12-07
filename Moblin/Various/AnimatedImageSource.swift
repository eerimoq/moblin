import Foundation
import ImageIO

private func frameDuration(source: CGImageSource, index: Int) -> Double {
    var duration = 0.1
    if let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] {
        for (dictionary, unclampedDelayTime, delayTime) in [
            (
                kCGImagePropertyGIFDictionary,
                kCGImagePropertyGIFUnclampedDelayTime,
                kCGImagePropertyGIFDelayTime
            ),
            (
                kCGImagePropertyWebPDictionary,
                kCGImagePropertyWebPUnclampedDelayTime,
                kCGImagePropertyWebPDelayTime
            ),
            (
                kCGImagePropertyPNGDictionary,
                kCGImagePropertyAPNGUnclampedDelayTime,
                kCGImagePropertyAPNGDelayTime
            ),
        ] {
            guard let container = properties[dictionary] as? [CFString: Any] else {
                continue
            }
            if let value = container[unclampedDelayTime] as? Double {
                duration = value
                break
            } else if let value = container[delayTime] as? Double {
                duration = value
                break
            }
        }
    }
    if duration < 0.011 {
        duration = 0.1
    }
    return duration
}

final class AnimatedImageSource: @unchecked Sendable {
    private let source: CGImageSource
    let size: CGSize
    let durations: [Double]

    init?(data: Data) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let frameCount = CGImageSourceGetCount(source)
        guard frameCount > 0,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Double,
              let height = properties[kCGImagePropertyPixelHeight] as? Double,
              width > 0,
              height > 0
        else {
            return nil
        }
        self.source = source
        size = CGSize(width: width, height: height)
        durations = (0 ..< frameCount).map { frameDuration(source: source, index: $0) }
    }

    var frameCount: Int {
        durations.count
    }

    func frame(at index: Int) -> CGImage? {
        CGImageSourceCreateImageAtIndex(source,
                                        index,
                                        [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}
