import CoreGraphics
import Vision

let reactionEffectDragonDuration = 6.0

struct ReactionEffectDragonMouth {
    let center: CGPoint
    let width: Double
    let height: Double
    let direction: CGPoint
    let faceWidth: Double
    let intensity: Double
    let ears: [CGPoint]
}

private struct ReactionEffectDragonParticle {
    var position: CGPoint
    var velocity: CGPoint
    var age: Double
    let lifetime: Double
    let startRadius: Double
    let endRadius: Double
    let lift: Double
}

private struct ReactionEffectDragonColor {
    let red: Double
    let green: Double
    let blue: Double
}

private let fireColors = [
    (0.0, ReactionEffectDragonColor(red: 1.0, green: 0.95, blue: 0.65)),
    (0.12, ReactionEffectDragonColor(red: 1.0, green: 0.75, blue: 0.2)),
    (0.35, ReactionEffectDragonColor(red: 1.0, green: 0.4, blue: 0.05)),
    (1.0, ReactionEffectDragonColor(red: 0.6, green: 0.08, blue: 0.02)),
]

private func makeFireColor(_ progress: Double) -> ReactionEffectDragonColor {
    for index in 1 ..< fireColors.count where progress <= fireColors[index].0 {
        let (fromProgress, from) = fireColors[index - 1]
        let (toProgress, to) = fireColors[index]
        let factor = (progress - fromProgress) / (toProgress - fromProgress)
        return ReactionEffectDragonColor(red: from.red + (to.red - from.red) * factor,
                                         green: from.green + (to.green - from.green) * factor,
                                         blue: from.blue + (to.blue - from.blue) * factor)
    }
    return fireColors.last!.1
}

private func makeGradient(_ color: ReactionEffectDragonColor) -> CGGradient {
    let components = [
        color.red, color.green, color.blue, 1.0,
        color.red, color.green, color.blue, 0.35,
        color.red, color.green, color.blue, 0.0,
    ].map { CGFloat($0) }
    return CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(),
                      colorComponents: components,
                      locations: [0, 0.5, 1],
                      count: 3)!
}

private func makeFireGradients() -> [CGGradient] {
    (0 ..< 16).map { makeGradient(makeFireColor(Double($0) / 15)) }
}

private func makeEars(_ detection: VNFaceObservation,
                      _ imageSize: CGSize,
                      _ down: CGPoint) -> [CGPoint]
{
    guard let faceContour = detection.landmarks?.faceContour?.pointsInImage(imageSize: imageSize),
          let first = faceContour.first,
          let last = faceContour.last,
          faceContour.count > 1
    else {
        return []
    }
    let outward = CGPoint(x: 0.08 * (first.x - last.x), y: 0.08 * (first.y - last.y))
    return [
        CGPoint(x: first.x + outward.x + down.x, y: first.y + outward.y + down.y),
        CGPoint(x: last.x - outward.x + down.x, y: last.y - outward.y + down.y),
    ]
}

private func calcPolygonArea(_ points: [CGPoint]) -> Double {
    var area = 0.0
    for index in points.indices {
        let from = points[index]
        let to = points[(index + 1) % points.count]
        area += from.x * to.y - to.x * from.y
    }
    return abs(area) / 2
}

private func makeReactionEffectDragonMouth(_ detection: VNFaceObservation,
                                           _ imageSize: CGSize) -> ReactionEffectDragonMouth?
{
    guard let rotationAngle = detection.calcFaceAngle(imageSize: imageSize),
          let faceBoundingBox = detection.stableBoundingBox(imageSize: imageSize,
                                                            rotationAngle: rotationAngle),
          let innerLips = detection.landmarks?.innerLips?.pointsInImage(imageSize: imageSize),
          innerLips.count > 2,
          faceBoundingBox.width > 0
    else {
        return nil
    }
    let rotatedInnerLips = rotateFace(allPoints: innerLips, rotationAngle: -rotationAngle)
    let minX = rotatedInnerLips.map(\.x).min()!
    let maxX = rotatedInnerLips.map(\.x).max()!
    let width = maxX - minX
    guard width > 0 else {
        return nil
    }
    let opening = calcPolygonArea(innerLips) / width / faceBoundingBox.width
    let intensity = min(max((opening - 0.04) / 0.2, 0), 1)
    let center = CGPoint(x: innerLips.map(\.x).reduce(0, +) / Double(innerLips.count),
                         y: innerLips.map(\.y).reduce(0, +) / Double(innerLips.count))
    let direction = rotatePoint(point: CGPoint(x: 0, y: -1), alpha: rotationAngle)
    let earsDown = CGPoint(x: 0.2 * faceBoundingBox.width * direction.x,
                           y: 0.2 * faceBoundingBox.width * direction.y)
    return ReactionEffectDragonMouth(center: center,
                                     width: width,
                                     height: calcPolygonArea(innerLips) / width,
                                     direction: direction,
                                     faceWidth: faceBoundingBox.width,
                                     intensity: intensity,
                                     ears: makeEars(detection, imageSize, earsDown))
}

final class ReactionEffectDragon: ReactionEffectAnimation {
    private var particles: [ReactionEffectDragonParticle] = []
    private var smokeParticles: [ReactionEffectDragonParticle] = []
    private let gradients = makeFireGradients()
    private let smokeGradient = makeGradient(ReactionEffectDragonColor(red: 0.3, green: 0.3, blue: 0.32))
    private var basePresentationTimeStamp: Double?
    private var latestPresentationTimeStamp = 0.0
    private var done = false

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
        var mouths: [ReactionEffectDragonMouth] = []
        if presentationTimeStamp - basePresentationTimeStamp! < reactionEffectDragonDuration {
            mouths = detections.compactMap { makeReactionEffectDragonMouth($0, imageSize) }
        } else if particles.isEmpty, smokeParticles.isEmpty {
            done = true
        }
        step(timeDelta, mouths)
        guard let image = makeImage(imageSize) else {
            return []
        }
        return [ReactionEffectSprite(image: ReactionEffectSpriteImage(image: image.image), rect: image.rect)]
    }

    func step(_ timeDelta: Double, _ mouths: [ReactionEffectDragonMouth]) {
        moveParticles(&particles, timeDelta)
        moveParticles(&smokeParticles, timeDelta)
        for mouth in mouths where mouth.ears.count == 2 {
            for (ear, otherEar) in [(mouth.ears[0], mouth.ears[1]), (mouth.ears[1], mouth.ears[0])] {
                let count = Int(45 * timeDelta + Double.random(in: 0 ..< 1))
                for _ in 0 ..< count where smokeParticles.count < 500 {
                    smokeParticles.append(makeSmokeParticle(mouth, ear, otherEar))
                }
            }
        }
        for mouth in mouths where mouth.intensity > 0 {
            let count = Int(280 * mouth.intensity * timeDelta + Double.random(in: 0 ..< 1))
            for _ in 0 ..< count where particles.count < 450 {
                particles.append(makeParticle(mouth, Double.random(in: 0 ... timeDelta)))
            }
        }
    }

    private func moveParticles(_ particles: inout [ReactionEffectDragonParticle], _ timeDelta: Double) {
        let drag = exp(-1.5 * timeDelta)
        for index in particles.indices {
            particles[index].age += timeDelta
            particles[index].velocity.x *= drag
            particles[index].velocity.y = particles[index].velocity.y * drag + particles[index]
                .lift * timeDelta
            particles[index].position.x += particles[index].velocity.x * timeDelta
            particles[index].position.y += particles[index].velocity.y * timeDelta
        }
        particles.removeAll { $0.age >= $0.lifetime }
    }

    private func makeSmokeParticle(_ mouth: ReactionEffectDragonMouth,
                                   _ ear: CGPoint,
                                   _ otherEar: CGPoint) -> ReactionEffectDragonParticle
    {
        let distance = hypot(ear.x - otherEar.x, ear.y - otherEar.y)
        let outward = CGPoint(x: (ear.x - otherEar.x) / max(distance, 1),
                              y: (ear.y - otherEar.y) / max(distance, 1))
        let direction = rotatePoint(point: outward, alpha: Double.random(in: -0.4 ... 0.4))
        let speed = mouth.faceWidth * Double.random(in: 0.8 ... 1.8)
        return ReactionEffectDragonParticle(
            position: ear,
            velocity: CGPoint(x: direction.x * speed, y: direction.y * speed),
            age: 0,
            lifetime: Double.random(in: 1.2 ... 2),
            startRadius: mouth.faceWidth * 0.12,
            endRadius: mouth.faceWidth * Double.random(in: 0.3 ... 0.5),
            lift: mouth.faceWidth * 1.2
        )
    }

    private func makeParticle(_ mouth: ReactionEffectDragonMouth,
                              _ age: Double) -> ReactionEffectDragonParticle
    {
        let direction = rotatePoint(point: mouth.direction, alpha: Double.random(in: -0.6 ... 0.6))
        let speed = mouth.faceWidth * (3 + 7 * mouth.intensity) * Double.random(in: 0.5 ... 1)
        let offset = mouth.width * Double.random(in: -0.45 ... 0.45)
        let depth = mouth.height * Double.random(in: -0.6 ... 0.3)
        let velocity = CGPoint(x: direction.x * speed, y: direction.y * speed)
        return ReactionEffectDragonParticle(
            position: CGPoint(
                x: mouth.center.x - mouth.direction.y * offset + mouth.direction.x * depth + velocity.x * age,
                y: mouth.center.y + mouth.direction.x * offset + mouth.direction.y * depth + velocity.y * age
            ),
            velocity: velocity,
            age: age,
            lifetime: (0.45 + 0.8 * mouth.intensity) * Double.random(in: 0.6 ... 1),
            startRadius: mouth.width * Double.random(in: 0.3 ... 0.5),
            endRadius: mouth.faceWidth * (0.4 + 0.8 * mouth.intensity) * Double.random(in: 0.7 ... 1),
            lift: mouth.faceWidth * 4
        )
    }

    private func calcRadius(_ particle: ReactionEffectDragonParticle) -> Double {
        let progress = particle.age / particle.lifetime
        return particle.startRadius + (particle.endRadius - particle.startRadius) * progress
    }

    func makeImage(_ imageSize: CGSize) -> (image: CGImage, rect: CGRect)? {
        var bounds = CGRect.null
        for particle in particles + smokeParticles {
            let radius = calcRadius(particle)
            bounds = bounds.union(CGRect(x: particle.position.x - radius,
                                         y: particle.position.y - radius,
                                         width: 2 * radius,
                                         height: 2 * radius))
        }
        let rect = bounds.intersection(CGRect(origin: .zero, size: imageSize)).integral
        guard !rect.isNull, rect.width > 0, rect.height > 0 else {
            return nil
        }
        let scale = min(160 / max(rect.width, rect.height), 1)
        let width = (rect.width * scale).rounded(.up)
        let height = (rect.height * scale).rounded(.up)
        guard let context = CGContext(
            data: nil,
            width: Int(width),
            height: Int(height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.scaleBy(x: width / rect.width, y: height / rect.height)
        context.translateBy(x: -rect.minX, y: -rect.minY)
        for particle in smokeParticles {
            let progress = particle.age / particle.lifetime
            context.setAlpha(0.6 * min(progress * 20, 1) * (1 - progress))
            context.drawRadialGradient(smokeGradient,
                                       startCenter: particle.position,
                                       startRadius: 0,
                                       endCenter: particle.position,
                                       endRadius: calcRadius(particle),
                                       options: [])
        }
        context.setBlendMode(.plusLighter)
        for particle in particles {
            let progress = particle.age / particle.lifetime
            context.setAlpha(0.9 * pow(1 - progress, 1.5))
            context.drawRadialGradient(gradients[Int(progress * 15)],
                                       startCenter: particle.position,
                                       startRadius: 0,
                                       endCenter: particle.position,
                                       endRadius: calcRadius(particle),
                                       options: [])
        }
        guard let image = context.makeImage() else {
            return nil
        }
        return (image, rect)
    }
}
