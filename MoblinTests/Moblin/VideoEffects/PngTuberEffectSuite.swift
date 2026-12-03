import CoreGraphics
import Foundation
@testable import Moblin
import Testing
import UIKit

struct PngTuberTestLayer: Sendable {
    let width: Int
    let height: Int
    let costumeLayers: [Int]
}

private func makePng(width: Int, height: Int) -> Data {
    let context = CGContext(data: nil,
                            width: width,
                            height: height,
                            bitsPerComponent: 8,
                            bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    return UIImage(cgImage: context.makeImage()!).pngData()!
}

private func makeModel(_ layers: [PngTuberTestLayer]) -> URL {
    var model: [String: [String: Any]] = [:]
    for (index, layer) in layers.enumerated() {
        model[String(index)] = [
            "costumeLayers": String(describing: layer.costumeLayers),
            "identification": index,
            "imageData": makePng(width: layer.width, height: layer.height).base64EncodedString(),
            "offset": "Vector2(0, 0)",
            "parentId": NSNull(),
            "pos": "Vector2(0, 0)",
            "showBlink": 0,
            "showTalk": 0,
            "zindex": index,
        ]
    }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).save")
    try! JSONSerialization.data(withJSONObject: model).write(to: url)
    return url
}

private let costume1 = [1, 0, 0, 0, 0, 0, 0, 0, 0, 0]
private let costume2 = [0, 1, 0, 0, 0, 0, 0, 0, 0, 0]

struct PngTuberContentSizeCase: CustomTestStringConvertible, Sendable {
    let name: String
    let layers: [PngTuberTestLayer]
    let expected: CGSize?

    var testDescription: String {
        name
    }
}

struct PngTuberEffectSuite {
    @Test(arguments: [
        PngTuberContentSizeCase(name: "Single layer",
                                layers: [PngTuberTestLayer(width: 300, height: 400, costumeLayers: costume1)],
                                expected: CGSize(width: 300, height: 400)),
        PngTuberContentSizeCase(name: "Largest width and height of layers",
                                layers: [
                                    PngTuberTestLayer(width: 300, height: 100, costumeLayers: costume1),
                                    PngTuberTestLayer(width: 200, height: 500, costumeLayers: costume1),
                                ],
                                expected: CGSize(width: 300, height: 500)),
        PngTuberContentSizeCase(name: "Other costume layers ignored",
                                layers: [
                                    PngTuberTestLayer(width: 300, height: 300, costumeLayers: costume1),
                                    PngTuberTestLayer(width: 900, height: 900, costumeLayers: costume2),
                                ],
                                expected: CGSize(width: 300, height: 300)),
        PngTuberContentSizeCase(name: "No layers in costume",
                                layers: [PngTuberTestLayer(width: 300, height: 300, costumeLayers: costume2)],
                                expected: nil),
    ])
    func contentSize(testCase: PngTuberContentSizeCase) {
        let model = makeModel(testCase.layers)
        defer {
            try? FileManager.default.removeItem(at: model)
        }
        #expect(PngTuberEffect(model: model, costume: 1).contentSize == testCase.expected)
    }
}
