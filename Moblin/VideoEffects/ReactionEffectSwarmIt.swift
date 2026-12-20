import CoreGraphics
import UIKit
import Vision

let reactionEffectSwarmItDuration = 8.0
private let numberOfDrones = 20
private let spawnDuration = 3.0
private let scatterDuration = 1.5
private let droneImageWidth = 160
private let droneImageHeight = 100

private struct ReactionEffectSwarmItDrone {
    let label: ReactionEffectSpriteImage?
    let spawnTime: Double
    let orbitRadius: Double
    let phase: Double
    let speed: Double
    let bobPhase: Double
}

private struct ReactionEffectSwarmItHead {
    let center: CGPoint
    let faceWidth: Double
}

struct ReactionEffectSwarmItDroneImages {
    let facingRight: [ReactionEffectSpriteImage]
    let facingLeft: [ReactionEffectSpriteImage]
}

private func drawRotor(_ context: CGContext, _ centerX: Double, _ bladeAngle: Double) {
    let disc = CGRect(x: centerX - 26, y: 72, width: 52, height: 8)
    context.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.3)
    context.fillEllipse(in: disc)
    let bladeLength = 24 * abs(cos(bladeAngle))
    context.setStrokeColor(red: 1, green: 1, blue: 1, alpha: 0.9)
    context.setLineWidth(4)
    context.move(to: CGPoint(x: centerX - bladeLength, y: 76))
    context.addLine(to: CGPoint(x: centerX + bladeLength, y: 76))
    context.strokePath()
}

private func drawDrone(_ context: CGContext, _ bladeAngle: Double) {
    context.setLineCap(.round)
    context.setStrokeColor(red: 0.45, green: 0.45, blue: 0.5, alpha: 1)
    context.setLineWidth(4)
    context.move(to: CGPoint(x: 64, y: 40))
    context.addLine(to: CGPoint(x: 58, y: 14))
    context.move(to: CGPoint(x: 92, y: 40))
    context.addLine(to: CGPoint(x: 98, y: 14))
    context.move(to: CGPoint(x: 46, y: 14))
    context.addLine(to: CGPoint(x: 70, y: 14))
    context.move(to: CGPoint(x: 86, y: 14))
    context.addLine(to: CGPoint(x: 110, y: 14))
    context.strokePath()
    context.setFillColor(red: 0.25, green: 0.25, blue: 0.28, alpha: 1)
    context.fill(CGRect(x: 22, y: 54, width: 116, height: 7))
    context.fill(CGRect(x: 26, y: 61, width: 8, height: 12))
    context.fill(CGRect(x: 126, y: 61, width: 8, height: 12))
    drawRotor(context, 30, bladeAngle)
    drawRotor(context, 130, bladeAngle + .pi / 2)
    let body = CGPath(roundedRect: CGRect(x: 50, y: 38, width: 60, height: 26),
                      cornerWidth: 10,
                      cornerHeight: 10,
                      transform: nil)
    context.addPath(body)
    context.setFillColor(red: 0.15, green: 0.15, blue: 0.18, alpha: 1)
    context.fillPath()
    context.addPath(body)
    context.setStrokeColor(red: 0.6, green: 0.6, blue: 0.65, alpha: 1)
    context.setLineWidth(3)
    context.strokePath()
    context.setFillColor(red: 0.1, green: 0.1, blue: 0.12, alpha: 1)
    context.fillEllipse(in: CGRect(x: 98, y: 30, width: 16, height: 16))
    context.setFillColor(red: 0.2, green: 0.9, blue: 1, alpha: 1)
    context.fillEllipse(in: CGRect(x: 104, y: 34, width: 8, height: 8))
    context.fillEllipse(in: CGRect(x: 56, y: 47, width: 6, height: 6))
}

private func makeDroneImages(facingLeft: Bool) -> [ReactionEffectSpriteImage] {
    [0.0, 45.0, 90.0, 135.0].compactMap { degrees in
        guard let context = CGContext(
            data: nil,
            width: droneImageWidth,
            height: droneImageHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        if facingLeft {
            context.translateBy(x: Double(droneImageWidth), y: 0)
            context.scaleBy(x: -1, y: 1)
        }
        drawDrone(context, degrees * .pi / 180)
        guard let image = context.makeImage() else {
            return nil
        }
        return ReactionEffectSpriteImage(image: image)
    }
}

func makeReactionEffectSwarmItDroneImages() -> ReactionEffectSwarmItDroneImages {
    ReactionEffectSwarmItDroneImages(facingRight: makeDroneImages(facingLeft: false),
                                     facingLeft: makeDroneImages(facingLeft: true))
}

func makeReactionEffectSwarmItLabelImage(name: String) -> ReactionEffectSpriteImage? {
    let text = name.count > 16 ? String(name.prefix(15)) + "…" : name
    let font = UIFont.systemFont(ofSize: 64, weight: .bold)
    let outline = NSAttributedString(string: text, attributes: [
        .font: font,
        .strokeColor: UIColor.black,
        .strokeWidth: 14.0,
    ])
    let fill = NSAttributedString(string: text, attributes: [
        .font: font,
        .foregroundColor: UIColor.white,
    ])
    let textSize = fill.size()
    guard textSize.width > 0, textSize.height > 0 else {
        return nil
    }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = false
    format.preferredRange = .standard
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: textSize.width.rounded(.up) + 12,
                                                        height: textSize.height.rounded(.up) + 12),
                                           format: format)
    let image = renderer.image { context in
        context.cgContext.setLineJoin(.round)
        outline.draw(at: CGPoint(x: 6, y: 6))
        fill.draw(at: CGPoint(x: 6, y: 6))
    }
    guard let cgImage = image.cgImage else {
        return nil
    }
    return ReactionEffectSpriteImage(image: cgImage)
}

private func makeHead(_ detection: VNFaceObservation, _ imageSize: CGSize) -> ReactionEffectSwarmItHead? {
    guard let rotationAngle = detection.calcFaceAngle(imageSize: imageSize),
          let faceBoundingBox = detection.stableBoundingBox(imageSize: imageSize,
                                                            rotationAngle: rotationAngle),
          faceBoundingBox.width > 0
    else {
        return nil
    }
    let center = CGPoint(x: faceBoundingBox.midX, y: faceBoundingBox.midY + 0.35 * faceBoundingBox.width)
    return ReactionEffectSwarmItHead(center: rotatePoint(point: center, alpha: rotationAngle),
                                     faceWidth: faceBoundingBox.width)
}

final class ReactionEffectSwarmIt: ReactionEffectAnimation {
    private let droneImages: ReactionEffectSwarmItDroneImages
    private let drones: [ReactionEffectSwarmItDrone]
    private var head: ReactionEffectSwarmItHead?
    private var basePresentationTimeStamp: Double?
    private var latestPresentationTimeStamp = 0.0
    private var frameNumber = 0
    private var done = false

    init(droneImages: ReactionEffectSwarmItDroneImages, labels: [ReactionEffectSpriteImage]) {
        self.droneImages = droneImages
        let labels = labels.prefix(numberOfDrones)
        var labelsBySlot: [Int: ReactionEffectSpriteImage] = [:]
        for (index, label) in labels.enumerated() {
            labelsBySlot[index * numberOfDrones / labels.count] = label
        }
        drones = (0 ..< numberOfDrones).map { index in
            let slot = index * 7 % numberOfDrones
            return ReactionEffectSwarmItDrone(
                label: labelsBySlot[slot],
                spawnTime: spawnDuration * Double(index) / Double(numberOfDrones),
                orbitRadius: Double.random(in: 1.1 ... 1.9),
                phase: 2 * .pi * Double(slot) / Double(numberOfDrones) + Double.random(in: -0.1 ... 0.1),
                speed: Double.random(in: 0.92 ... 1.08),
                bobPhase: Double.random(in: 0 ..< 2 * .pi)
            )
        }
    }

    func isDone() -> Bool {
        done
    }

    func update(_ presentationTimeStamp: Double,
                _ detections: [VNFaceObservation],
                _ imageSize: CGSize) -> [ReactionEffectSprite]
    {
        if basePresentationTimeStamp == nil {
            basePresentationTimeStamp = presentationTimeStamp
            latestPresentationTimeStamp = presentationTimeStamp
        }
        let timeDelta = min(max(presentationTimeStamp - latestPresentationTimeStamp, 0), 0.1)
        latestPresentationTimeStamp = presentationTimeStamp
        frameNumber += 1
        let elapsed = presentationTimeStamp - basePresentationTimeStamp!
        guard elapsed < reactionEffectSwarmItDuration else {
            done = true
            return []
        }
        updateHead(detections, imageSize, timeDelta)
        guard let head, !droneImages.facingRight.isEmpty, !droneImages.facingLeft.isEmpty else {
            return []
        }
        let droneWidth = max(0.55 * head.faceWidth, 0.1 * imageSize.height)
        let labelHeight = max(0.17 * head.faceWidth, 0.032 * imageSize.height)
        var sprites: [ReactionEffectSprite] = []
        for drone in drones {
            guard let center = calcDroneCenter(drone, head, elapsed),
                  let nextCenter = calcDroneCenter(drone, head, elapsed + 0.05)
            else {
                continue
            }
            let images = nextCenter.x < center.x ? droneImages.facingLeft : droneImages.facingRight
            let spawnScale = min((elapsed - drone.spawnTime) / 0.3, 1)
            let width = droneWidth * spawnScale
            let height = width * Double(droneImageHeight) / Double(droneImageWidth)
            let droneRect = CGRect(
                x: center.x - width / 2,
                y: center.y - height / 2,
                width: width,
                height: height
            )
            sprites.append(ReactionEffectSprite(image: images[frameNumber % images.count], rect: droneRect))
            if let label = drone.label {
                let scaledLabelHeight = labelHeight * spawnScale
                let labelWidth = scaledLabelHeight * label.width / label.height
                sprites.append(ReactionEffectSprite(
                    image: label,
                    rect: CGRect(x: center.x - labelWidth / 2,
                                 y: droneRect.minY - scaledLabelHeight,
                                 width: labelWidth,
                                 height: scaledLabelHeight)
                ))
            }
        }
        return sprites
    }

    private func updateHead(_ detections: [VNFaceObservation], _ imageSize: CGSize, _ timeDelta: Double) {
        guard let newHead = detections.compactMap({ makeHead($0, imageSize) })
            .max(by: { $0.faceWidth < $1.faceWidth })
        else {
            return
        }
        guard let oldHead = head else {
            head = newHead
            return
        }
        let centerFactor = 1 - exp(-timeDelta / 0.1)
        let faceWidthFactor = 1 - exp(-timeDelta / 0.5)
        head = ReactionEffectSwarmItHead(
            center: CGPoint(x: oldHead.center.x + centerFactor * (newHead.center.x - oldHead.center.x),
                            y: oldHead.center.y + centerFactor * (newHead.center.y - oldHead.center.y)),
            faceWidth: oldHead.faceWidth + faceWidthFactor * (newHead.faceWidth - oldHead.faceWidth)
        )
    }

    private func calcDroneCenter(_ drone: ReactionEffectSwarmItDrone,
                                 _ head: ReactionEffectSwarmItHead,
                                 _ elapsed: Double) -> CGPoint?
    {
        let age = elapsed - drone.spawnTime
        guard age >= 0 else {
            return nil
        }
        let startSpeed = 0.8
        let endSpeed = 3.0
        let angle = drone.phase + drone.speed * (startSpeed * age + (endSpeed - startSpeed) * age * age /
            (2 * reactionEffectSwarmItDuration))
        let scatterProgress = max(elapsed - (reactionEffectSwarmItDuration - scatterDuration), 0) /
            scatterDuration
        let radius = head.faceWidth * (drone.orbitRadius + 6 * scatterProgress * scatterProgress)
        let bob = 0.08 * head.faceWidth * sin(2 * elapsed + drone.bobPhase)
        return CGPoint(x: head.center.x + radius * cos(angle),
                       y: head.center.y + 0.75 * radius * sin(angle) + bob)
    }
}
