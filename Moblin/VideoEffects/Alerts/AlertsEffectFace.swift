import CoreImage
import MetalPetal
import Vision

private let alertsEffectBackgroundFaceImageWidth = 130.0
private let alertsEffectBackgroundFaceImageHeight = 160.0

struct AlertsEffectBackgroundLandmarkRectangle {
    let topLeftX: Double
    let topLeftY: Double
    let bottomRightX: Double
    let bottomRightY: Double

    init(topLeftX: Double,
         topLeftY: Double,
         bottomRightX: Double,
         bottomRightY: Double)
    {
        self.topLeftX = topLeftX / alertsEffectBackgroundFaceImageWidth
        self.topLeftY = topLeftY / alertsEffectBackgroundFaceImageHeight
        self.bottomRightX = bottomRightX / alertsEffectBackgroundFaceImageWidth
        self.bottomRightY = bottomRightY / alertsEffectBackgroundFaceImageHeight
    }

    func width() -> Double {
        bottomRightX - topLeftX
    }

    func height() -> Double {
        bottomRightY - topLeftY
    }
}

let alertsEffectBackgroundLeftEyeRectangle = AlertsEffectBackgroundLandmarkRectangle(
    topLeftX: 40,
    topLeftY: 89,
    bottomRightX: 62,
    bottomRightY: 103
)
let alertsEffectBackgroundRightEyeRectangle = AlertsEffectBackgroundLandmarkRectangle(
    topLeftX: 72,
    topLeftY: 89,
    bottomRightX: 94,
    bottomRightY: 103
)
let alertsEffectBackgroundMouthRectangle = AlertsEffectBackgroundLandmarkRectangle(
    topLeftX: 50,
    topLeftY: 120,
    bottomRightX: 82,
    bottomRightY: 130
)
let alertsEffectBackgroundFaceRectangle = AlertsEffectBackgroundLandmarkRectangle(
    topLeftX: 25,
    topLeftY: 80,
    bottomRightX: 105,
    bottomRightY: 147
)

enum AlertsEffectFaceLandmark {
    case face
    case leftEye
    case rightEye
    case mouth
    case nose
}

struct AlertsEffectLandmarkSettings {
    let landmark: AlertsEffectFaceLandmark
    let height: Double
    let centerX: Double
    let centerY: Double
}

struct AlertsEffectFacePlacement {
    let center: CGPoint
    let height: Double
    let rotation: CGFloat
}

private func isInRectangle(_ x: Double,
                           _ y: Double,
                           _ rectangle: AlertsEffectBackgroundLandmarkRectangle) -> Bool
{
    x > rectangle.topLeftX && x < rectangle.bottomRightX && y > rectangle.topLeftY && y < rectangle
        .bottomRightY
}

private func calculateLandmark(facePosition: SettingsWidgetAlertFacePosition) -> AlertsEffectFaceLandmark {
    let centerX = facePosition.x + facePosition.width / 2
    let centerY = facePosition.y + facePosition.height / 2
    if isInRectangle(centerX, centerY, alertsEffectBackgroundLeftEyeRectangle) {
        return .leftEye
    } else if isInRectangle(centerX, centerY, alertsEffectBackgroundRightEyeRectangle) {
        return .rightEye
    } else if isInRectangle(centerX, centerY, alertsEffectBackgroundMouthRectangle) {
        return .mouth
    } else {
        return .face
    }
}

func calculateAlertsEffectLandmarkSettings(facePosition: SettingsWidgetAlertFacePosition)
    -> AlertsEffectLandmarkSettings
{
    let landmark = calculateLandmark(facePosition: facePosition)
    let centerX = facePosition.x + facePosition.width / 2
    let centerY = facePosition.y + facePosition.height / 2
    let landmarkRectangle: AlertsEffectBackgroundLandmarkRectangle = switch landmark {
    case .face, .nose:
        alertsEffectBackgroundFaceRectangle
    case .leftEye:
        alertsEffectBackgroundLeftEyeRectangle
    case .rightEye:
        alertsEffectBackgroundRightEyeRectangle
    case .mouth:
        alertsEffectBackgroundMouthRectangle
    }
    let x = (centerX - landmarkRectangle.topLeftX) / landmarkRectangle.width()
    let y = (centerY - landmarkRectangle.topLeftY) / landmarkRectangle.height()
    let height = facePosition.height / alertsEffectBackgroundFaceRectangle.height()
    return AlertsEffectLandmarkSettings(landmark: landmark, height: height, centerX: x, centerY: y)
}

private func calcLandmarkBoundingBox(_ landmark: VNFaceLandmarkRegion2D?,
                                     _ imageSize: CGSize,
                                     _ rotationAngle: CGFloat) -> CGRect?
{
    guard let landmark else {
        return nil
    }
    let points = rotateFace(allPoints: landmark.pointsInImage(imageSize: imageSize),
                            rotationAngle: -rotationAngle)
    return calcBoundingBox(points: points)
}

func calcAlertsEffectFacePlacement(
    _ detection: VNFaceObservation,
    _ imageSize: CGSize,
    _ landmarkSettings: AlertsEffectLandmarkSettings,
    heightFromWidth: Bool = false
) -> AlertsEffectFacePlacement? {
    guard let rotationAngle = detection.calcFaceAngle(imageSize: imageSize),
          let faceBoundingBox = detection.stableBoundingBox(
              imageSize: imageSize,
              rotationAngle: rotationAngle
          )
    else {
        return nil
    }
    let faceHeight = if heightFromWidth {
        faceBoundingBox.width * 1.2
    } else {
        faceBoundingBox.height
    }
    let height = faceHeight * landmarkSettings.height
    let center: CGPoint
    switch landmarkSettings.landmark {
    case .face:
        center = CGPoint(x: faceBoundingBox.minX + landmarkSettings.centerX * faceBoundingBox.width,
                         y: faceBoundingBox.maxY - landmarkSettings.centerY * faceHeight)
    case .leftEye, .rightEye, .mouth, .nose:
        let landmark = switch landmarkSettings.landmark {
        case .leftEye:
            detection.landmarks?.leftEye
        case .nose:
            detection.landmarks?.nose
        case .rightEye:
            detection.landmarks?.rightEye
        default:
            detection.landmarks?.outerLips
        }
        guard let boundingBox = calcLandmarkBoundingBox(landmark, imageSize, rotationAngle) else {
            return nil
        }
        center = CGPoint(x: boundingBox.minX + landmarkSettings.centerX * boundingBox.width,
                         y: boundingBox.minY - landmarkSettings.centerY * boundingBox.height)
    }
    return AlertsEffectFacePlacement(center: center, height: height, rotation: rotationAngle)
}

func compositeAlertsEffectFaceImage(_ alertImage: CIImage,
                                    _ placement: AlertsEffectFacePlacement,
                                    _ image: CIImage) -> CIImage
{
    let scale = placement.height / alertImage.extent.height
    let scaledImage = alertImage.scaled(x: scale, y: scale)
    let centerPoint = rotatePoint(
        point: .init(x: placement.center.x - scaledImage.extent.midX,
                     y: placement.center.y - scaledImage.extent.midY),
        alpha: placement.rotation
    )
    return scaledImage
        .transformed(by: CGAffineTransform(rotationAngle: placement.rotation))
        .translated(x: centerPoint.x, y: centerPoint.y)
        .composited(over: image)
}

func makeAlertsEffectFaceLayer(_ alertImage: MTIImage,
                               _ imageSize: CGSize,
                               _ placement: AlertsEffectFacePlacement) -> MTILayer
{
    let scale = placement.height / alertImage.extent.height
    let size = CGSize(width: alertImage.extent.width * scale, height: placement.height)
    let centerPoint = rotatePoint(point: .init(x: placement.center.x - size.width / 2,
                                               y: placement.center.y - size.height / 2),
                                  alpha: placement.rotation)
    let rotatedCenter = rotatePoint(point: .init(x: size.width / 2, y: size.height / 2),
                                    alpha: placement.rotation)
    let center = CGPoint(x: rotatedCenter.x + centerPoint.x, y: rotatedCenter.y + centerPoint.y)
    return MTILayer(content: alertImage,
                    position: CGPoint(x: center.x, y: imageSize.height - center.y),
                    size: size,
                    rotation: Float(-placement.rotation))
}
