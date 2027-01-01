import AVFoundation
import SwiftUI

private func decodeCameraId<T>(_ container: KeyedDecodingContainer<T>,
                               _ key: KeyedDecodingContainer<T>.Key,
                               _ defaultValue: CameraId) -> CameraId
{
    var cameraId = container.decode(key, CameraId.self, defaultValue)
    if AVCaptureDevice(uniqueID: cameraId) == nil {
        cameraId = defaultValue
    }
    return cameraId
}

private func decodeCameraPosition<T>(_ container: KeyedDecodingContainer<T>,
                                     _ key: KeyedDecodingContainer<T>.Key,
                                     _ defaultValue: SettingsSceneCameraPosition)
    -> SettingsSceneCameraPosition
{
    var position = container.decode(key, SettingsSceneCameraPosition.self, defaultValue)
    if (position == .backTripleLowEnergy && !hasTripleBackCamera)
        || (position == .backDualLowEnergy && !hasDualBackCamera)
        || (position == .backWideDualLowEnergy && !hasWideDualBackCamera)
    {
        position = defaultValue
    }
    return position
}

enum SettingsVideoEffectType: String, Codable, CaseIterable {
    case shape
    case grayScale
    case sepia
    case whirlpool
    case pinch
    case removeBackground
    case dewarp360
    case anamorphicLens
    case lut
    case opacity
    case mask

    func toString() -> String {
        switch self {
        case .shape:
            String(localized: "Shape")
        case .grayScale:
            String(localized: "Gray scale")
        case .sepia:
            String(localized: "Sepia")
        case .whirlpool:
            String(localized: "Whirlpool")
        case .pinch:
            String(localized: "Pinch")
        case .removeBackground:
            String(localized: "Remove background")
        case .dewarp360:
            String(localized: "Dewarp 360")
        case .anamorphicLens:
            String(localized: "Anamorphic lens")
        case .lut:
            String(localized: "LUT")
        case .opacity:
            String(localized: "Opacity")
        case .mask:
            String(localized: "Mask")
        }
    }
}

private let defaultFromColor = RgbColor(red: 220, green: 235, blue: 92)
private let defaultToColor = RgbColor(red: 82, green: 180, blue: 203)

class SettingsVideoEffectRemoveBackground: Codable, ObservableObject {
    var from: RgbColor = defaultFromColor
    @Published var fromColor: Color
    var to: RgbColor = defaultToColor
    @Published var toColor: Color

    enum CodingKeys: CodingKey {
        case from
        case to
    }

    init() {
        fromColor = from.color()
        toColor = to.color()
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.from, from)
        try container.encode(.to, to)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        from = container.decode(.from, RgbColor.self, defaultFromColor)
        fromColor = from.color()
        to = container.decode(.to, RgbColor.self, defaultToColor)
        toColor = to.color()
    }
}

class SettingsVideoEffectShape: Codable, ObservableObject {
    @Published var cornerRadius: Float = 0.1
    @Published var borderWidth: Double = 0
    var borderColor: RgbColor = .init(red: 0, green: 0, blue: 0)
    @Published var borderColorColor: Color
    var cropEnabled: Bool = false
    var cropX: Double = 0.25
    var cropY: Double = 0.0
    var cropWidth: Double = 0.5
    var cropHeight: Double = 1.0

    enum CodingKeys: CodingKey {
        case cornerRadius
        case borderWidth
        case borderColor
        case cropEnabled
        case cropX
        case cropY
        case cropWidth
        case cropHeight
    }

    init() {
        borderColorColor = borderColor.color()
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.cornerRadius, cornerRadius)
        try container.encode(.borderWidth, borderWidth)
        try container.encode(.borderColor, borderColor)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        cornerRadius = container.decode(.cornerRadius, Float.self, 0.1)
        borderWidth = container.decode(.borderWidth, Double.self, 0)
        borderColor = container.decode(.borderColor, RgbColor.self, .init(red: 0, green: 0, blue: 0))
        borderColorColor = borderColor.color()
        cropEnabled = container.decode(.cropEnabled, Bool.self, false)
        cropX = container.decode(.cropX, Double.self, 0.25)
        cropY = container.decode(.cropY, Double.self, 0.0)
        cropWidth = container.decode(.cropWidth, Double.self, 0.5)
        cropHeight = container.decode(.cropHeight, Double.self, 1.0)
    }

    func toSettings() -> ShapeEffectSettings {
        .init(cornerRadius: cornerRadius,
              borderWidth: borderWidth,
              borderColor: CIColor(
                  red: Double(borderColor.red) / 255,
                  green: Double(borderColor.green) / 255,
                  blue: Double(borderColor.blue) / 255
              ))
    }

    func layoutCrop() -> SettingsWidgetLayoutCrop {
        .init(x: cropX, y: cropY, width: cropWidth, height: cropHeight)
    }
}

class SettingsVideoEffectDewarp360: Codable, ObservableObject {
    @Published var pan: Float = 0
    @Published var tilt: Float = 0
    var zoom: Float = 1
    @Published var inverseFieldOfView: Float = 90

    init() {}

    enum CodingKeys: CodingKey {
        case pan
        case tilt
        case zoom
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.pan, pan)
        try container.encode(.tilt, tilt)
        try container.encode(.zoom, zoom)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        pan = container.decode(.pan, Float.self, 0)
        tilt = container.decode(.tilt, Float.self, 0)
        zoom = container.decode(.zoom, Float.self, 1)
        inverseFieldOfView = 180 - zoomToFieldOfView(zoom: zoom).toDegrees()
    }

    func updateZoomFromInverseFieldOfView() {
        zoom = fieldOfViewToZoom(fieldOfView: (180 - inverseFieldOfView).toRadians())
    }

    func toSettings() -> Dewarp360EffectSettings {
        .direct(pan: -pan.toRadians(),
                tilt: tilt.toRadians(),
                fieldOfView: zoomToFieldOfView(zoom: zoom))
    }
}

class SettingsVideoEffectAnamorphicLens: Codable, ObservableObject, @unchecked Sendable {
    @Published var scale: Double = 1.33

    init() {}

    enum CodingKeys: CodingKey {
        case scale
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.scale, scale)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        scale = container.decode(.scale, Double.self, 1.33)
    }

    func clone() -> SettingsVideoEffectAnamorphicLens {
        let new = SettingsVideoEffectAnamorphicLens()
        new.scale = scale
        return new
    }
}

class SettingsVideoEffectLut: Codable, ObservableObject {
    @Published var lut: UUID?

    init() {}

    enum CodingKeys: CodingKey {
        case lut
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.lut, lut)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        lut = container.decode(.lut, UUID?.self, .init())
    }
}

class SettingsVideoEffectOpacity: Codable, ObservableObject {
    @Published var opacity: Double = 0.5

    init() {}

    enum CodingKeys: CodingKey {
        case opacity
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.opacity, opacity)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        opacity = container.decode(.opacity, Double.self, 0.5)
    }
}

enum SettingsMaskBackgroundType: String, Codable, CaseIterable {
    case transparent = "Transparent"
    case solid = "Solid"
    case checkerboard = "Checkerboard"

    func toString() -> String {
        switch self {
        case .transparent:
            String(localized: "Transparent")
        case .solid:
            String(localized: "Solid")
        case .checkerboard:
            String(localized: "Checkerboard")
        }
    }
}

struct SettingsVideoEffectMaskEffectPoint: Codable, Equatable, Identifiable {
    var id: UUID = .init()
    var x: Double
    var y: Double

    init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    enum CodingKeys: CodingKey {
        case x
        case y
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.x, x)
        try container.encode(.y, y)
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        x = container.decode(.x, Double.self, 50.0)
        y = container.decode(.y, Double.self, 50.0)
    }
}

class SettingsVideoEffectMask: Codable, ObservableObject {
    private static let defaultPoints: [SettingsVideoEffectMaskEffectPoint] = [
        .init(x: 25.0, y: 50.0),
        .init(x: 50.0, y: 75.0),
        .init(x: 75.0, y: 50.0),
        .init(x: 50.0, y: 25.0),
    ]
    private static let defaultTension: Double = 1.0 / 6.0
    private static let defaultBackgroundColor = RgbColor(red: 0, green: 0, blue: 0)
    private static let defaultBackgroundColor2 = RgbColor(red: 255, green: 255, blue: 255)
    @Published var points: [SettingsVideoEffectMaskEffectPoint] = defaultPoints
    @Published var inverted: Bool = false
    @Published var tension: Double = defaultTension
    @Published var backgroundType: SettingsMaskBackgroundType = .transparent
    var backgroundColor: RgbColor = defaultBackgroundColor
    @Published var backgroundColorColor: Color
    var backgroundColor2: RgbColor = defaultBackgroundColor2
    @Published var backgroundColorColor2: Color

    init() {
        backgroundColorColor = backgroundColor.color()
        backgroundColorColor2 = backgroundColor2.color()
    }

    enum CodingKeys: CodingKey {
        case points
        case inverted
        case tension
        case backgroundType
        case backgroundColor
        case backgroundColor2
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.points, points)
        try container.encode(.inverted, inverted)
        try container.encode(.tension, tension)
        try container.encode(.backgroundType, backgroundType)
        try container.encode(.backgroundColor, backgroundColor)
        try container.encode(.backgroundColor2, backgroundColor2)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        points = container.decode(.points, [SettingsVideoEffectMaskEffectPoint].self, Self.defaultPoints)
        inverted = container.decode(.inverted, Bool.self, false)
        tension = container.decode(.tension, Double.self, Self.defaultTension)
        backgroundType = container.decode(.backgroundType, SettingsMaskBackgroundType.self, .transparent)
        backgroundColor = container.decode(.backgroundColor, RgbColor.self, Self.defaultBackgroundColor)
        backgroundColor2 = container.decode(.backgroundColor2, RgbColor.self, Self.defaultBackgroundColor2)
        backgroundColorColor = backgroundColor.color()
        backgroundColorColor2 = backgroundColor2.color()
    }

    func toEffectSettings() -> MaskEffectSettings {
        MaskEffectSettings(
            points: points.map { MaskEffectPoint(x: $0.x / 100, y: $0.y / 100) },
            inverted: inverted,
            tension: tension,
            backgroundType: backgroundType,
            backgroundColor: backgroundColor,
            backgroundColor2: backgroundColor2
        )
    }
}

class SettingsVideoEffect: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    @Published var enabled: Bool = true
    @Published var type: SettingsVideoEffectType = .shape
    var removeBackground: SettingsVideoEffectRemoveBackground = .init()
    var shape: SettingsVideoEffectShape = .init()
    var dewarp360: SettingsVideoEffectDewarp360 = .init()
    var anamorphicLens: SettingsVideoEffectAnamorphicLens = .init()
    var lut: SettingsVideoEffectLut = .init()
    var opacity: SettingsVideoEffectOpacity = .init()
    var mask: SettingsVideoEffectMask = .init()

    enum CodingKeys: CodingKey {
        case id
        case enabled
        case type
        case removeBackground
        case shape
        case dewarp360
        case anamorphicLens
        case lut
        case opacity
        case mask
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.enabled, enabled)
        try container.encode(.type, type)
        switch type {
        case .removeBackground:
            try container.encode(.removeBackground, removeBackground)
        case .shape:
            try container.encode(.shape, shape)
        case .dewarp360:
            try container.encode(.dewarp360, dewarp360)
        case .anamorphicLens:
            try container.encode(.anamorphicLens, anamorphicLens)
        case .lut:
            try container.encode(.lut, lut)
        case .opacity:
            try container.encode(.opacity, opacity)
        case .mask:
            try container.encode(.mask, mask)
        case .grayScale, .sepia, .whirlpool, .pinch:
            break
        }
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        enabled = container.decode(.enabled, Bool.self, true)
        type = container.decode(.type, SettingsVideoEffectType.self, .shape)
        removeBackground = container.decode(
            .removeBackground,
            SettingsVideoEffectRemoveBackground.self,
            .init(),
            when: type == .removeBackground
        )
        shape = container.decode(.shape, SettingsVideoEffectShape.self, .init(), when: type == .shape)
        dewarp360 = container.decode(
            .dewarp360,
            SettingsVideoEffectDewarp360.self,
            .init(),
            when: type == .dewarp360
        )
        anamorphicLens = container.decode(
            .anamorphicLens,
            SettingsVideoEffectAnamorphicLens.self,
            .init(),
            when: type == .anamorphicLens
        )
        lut = container.decode(.lut, SettingsVideoEffectLut.self, .init(), when: type == .lut)
        opacity = container.decode(.opacity, SettingsVideoEffectOpacity.self, .init(), when: type == .opacity)
        mask = container.decode(.mask, SettingsVideoEffectMask.self, .init(), when: type == .mask)
    }

    @MainActor
    func getEffect(model: Model) -> VideoEffect {
        switch type {
        case .grayScale:
            return GrayScaleEffect()
        case .sepia:
            return SepiaEffect()
        case .whirlpool:
            return WhirlpoolEffect(angle: .pi / 2)
        case .pinch:
            return PinchEffect(scale: 0.5)
        case .removeBackground:
            let effect = RemoveBackgroundEffect()
            effect.setColorRange(from: removeBackground.from, to: removeBackground.to)
            return effect
        case .shape:
            let effect = ShapeEffect()
            effect.setSettings(settings: shape.toSettings())
            return effect
        case .dewarp360:
            let effect = Dewarp360Effect()
            effect.setSettings(settings: dewarp360.toSettings())
            return effect
        case .anamorphicLens:
            return AnamorphicLensEffect(settings: anamorphicLens.clone())
        case .lut:
            let effect = LutEffect()
            if let lut = model.getLogLutById(id: lut.lut) {
                effect.setLut(lut: lut.clone(), imageStorage: model.imageStorage) {
                    model.makeErrorToast(title: $0, subTitle: $1)
                }
            }
            return effect
        case .opacity:
            let effect = OpacityEffect()
            effect.setOpacity(opacity: opacity.opacity)
            return effect
        case .mask:
            let effect = MaskEffect()
            effect.setSettings(settings: mask.toEffectSettings())
            return effect
        }
    }
}

struct SettingsFont: Equatable {
    var family: String?
    var style: String = ""

    func name() -> String? {
        guard let family else {
            return nil
        }
        return style.isEmpty ? family : style
    }

    func familyString() -> String {
        if let family {
            family
        } else {
            String(localized: "System")
        }
    }

    func styleString() -> String {
        if let family {
            fontStyleName(family: family, fontName: style)
        } else {
            ""
        }
    }
}

enum SettingsFontDesign: String, Codable, CaseIterable {
    case `default` = "Default"
    case serif = "Serif"
    case rounded = "Rounded"
    case monospaced = "Monospaced"

    func toString() -> String {
        switch self {
        case .default:
            String(localized: "Default")
        case .serif:
            String(localized: "Serif")
        case .rounded:
            String(localized: "Rounded")
        case .monospaced:
            String(localized: "Monospaced")
        }
    }

    func toSystem() -> Font.Design {
        switch self {
        case .default:
            .default
        case .serif:
            .serif
        case .rounded:
            .rounded
        case .monospaced:
            .monospaced
        }
    }

    func toUiKit() -> UIFontDescriptor.SystemDesign {
        switch self {
        case .default:
            .default
        case .serif:
            .serif
        case .rounded:
            .rounded
        case .monospaced:
            .monospaced
        }
    }
}

enum SettingsFontWeight: String, Codable, CaseIterable {
    case regular = "Regular"
    case light = "Light"
    case bold = "Bold"

    func toString() -> String {
        switch self {
        case .regular:
            String(localized: "Regular")
        case .light:
            String(localized: "Light")
        case .bold:
            String(localized: "Bold")
        }
    }

    func toSystem() -> Font.Weight {
        switch self {
        case .regular:
            .regular
        case .light:
            .light
        case .bold:
            .bold
        }
    }

    func toUiKit() -> UIFont.Weight {
        switch self {
        case .regular:
            .regular
        case .light:
            .light
        case .bold:
            .bold
        }
    }
}

enum SettingsHorizontalAlignment: String, Codable, CaseIterable {
    case leading = "Leading"
    case trailing = "Trailing"
    case center = "Center"

    func toString() -> String {
        switch self {
        case .leading:
            String(localized: "Leading")
        case .trailing:
            String(localized: "Trailing")
        case .center:
            String(localized: "Center")
        }
    }

    func toSystem() -> HorizontalAlignment {
        switch self {
        case .leading:
            .leading
        case .trailing:
            .trailing
        case .center:
            .center
        }
    }
}

enum SettingsVerticalAlignment: String, Codable, CaseIterable {
    case top = "Top"
    case bottom = "Bottom"
}

enum SettingsAlignment: String, Codable, CaseIterable {
    case topLeft = "TopLeft"
    case topRight = "TopRight"
    case bottomLeft = "BottomLeft"
    case bottomRight = "BottomRight"
    case topCenter = "TopCenter"
    case bottomCenter = "BottomCenter"
    case leftCenter = "LeftCenter"
    case rightCenter = "RightCenter"
    case center = "Center"

    func isLeft() -> Bool {
        self == .topLeft || self == .bottomLeft || self == .leftCenter
    }

    func isHorizontalCenter() -> Bool {
        self == .topCenter || self == .bottomCenter || self == .center
    }

    func isVerticalCenter() -> Bool {
        self == .leftCenter || self == .rightCenter || self == .center
    }

    func isTop() -> Bool {
        self == .topLeft || self == .topRight || self == .topCenter
    }

    func mirrorPositionHorizontally() -> Bool {
        self == .topRight || self == .bottomRight || self == .rightCenter
    }

    func mirrorPositionVertically() -> Bool {
        self == .bottomLeft || self == .bottomRight || self == .bottomCenter
    }
}

class SettingsWidgetTextTimer: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    @Published var delta: Int = 5
    @Published var endTime: Double = 0

    enum CodingKeys: CodingKey {
        case id
        case delta
        case endTime
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.delta, delta)
        try container.encode(.endTime, endTime)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        delta = container.decode(.delta, Int.self, 5)
        endTime = container.decode(.endTime, Double.self, 0)
    }

    func add(delta: Double) {
        if timeLeft() < 0 {
            endTime = Date().timeIntervalSince1970
        }
        endTime += delta
    }

    func set(time: Double) {
        endTime = Date().timeIntervalSince1970 + time
    }

    func format() -> String {
        Duration(secondsComponent: Int64(max(timeLeft(), 0)), attosecondsComponent: 0)
            .formatWithSeconds()
    }

    func textEffectEndTime() -> ContinuousClock.Instant {
        .now.advanced(by: .seconds(max(timeLeft(), 0)))
    }

    func timeLeft() -> Double {
        utcTimeDeltaFromNow(to: endTime)
    }
}

class SettingsWidgetTextStopwatch: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    var totalElapsed: Double = 0.0
    var playPressedTime: ContinuousClock.Instant = .now
    @Published var running: Bool = false

    enum CodingKeys: CodingKey {
        case id
        case totalElapsed
        case running
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.totalElapsed, totalElapsed)
        try container.encode(.running, running)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        totalElapsed = container.decode(.totalElapsed, Double.self, 0)
        running = container.decode(.running, Bool.self, false)
    }

    func clone() -> SettingsWidgetTextStopwatch {
        let new = SettingsWidgetTextStopwatch()
        new.id = id
        new.totalElapsed = totalElapsed
        new.playPressedTime = playPressedTime
        new.running = running
        return new
    }

    func currentTime() -> Double {
        if running {
            totalElapsed + playPressedTime.duration(to: .now).seconds
        } else {
            totalElapsed
        }
    }
}

class SettingsWidgetTextSubtitles: Codable {
    var identifier: String?

    enum CodingKeys: CodingKey {
        case identifier
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.identifier, identifier)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        identifier = container.decode(.identifier, String?.self, nil)
    }
}

class SettingsWidgetTextCheckbox: Codable, Identifiable {
    var id: UUID = .init()
    var checked: Bool = false

    enum CodingKeys: CodingKey {
        case id
        case checked
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.checked, checked)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        checked = container.decode(.checked, Bool.self, false)
    }
}

class SettingsWidgetTextRating: Codable, Identifiable {
    var id: UUID = .init()
    var rating: Int = 0

    enum CodingKeys: CodingKey {
        case id
        case rating
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.rating, rating)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        rating = container.decode(.rating, Int.self, 0)
    }
}

class SettingsWidgetTextLapTimes: Codable, Identifiable {
    var id: UUID = .init()
    var currentLapStartTime: Double?
    var lapTimes: [Double] = []

    enum CodingKeys: CodingKey {
        case id
        case currentLapStartTime
        case lapTimes
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.currentLapStartTime, currentLapStartTime)
        try container.encode(.lapTimes, lapTimes)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        currentLapStartTime = container.decode(.currentLapStartTime, Double?.self, nil)
        lapTimes = container.decode(.lapTimes, [Double].self, [])
    }
}

class SettingsWidgetText: Codable, ObservableObject {
    private static let defaultWidth: Int = 300
    private static let defaultCornerRadius: Int = 10
    @Published var formatString: String = "{shortTime}"
    var backgroundColor: RgbColor = .init(red: 0, green: 0, blue: 0, opacity: 0.75)
    @Published var backgroundColorColor: Color
    var clearBackgroundColor: Bool = false
    var foregroundColor: RgbColor = .init(red: 255, green: 255, blue: 255)
    @Published var foregroundColorColor: Color
    var clearForegroundColor: Bool = false
    var fontSize: Int = 30
    @Published var fontSizeFloat: Float
    @Published var font: SettingsFont = .init()
    @Published var fontDesign: SettingsFontDesign = .default
    @Published var fontWeight: SettingsFontWeight = .regular
    @Published var fontMonospacedDigits: Bool = false
    @Published var alignment: SettingsHorizontalAlignment = .leading
    @Published var horizontalAlignment: SettingsHorizontalAlignment = .leading
    @Published private var verticalAlignment: SettingsVerticalAlignment = .top
    @Published var delay: Double = 0.0
    @Published var timers: [SettingsWidgetTextTimer] = []
    @Published var stopwatches: [SettingsWidgetTextStopwatch] = []
    var needsWeather: Bool = false
    var needsGeography: Bool = false
    var needsSubtitles: Bool = false
    var subtitles: [SettingsWidgetTextSubtitles] = []
    @Published var checkboxes: [SettingsWidgetTextCheckbox] = []
    @Published var ratings: [SettingsWidgetTextRating] = []
    @Published var lapTimes: [SettingsWidgetTextLapTimes] = []
    var needsGForce: Bool = false
    @Published var widthEnabled: Bool = false
    @Published var width: Int = defaultWidth
    @Published var cornerRadius: Int = defaultCornerRadius

    enum CodingKeys: CodingKey {
        case formatString
        case backgroundColor
        case clearBackgroundColor
        case foregroundColor
        case clearForegroundColor
        case fontSize
        case fontFamily
        case fontStyle
        case fontDesign
        case fontWeight
        case fontMonospacedDigits
        case alignment
        case horizontalAlignment
        case verticalAlignment
        case delay
        case timers
        case stopwatches
        case needsWeather
        case needsGeography
        case needsSubtitles
        case subtitles
        case checkboxes
        case ratings
        case lapTimes
        case needsGForce
        case widthEnabled
        case width
        case cornerRadius
    }

    init() {
        backgroundColorColor = backgroundColor.color()
        foregroundColorColor = foregroundColor.color()
        fontSizeFloat = Float(fontSize)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.formatString, formatString)
        try container.encode(.backgroundColor, backgroundColor)
        try container.encode(.clearBackgroundColor, clearBackgroundColor)
        try container.encode(.foregroundColor, foregroundColor)
        try container.encode(.clearForegroundColor, clearForegroundColor)
        try container.encode(.fontSize, fontSize)
        try container.encode(.fontFamily, font.family)
        try container.encode(.fontStyle, font.style)
        try container.encode(.fontDesign, fontDesign)
        try container.encode(.fontWeight, fontWeight)
        try container.encode(.fontMonospacedDigits, fontMonospacedDigits)
        try container.encode(.alignment, alignment)
        try container.encode(.horizontalAlignment, horizontalAlignment)
        try container.encode(.verticalAlignment, verticalAlignment)
        try container.encode(.delay, delay)
        try container.encode(.timers, timers)
        try container.encode(.stopwatches, stopwatches)
        try container.encode(.needsWeather, needsWeather)
        try container.encode(.needsGeography, needsGeography)
        try container.encode(.needsSubtitles, needsSubtitles)
        try container.encode(.subtitles, subtitles)
        try container.encode(.checkboxes, checkboxes)
        try container.encode(.ratings, ratings)
        try container.encode(.lapTimes, lapTimes)
        try container.encode(.needsGForce, needsGForce)
        try container.encode(.widthEnabled, widthEnabled)
        try container.encode(.width, width)
        try container.encode(.cornerRadius, cornerRadius)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        formatString = container.decode(.formatString, String.self, "{shortTime}")
        backgroundColor = container.decode(
            .backgroundColor,
            RgbColor.self,
            .init(red: 0, green: 0, blue: 0, opacity: 0.75)
        )
        backgroundColorColor = backgroundColor.color()
        clearBackgroundColor = container.decode(.clearBackgroundColor, Bool.self, false)
        foregroundColor = container.decode(
            .foregroundColor,
            RgbColor.self,
            .init(red: 255, green: 255, blue: 255)
        )
        foregroundColorColor = foregroundColor.color()
        clearForegroundColor = container.decode(.clearForegroundColor, Bool.self, false)
        fontSize = container.decode(.fontSize, Int.self, 30)
        fontSizeFloat = Float(fontSize)
        font.family = container.decode(.fontFamily, String?.self, nil)
        font.style = container.decode(.fontStyle, String.self, "")
        fontDesign = container.decode(.fontDesign, SettingsFontDesign.self, .default)
        fontWeight = container.decode(.fontWeight, SettingsFontWeight.self, .regular)
        fontMonospacedDigits = container.decode(.fontMonospacedDigits, Bool.self, false)
        alignment = container.decode(.alignment, SettingsHorizontalAlignment.self, .leading)
        horizontalAlignment = container.decode(
            .horizontalAlignment,
            SettingsHorizontalAlignment.self,
            .leading
        )
        verticalAlignment = container.decode(.verticalAlignment, SettingsVerticalAlignment.self, .top)
        delay = container.decode(.delay, Double.self, 0.0)
        timers = container.decode(.timers, [SettingsWidgetTextTimer].self, [])
        stopwatches = container.decode(.stopwatches, [SettingsWidgetTextStopwatch].self, [])
        needsWeather = container.decode(.needsWeather, Bool.self, false)
        needsGeography = container.decode(.needsGeography, Bool.self, false)
        needsSubtitles = container.decode(.needsSubtitles, Bool.self, false)
        subtitles = container.decode(.subtitles, [SettingsWidgetTextSubtitles].self, [])
        checkboxes = container.decode(.checkboxes, [SettingsWidgetTextCheckbox].self, [])
        ratings = container.decode(.ratings, [SettingsWidgetTextRating].self, [])
        lapTimes = container.decode(.lapTimes, [SettingsWidgetTextLapTimes].self, [])
        needsGForce = container.decode(.needsGForce, Bool.self, false)
        widthEnabled = container.decode(.widthEnabled, Bool.self, false)
        width = container.decode(.width, Int.self, Self.defaultWidth)
        cornerRadius = container.decode(.cornerRadius, Int.self, Self.defaultCornerRadius)
    }
}

enum SettingsWidgetBrowserMode: String, Codable, CaseIterable {
    case periodicAudioAndVideo
    case audioAndVideoOnly
    case audioOnly

    func toString() -> String {
        switch self {
        case .periodicAudioAndVideo:
            String(localized: "Periodic, audio and video")
        case .audioAndVideoOnly:
            String(localized: "Audio and video only")
        case .audioOnly:
            String(localized: "Audio only")
        }
    }
}

enum SettingsWidgetBrowserSource: String, Codable, CaseIterable {
    case url = "URL"
    case files = "Files"
    case html = "HTML"

    func toString() -> String {
        switch self {
        case .url:
            String(localized: "URL")
        case .files:
            String(localized: "Files")
        case .html:
            String("HTML")
        }
    }
}

class SettingsWidgetBrowser: Codable, ObservableObject {
    var id: UUID = .init()
    @Published var source: SettingsWidgetBrowserSource = .url
    @Published var url: String = ""
    @Published var fileName: String = ""
    @Published var html: String = ""
    @Published var width: Int = 500
    @Published var height: Int = 500
    @Published var matchSceneSize: Bool = false
    @Published var mode: SettingsWidgetBrowserMode = .periodicAudioAndVideo
    @Published var baseFps: Float = 5.0
    @Published var styleSheet: String = ""
    @Published var moblinAccess: Bool = false
    @Published var speechToText: Bool = false
    @Published var localOnly: Bool = false

    init() {}

    enum CodingKeys: CodingKey {
        case id
        case source
        case url
        case fileName
        case html
        case width
        case height
        case matchSceneSize
        case audioOnly
        case mode
        case fps
        case styleSheet
        case moblinAccess
        case speechToText
        case localOnly
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.source, source)
        try container.encode(.url, url)
        try container.encode(.fileName, fileName)
        try container.encode(.html, html)
        try container.encode(.width, width)
        try container.encode(.height, height)
        try container.encode(.matchSceneSize, matchSceneSize)
        try container.encode(.mode, mode)
        try container.encode(.fps, baseFps)
        try container.encode(.styleSheet, styleSheet)
        try container.encode(.moblinAccess, moblinAccess)
        try container.encode(.speechToText, speechToText)
        try container.encode(.localOnly, localOnly)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        source = container.decode(.source, SettingsWidgetBrowserSource.self, .url)
        url = container.decode(.url, String.self, "")
        fileName = container.decode(.fileName, String.self, "")
        html = container.decode(.html, String.self, "")
        width = container.decode(.width, Int.self, 500)
        height = container.decode(.height, Int.self, 500)
        matchSceneSize = container.decode(.matchSceneSize, Bool.self, false)
        if let decodedMode = try? container.decode(SettingsWidgetBrowserMode.self, forKey: .mode) {
            mode = decodedMode
        } else {
            let audioOnly = container.decode(.audioOnly, Bool.self, false)
            mode = audioOnly ? .audioAndVideoOnly : .periodicAudioAndVideo
        }
        baseFps = container.decode(.fps, Float.self, 5.0)
        styleSheet = container.decode(.styleSheet, String.self, "")
        moblinAccess = container.decode(.moblinAccess, Bool.self, false)
        speechToText = container.decode(.speechToText, Bool.self, false)
        localOnly = container.decode(.localOnly, Bool.self, false)
    }

    func getRequest() -> URLRequest? {
        switch source {
        case .url:
            guard let url = URL(string: url) else {
                return nil
            }
            return URLRequest(url: url)
        case .files:
            guard !fileName.isEmpty else {
                return nil
            }
            return URLRequest(url: makeBrowserFilesUrl(id: id))
        case .html:
            guard !html.isEmpty else {
                return nil
            }
            return URLRequest(url: makeBrowserFilesUrl(id: id))
        }
    }

    func getHtml() -> String? {
        source == .html ? html : nil
    }
}

class SettingsWidgetMap: Codable {
    var northUp: Bool = false
    var delay: Double = 0.0
    var size: Double = 1000

    init() {}

    enum CodingKeys: CodingKey {
        case northUp
        case delay
        case scale
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.northUp, northUp)
        try container.encode(.delay, delay)
        try container.encode(.scale, size)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        northUp = container.decode(.northUp, Bool.self, false)
        delay = container.decode(.delay, Double.self, 0.0)
        size = container.decode(.scale, Double.self, 1000)
    }

    func clone() -> SettingsWidgetMap {
        let new = SettingsWidgetMap()
        new.northUp = northUp
        new.delay = delay
        new.size = size
        return new
    }
}

class SettingsWidgetScene: Codable, ObservableObject {
    @Published var sceneId: UUID?

    enum CodingKeys: CodingKey {
        case sceneId
    }

    init() {}

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.sceneId, sceneId)
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        sceneId = container.decode(.sceneId, UUID?.self, nil)
    }
}

class SettingsWidgetQrCode: Codable {
    var message = ""

    func clone() -> SettingsWidgetQrCode {
        let new = SettingsWidgetQrCode()
        new.message = message
        return new
    }
}

enum SettingsWidgetAlertPositionType: String, Codable, CaseIterable {
    case scene = "Scene"
    case face = "Face"

    func toString() -> String {
        switch self {
        case .scene:
            String(localized: "Scene")
        case .face:
            String(localized: "Face")
        }
    }
}

class SettingsWidgetAlertFacePosition: Codable {
    var x: Double = 0.25
    var y: Double = 0.25
    var width: Double = 0.5
    var height: Double = 0.5

    func clone() -> SettingsWidgetAlertFacePosition {
        let new = SettingsWidgetAlertFacePosition()
        new.x = x
        new.y = y
        new.width = width
        new.height = height
        return new
    }
}

enum SettingsWidgetAlertsAlertMediaType: String, CaseIterable, Codable {
    case gifAndSound
    case video

    func toString() -> LocalizedStringKey {
        switch self {
        case .gifAndSound:
            "GIF and sound"
        case .video:
            "Video"
        }
    }
}

class SettingsWidgetAlertsAlert: Codable, ObservableObject, @unchecked Sendable {
    var id: UUID = .init()
    var enabled: Bool = true
    @Published var mediaType: SettingsWidgetAlertsAlertMediaType = .gifAndSound
    @Published var imageId: UUID = .init()
    @Published var imageLoopCount: Int = 1
    @Published var soundId: UUID? = .init()
    @Published var videoName: String = ""
    var textColor: RgbColor = .init(red: 255, green: 255, blue: 255)
    var accentColor: RgbColor = .init(red: 0xFD, green: 0xFB, blue: 0x67)
    var fontSize: Int = 45
    var fontDesign: SettingsFontDesign = .monospaced
    var fontWeight: SettingsFontWeight = .bold
    var textToSpeechEnabled: Bool = true
    var textToSpeechDelay: Double = 1.5
    @Published var textToSpeechLanguageVoices: [String: SettingsVoice] = .init()
    @Published var positionType: SettingsWidgetAlertPositionType = .scene
    var facePosition: SettingsWidgetAlertFacePosition = .init()

    init() {}

    enum CodingKeys: CodingKey {
        case id
        case enabled
        case mediaType
        case imageId
        case imageLoopCount
        case soundId
        case videoName
        case textColor
        case accentColor
        case fontSize
        case fontDesign
        case fontWeight
        case textToSpeechEnabled
        case textToSpeechDelay
        case textToSpeechLanguageVoices
        case positionType
        case facePosition
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.enabled, enabled)
        try container.encode(.mediaType, mediaType)
        try container.encode(.imageId, imageId)
        try container.encode(.imageLoopCount, imageLoopCount)
        try container.encode(.soundId, soundId)
        try container.encode(.videoName, videoName)
        try container.encode(.textColor, textColor)
        try container.encode(.accentColor, accentColor)
        try container.encode(.fontSize, fontSize)
        try container.encode(.fontDesign, fontDesign)
        try container.encode(.fontWeight, fontWeight)
        try container.encode(.textToSpeechEnabled, textToSpeechEnabled)
        try container.encode(.textToSpeechDelay, textToSpeechDelay)
        try container.encode(.textToSpeechLanguageVoices, textToSpeechLanguageVoices)
        try container.encode(.positionType, positionType)
        try container.encode(.facePosition, facePosition)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        enabled = container.decode(.enabled, Bool.self, true)
        mediaType = container.decode(.mediaType, SettingsWidgetAlertsAlertMediaType.self, .gifAndSound)
        imageId = container.decode(.imageId, UUID.self, .init())
        imageLoopCount = container.decode(.imageLoopCount, Int.self, 1)
        soundId = container.decode(.soundId, UUID?.self, .init())
        videoName = container.decode(.videoName, String.self, "")
        textColor = container.decode(.textColor, RgbColor.self, .init(red: 255, green: 255, blue: 255))
        accentColor = container.decode(.accentColor, RgbColor.self, .init(red: 0xFD, green: 0xFB, blue: 0x67))
        fontSize = container.decode(.fontSize, Int.self, 45)
        fontDesign = container.decode(.fontDesign, SettingsFontDesign.self, .monospaced)
        fontWeight = container.decode(.fontWeight, SettingsFontWeight.self, .bold)
        textToSpeechEnabled = container.decode(.textToSpeechEnabled, Bool.self, true)
        textToSpeechDelay = container.decode(.textToSpeechDelay, Double.self, 1.5)
        textToSpeechLanguageVoices = container.decode(.textToSpeechLanguageVoices,
                                                      [String: SettingsVoice].self,
                                                      .init())
        for (languageCode, voice) in container.decode(
            .textToSpeechLanguageVoices,
            [String: String].self,
            .init()
        ) {
            let settingsVoice = SettingsVoice()
            settingsVoice.apple.voice = voice
            textToSpeechLanguageVoices[languageCode] = settingsVoice
        }
        positionType = container.decode(.positionType, SettingsWidgetAlertPositionType.self, .scene)
        facePosition = container.decode(.facePosition, SettingsWidgetAlertFacePosition.self, .init())
    }

    func isTextToSpeechEnabled() -> Bool {
        enabled && textToSpeechEnabled
    }

    func makeVideoFilename() -> String? {
        guard let fileExtension = URL(string: "file:///\(videoName)")?.pathExtension else {
            return nil
        }
        return "\(id).\(fileExtension)"
    }

    func clone() -> SettingsWidgetAlertsAlert {
        let new = SettingsWidgetAlertsAlert()
        new.id = id
        new.enabled = enabled
        new.mediaType = mediaType
        new.imageId = imageId
        new.imageLoopCount = imageLoopCount
        new.soundId = soundId
        new.videoName = videoName
        new.textColor = textColor
        new.accentColor = accentColor
        new.fontSize = fontSize
        new.fontDesign = fontDesign
        new.fontWeight = fontWeight
        new.textToSpeechEnabled = textToSpeechEnabled
        new.textToSpeechDelay = textToSpeechDelay
        new.textToSpeechLanguageVoices = textToSpeechLanguageVoices
        new.positionType = positionType
        new.facePosition = facePosition.clone()
        return new
    }
}

enum SettingsWidgetAlertsCheerBitsAlertOperator: String, Codable, CaseIterable {
    case equal = "="
    case greaterEqual = ">="

    init(from decoder: any Decoder) throws {
        self = try SettingsWidgetAlertsCheerBitsAlertOperator(rawValue: decoder.singleValueContainer()
            .decode(RawValue.self)) ??
            .equal
    }
}

let cheerBitsAlertOperators = SettingsWidgetAlertsCheerBitsAlertOperator.allCases.map(\.rawValue)

class SettingsWidgetAlertsCheerBitsAlert: Codable, Identifiable {
    var id: UUID = .init()
    var bits: Int = 1
    var comparisonOperator: SettingsWidgetAlertsCheerBitsAlertOperator = .greaterEqual
    var alert: SettingsWidgetAlertsAlert = .init()

    enum CodingKeys: CodingKey {
        case id
        case bits
        case comparisonOperator
        case alert
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.bits, bits)
        try container.encode(.comparisonOperator, comparisonOperator)
        try container.encode(.alert, alert)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        bits = container.decode(.bits, Int.self, 1)
        comparisonOperator = container.decode(.comparisonOperator,
                                              SettingsWidgetAlertsCheerBitsAlertOperator.self,
                                              .greaterEqual)
        alert = container.decode(.alert, SettingsWidgetAlertsAlert.self, .init())
    }

    func clone() -> SettingsWidgetAlertsCheerBitsAlert {
        let new = SettingsWidgetAlertsCheerBitsAlert()
        new.bits = bits
        new.comparisonOperator = comparisonOperator
        new.alert = alert.clone()
        return new
    }
}

class SettingsWidgetAlertsKickGiftsAlert: Codable, Identifiable {
    var id: UUID = .init()
    var amount: Int = 1
    var comparisonOperator: SettingsWidgetAlertsCheerBitsAlertOperator = .greaterEqual
    var alert: SettingsWidgetAlertsAlert = .init()

    enum CodingKeys: CodingKey {
        case id
        case amount
        case comparisonOperator
        case alert
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.amount, amount)
        try container.encode(.comparisonOperator, comparisonOperator)
        try container.encode(.alert, alert)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        amount = container.decode(.amount, Int.self, 1)
        comparisonOperator = container.decode(.comparisonOperator,
                                              SettingsWidgetAlertsCheerBitsAlertOperator.self,
                                              .greaterEqual)
        alert = container.decode(.alert, SettingsWidgetAlertsAlert.self, .init())
    }

    func clone() -> SettingsWidgetAlertsKickGiftsAlert {
        let new = SettingsWidgetAlertsKickGiftsAlert()
        new.amount = amount
        new.comparisonOperator = comparisonOperator
        new.alert = alert.clone()
        return new
    }
}

private func createDefaultCheerBits() -> [SettingsWidgetAlertsCheerBitsAlert] {
    var cheerBits: [SettingsWidgetAlertsCheerBitsAlert] = []
    for (index, bits) in [1].enumerated() {
        let cheer = SettingsWidgetAlertsCheerBitsAlert()
        cheer.bits = bits
        cheer.alert.enabled = index == 0
        cheerBits.append(cheer)
    }
    return cheerBits
}

private func createDefaultKickGifts() -> [SettingsWidgetAlertsKickGiftsAlert] {
    var kickGifts: [SettingsWidgetAlertsKickGiftsAlert] = []
    for (index, amount) in [1].enumerated() {
        let gift = SettingsWidgetAlertsKickGiftsAlert()
        gift.amount = amount
        gift.alert.enabled = index == 0
        kickGifts.append(gift)
    }
    return kickGifts
}

class SettingsWidgetAlertsTwitch: Codable, ObservableObject {
    var follows: SettingsWidgetAlertsAlert = .init()
    var subscriptions: SettingsWidgetAlertsAlert = .init()
    var raids: SettingsWidgetAlertsAlert = .init()
    var cheers: SettingsWidgetAlertsAlert = .init()
    @Published var cheerBits: [SettingsWidgetAlertsCheerBitsAlert] = createDefaultCheerBits()
    var redemptions: [SettingsWidgetAlertsAlert] = []

    init() {}

    enum CodingKeys: CodingKey {
        case follows
        case subscriptions
        case raids
        case cheers
        case cheerBits
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.follows, follows)
        try container.encode(.subscriptions, subscriptions)
        try container.encode(.raids, raids)
        try container.encode(.cheers, cheers)
        try container.encode(.cheerBits, cheerBits)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        follows = container.decode(.follows, SettingsWidgetAlertsAlert.self, .init())
        subscriptions = container.decode(.subscriptions, SettingsWidgetAlertsAlert.self, .init())
        raids = container.decode(.raids, SettingsWidgetAlertsAlert.self, .init())
        cheers = container.decode(.cheers, SettingsWidgetAlertsAlert.self, .init())
        cheerBits = container.decode(
            .cheerBits,
            [SettingsWidgetAlertsCheerBitsAlert].self,
            createDefaultCheerBits()
        )
    }

    func clone() -> SettingsWidgetAlertsTwitch {
        let new = SettingsWidgetAlertsTwitch()
        new.follows = follows.clone()
        new.subscriptions = subscriptions.clone()
        new.raids = raids.clone()
        new.cheers = cheers.clone()
        new.cheerBits = cheerBits.map { $0.clone() }
        return new
    }
}

class SettingsWidgetAlertsKick: Codable, ObservableObject {
    var subscriptions: SettingsWidgetAlertsAlert = .init()
    var giftedSubscriptions: SettingsWidgetAlertsAlert = .init()
    var hosts: SettingsWidgetAlertsAlert = .init()
    var rewards: SettingsWidgetAlertsAlert = .init()
    @Published var kickGifts: [SettingsWidgetAlertsKickGiftsAlert] = createDefaultKickGifts()

    init() {}

    enum CodingKeys: CodingKey {
        case subscriptions
        case giftedSubscriptions
        case hosts
        case rewards
        case kickGifts
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.subscriptions, subscriptions)
        try container.encode(.giftedSubscriptions, giftedSubscriptions)
        try container.encode(.hosts, hosts)
        try container.encode(.rewards, rewards)
        try container.encode(.kickGifts, kickGifts)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        subscriptions = container.decode(.subscriptions, SettingsWidgetAlertsAlert.self, .init())
        giftedSubscriptions = container.decode(.giftedSubscriptions, SettingsWidgetAlertsAlert.self, .init())
        hosts = container.decode(.hosts, SettingsWidgetAlertsAlert.self, .init())
        rewards = container.decode(.rewards, SettingsWidgetAlertsAlert.self, .init())
        kickGifts = container.decode(
            .kickGifts,
            [SettingsWidgetAlertsKickGiftsAlert].self,
            createDefaultKickGifts()
        )
    }

    func clone() -> SettingsWidgetAlertsKick {
        let new = SettingsWidgetAlertsKick()
        new.subscriptions = subscriptions.clone()
        new.giftedSubscriptions = giftedSubscriptions.clone()
        new.hosts = hosts.clone()
        new.rewards = rewards.clone()
        new.kickGifts = kickGifts.map { $0.clone() }
        return new
    }
}

class SettingsWidgetAlertsMoblinCloud: Codable, ObservableObject {
    var tips: SettingsWidgetAlertsAlert = .init()

    init() {}

    enum CodingKeys: CodingKey {
        case tips
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.tips, tips)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        tips = container.decode(.tips, SettingsWidgetAlertsAlert.self, .init())
    }

    func clone() -> SettingsWidgetAlertsMoblinCloud {
        let new = SettingsWidgetAlertsMoblinCloud()
        new.tips = tips.clone()
        return new
    }
}

enum SettingsWidgetAlertsChatBotCommandImageType: String, Codable, CaseIterable {
    case file = "File"
}

class SettingsWidgetAlertsChatBotCommand: Codable, Identifiable, @unchecked Sendable {
    var id: UUID = .init()
    var name: String = "myname"
    var alert: SettingsWidgetAlertsAlert = .init()
    var imageType: SettingsWidgetAlertsChatBotCommandImageType = .file

    init() {}

    enum CodingKeys: CodingKey {
        case id
        case name
        case alert
        case imageType
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.alert, alert)
        try container.encode(.imageType, imageType)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, "myname")
        alert = container.decode(.alert, SettingsWidgetAlertsAlert.self, .init())
        imageType = container.decode(.imageType, SettingsWidgetAlertsChatBotCommandImageType.self, .file)
    }

    static func cleanName(name: String) -> String {
        name.lowercased().removeAllWhitespaces()
    }

    func clone() -> SettingsWidgetAlertsChatBotCommand {
        let new = SettingsWidgetAlertsChatBotCommand()
        new.name = name
        new.alert = alert.clone()
        new.imageType = imageType
        return new
    }
}

class SettingsWidgetAlertsChatBot: Codable, ObservableObject {
    @Published var commands: [SettingsWidgetAlertsChatBotCommand] = []

    init() {}

    enum CodingKeys: CodingKey {
        case commands
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.commands, commands)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        commands = container.decode(.commands, [SettingsWidgetAlertsChatBotCommand].self, .init())
    }

    func clone() -> SettingsWidgetAlertsChatBot {
        let new = SettingsWidgetAlertsChatBot()
        for command in commands {
            new.commands.append(command.clone())
        }
        return new
    }
}

class SettingsWidgetAlertsSpeechToTextString: Codable, Identifiable {
    var id: UUID = .init()
    var string: String = ""
    var alert: SettingsWidgetAlertsAlert = .init()

    enum CodingKeys: CodingKey {
        case id
        case string
        case alert
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.string, string)
        try container.encode(.alert, alert)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        string = container.decode(.string, String.self, "")
        alert = container.decode(.alert, SettingsWidgetAlertsAlert.self, .init())
    }

    func clone() -> SettingsWidgetAlertsSpeechToTextString {
        let new = SettingsWidgetAlertsSpeechToTextString()
        new.id = id
        new.string = string
        new.alert = alert.clone()
        return new
    }
}

class SettingsWidgetAlertsSpeechToText: Codable, ObservableObject {
    @Published var strings: [SettingsWidgetAlertsSpeechToTextString] = []

    init() {}

    enum CodingKeys: CodingKey {
        case strings
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.strings, strings)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        strings = container.decode(.strings, [SettingsWidgetAlertsSpeechToTextString].self, .init())
    }

    func clone() -> SettingsWidgetAlertsSpeechToText {
        let new = SettingsWidgetAlertsSpeechToText()
        for string in strings {
            new.strings.append(string.clone())
        }
        return new
    }
}

class SettingsTtsMonster: Codable, ObservableObject {
    @Published var apiToken: String = ""

    init() {}

    enum CodingKeys: CodingKey {
        case apiToken
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.apiToken, apiToken)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        apiToken = container.decode(.apiToken, String.self, "")
    }

    func clone() -> SettingsTtsMonster {
        let new = SettingsTtsMonster()
        new.apiToken = apiToken
        return new
    }
}

class SettingsWidgetAlerts: Codable, ObservableObject {
    private static let aiPersonality = "You are rude and gives insulting answers. Answer in a few sentences."
    var twitch: SettingsWidgetAlertsTwitch = .init()
    var kick: SettingsWidgetAlertsKick = .init()
    var moblinCloud: SettingsWidgetAlertsMoblinCloud = .init()
    var chatBot: SettingsWidgetAlertsChatBot = .init()
    var speechToText: SettingsWidgetAlertsSpeechToText = .init()
    var needsSubtitles: Bool = false
    var ai: SettingsOpenAi = .init(personality: aiPersonality)
    @Published var aiEnabled: Bool = false
    var ttsMonster: SettingsTtsMonster = .init()

    init() {}

    enum CodingKeys: CodingKey {
        case twitch
        case kick
        case moblinCloud
        case chatBot
        case speechToText
        case needsSubtitles
        case ai
        case aiEnabled
        case ttsMonster
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.twitch, twitch)
        try container.encode(.kick, kick)
        try container.encode(.moblinCloud, moblinCloud)
        try container.encode(.chatBot, chatBot)
        try container.encode(.speechToText, speechToText)
        try container.encode(.needsSubtitles, needsSubtitles)
        try container.encode(.ai, ai)
        try container.encode(.aiEnabled, aiEnabled)
        try container.encode(.ttsMonster, ttsMonster)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        twitch = container.decode(.twitch, SettingsWidgetAlertsTwitch.self, .init())
        kick = container.decode(.kick, SettingsWidgetAlertsKick.self, .init())
        moblinCloud = container.decode(.moblinCloud, SettingsWidgetAlertsMoblinCloud.self, .init())
        chatBot = container.decode(.chatBot, SettingsWidgetAlertsChatBot.self, .init())
        speechToText = container.decode(.speechToText, SettingsWidgetAlertsSpeechToText.self, .init())
        needsSubtitles = container.decode(.needsSubtitles, Bool.self, false)
        ai = container.decode(
            .ai,
            SettingsOpenAi.self,
            .init(personality: SettingsWidgetAlerts.aiPersonality)
        )
        aiEnabled = container.decode(.aiEnabled, Bool.self, false)
        ttsMonster = container.decode(.ttsMonster, SettingsTtsMonster.self, .init())
    }

    func clone() -> SettingsWidgetAlerts {
        let new = SettingsWidgetAlerts()
        new.twitch = twitch.clone()
        new.kick = kick.clone()
        new.moblinCloud = moblinCloud.clone()
        new.chatBot = chatBot.clone()
        new.speechToText = speechToText.clone()
        new.needsSubtitles = needsSubtitles
        new.ai = ai.clone()
        new.aiEnabled = aiEnabled
        new.ttsMonster = ttsMonster.clone()
        return new
    }
}

enum SettingsSceneSwitchTransition: String, Codable, CaseIterable {
    case blur = "Blur"
    case freeze = "Freeze"
    case blurAndZoom = "Blur & zoom"

    func toString() -> String {
        switch self {
        case .blur:
            String(localized: "Blur")
        case .freeze:
            String(localized: "Freeze")
        case .blurAndZoom:
            String(localized: "Blur & zoom")
        }
    }

    func toVideoUnit() -> SceneSwitchTransition {
        switch self {
        case .blur:
            .blur
        case .freeze:
            .freeze
        case .blurAndZoom:
            .blurAndZoom
        }
    }
}

struct SettingsSensitivity: Codable, Equatable {
    var mouth: Double = 1
    var eyes: Double = 1
}

enum SettingsWidgetVTuberType: String, Codable {
    case vrm = "VRM"
    case live2D = "Live2D"
}

class SettingsWidgetVTuber: Codable, ObservableObject {
    var id: UUID = .init()
    @Published var type: SettingsWidgetVTuberType = .vrm
    @Published var videoSource: SettingsVideoSource = .init()
    @Published var cameraPositionY: Double = 1.37
    @Published var cameraFieldOfView: Double = 18
    @Published var modelName: String = ""
    @Published var mirror: Bool = false
    @Published var sensitivity: SettingsSensitivity = .init()
    @Published var armsAngle: Double = 72.0

    enum CodingKeys: SettingsVideoSourceCodingKeys {
        case id
        case type
        case cameraPosition
        case backCameraId
        case frontCameraId
        case rtmpCameraId
        case srtlaCameraId
        case srtClientCameraId
        case ristCameraId
        case rtspCameraId
        case whipCameraId
        case whepCameraId
        case mobcamCameraId
        case mediaPlayerCameraId
        case screenCaptureCameraId
        case externalCameraId
        case externalCameraName
        case cameraPositionY
        case cameraFieldOfView
        case modelName
        case mirror
        case sensitivity
        case armsAngle
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.type, type)
        try videoSource.encode(to: &container)
        try container.encode(.cameraPositionY, cameraPositionY)
        try container.encode(.cameraFieldOfView, cameraFieldOfView)
        try container.encode(.modelName, modelName)
        try container.encode(.mirror, mirror)
        try container.encode(.sensitivity, sensitivity)
        try container.encode(.armsAngle, armsAngle)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        type = container.decode(.type, SettingsWidgetVTuberType.self, .vrm)
        videoSource = SettingsVideoSource(from: container, defaultCameraPosition: .none)
        cameraPositionY = container.decode(.cameraPositionY, Double.self, 1.37)
        cameraFieldOfView = container.decode(.cameraFieldOfView, Double.self, 18)
        modelName = container.decode(.modelName, String.self, "")
        mirror = container.decode(.mirror, Bool.self, false)
        sensitivity = container.decode(.sensitivity, SettingsSensitivity.self, .init())
        armsAngle = container.decode(.armsAngle, Double.self, 72.0)
    }

    func toCameraId() -> SettingsCameraId {
        videoSource.toCameraId()
    }

    func updateCameraId(settingsCameraId: SettingsCameraId) {
        videoSource.updateCameraId(settingsCameraId: settingsCameraId)
    }
}

class SettingsWidgetPngTuber: Codable, ObservableObject {
    var id: UUID = .init()
    @Published var videoSource: SettingsVideoSource = .init()
    @Published var modelName: String = ""
    @Published var mirror: Bool = false
    @Published var sensitivity: SettingsSensitivity = .init()

    enum CodingKeys: SettingsVideoSourceCodingKeys {
        case id
        case cameraPosition
        case backCameraId
        case frontCameraId
        case rtmpCameraId
        case srtlaCameraId
        case srtClientCameraId
        case ristCameraId
        case rtspCameraId
        case whipCameraId
        case whepCameraId
        case mobcamCameraId
        case mediaPlayerCameraId
        case screenCaptureCameraId
        case externalCameraId
        case externalCameraName
        case modelName
        case mirror
        case sensitivity
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try videoSource.encode(to: &container)
        try container.encode(.modelName, modelName)
        try container.encode(.mirror, mirror)
        try container.encode(.sensitivity, sensitivity)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        videoSource = SettingsVideoSource(from: container, defaultCameraPosition: .none)
        modelName = container.decode(.modelName, String.self, "")
        mirror = container.decode(.mirror, Bool.self, false)
        sensitivity = container.decode(.sensitivity, SettingsSensitivity.self, .init())
    }

    func toCameraId() -> SettingsCameraId {
        videoSource.toCameraId()
    }

    func updateCameraId(settingsCameraId: SettingsCameraId) {
        videoSource.updateCameraId(settingsCameraId: settingsCameraId)
    }
}

class SettingsWidgetSnapshot: Codable, ObservableObject {
    var id: UUID = .init()
    @Published var showtime: Int = 5

    enum CodingKeys: CodingKey {
        case id
        case showtime
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.showtime, showtime)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        showtime = container.decode(.showtime, Int.self, 5)
    }
}

class SettingsWidgetChat: Codable, ObservableObject {
    var id: UUID = .init()
    @Published var fontSize: Float = 19.0
    @Published var font: SettingsFont = .init()
    var usernameColor: RgbColor = .init(red: 255, green: 163, blue: 0)
    @Published var usernameColorColor: Color = RgbColor(red: 255, green: 163, blue: 0).color()
    var messageColor: RgbColor = .init(red: 255, green: 255, blue: 255)
    @Published var messageColorColor: Color = RgbColor(red: 255, green: 255, blue: 255).color()
    var backgroundColor: RgbColor = .init(red: 0, green: 0, blue: 0)
    @Published var backgroundColorColor: Color = RgbColor(red: 0, green: 0, blue: 0).color()
    @Published var backgroundColorEnabled: Bool = false
    var shadowColor: RgbColor = .init(red: 0, green: 0, blue: 0)
    @Published var shadowColorColor: Color = RgbColor(red: 0, green: 0, blue: 0).color()
    @Published var shadowColorEnabled: Bool = true
    @Published var boldUsername: Bool = true
    @Published var boldMessage: Bool = true
    @Published var badges: Bool = true
    let nicknames: SettingsChatNicknames = .init()
    @Published var displayStyle: SettingsChatDisplayStyle = .internationalNameAndUsername
    @Published var sharedChatIcons: Bool = false
    @Published var animatedEmotes: Bool = false
    var heightToBeMigrated: Float = 1
    @Published var maximumNumberOfMessages: Int = 5
    @Published var maximumAge: Int = 30
    @Published var maximumAgeEnabled: Bool = false

    enum CodingKeys: CodingKey {
        case id
        case fontSize
        case fontFamily
        case fontStyle
        case usernameColor
        case messageColor
        case backgroundColor
        case backgroundColorEnabled
        case shadowColor
        case shadowColorEnabled
        case boldUsername
        case boldMessage
        case badges
        case displayStyle
        case sharedChatIcons
        case animatedEmotes
        case height
        case maximumNumberOfMessages
        case maximumAge
        case maximumAgeEnabled
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.fontSize, fontSize)
        try container.encode(.fontFamily, font.family)
        try container.encode(.fontStyle, font.style)
        try container.encode(.usernameColor, usernameColor)
        try container.encode(.messageColor, messageColor)
        try container.encode(.backgroundColor, backgroundColor)
        try container.encode(.backgroundColorEnabled, backgroundColorEnabled)
        try container.encode(.shadowColor, shadowColor)
        try container.encode(.shadowColorEnabled, shadowColorEnabled)
        try container.encode(.boldUsername, boldUsername)
        try container.encode(.boldMessage, boldMessage)
        try container.encode(.badges, badges)
        try container.encode(.displayStyle, displayStyle)
        try container.encode(.sharedChatIcons, sharedChatIcons)
        try container.encode(.animatedEmotes, animatedEmotes)
        try container.encode(.maximumNumberOfMessages, maximumNumberOfMessages)
        try container.encode(.maximumAge, maximumAge)
        try container.encode(.maximumAgeEnabled, maximumAgeEnabled)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        fontSize = container.decode(.fontSize, Float.self, 19.0)
        font.family = container.decode(.fontFamily, String?.self, nil)
        font.style = container.decode(.fontStyle, String.self, "")
        usernameColor = container.decode(.usernameColor, RgbColor.self, .init(red: 255, green: 163, blue: 0))
        usernameColorColor = usernameColor.color()
        messageColor = container.decode(.messageColor, RgbColor.self, .init(red: 255, green: 255, blue: 255))
        messageColorColor = messageColor.color()
        backgroundColor = container.decode(.backgroundColor, RgbColor.self, .init(red: 0, green: 0, blue: 0))
        backgroundColorColor = backgroundColor.color()
        backgroundColorEnabled = container.decode(.backgroundColorEnabled, Bool.self, false)
        shadowColor = container.decode(.shadowColor, RgbColor.self, .init(red: 0, green: 0, blue: 0))
        shadowColorColor = shadowColor.color()
        shadowColorEnabled = container.decode(.shadowColorEnabled, Bool.self, true)
        boldUsername = container.decode(.boldUsername, Bool.self, true)
        boldMessage = container.decode(.boldMessage, Bool.self, true)
        badges = container.decode(.badges, Bool.self, true)
        displayStyle = container.decode(.displayStyle, SettingsChatDisplayStyle.self, .internationalName)
        sharedChatIcons = container.decode(.sharedChatIcons, Bool.self, false)
        animatedEmotes = container.decode(.animatedEmotes, Bool.self, false)
        heightToBeMigrated = container.decode(.height, Float.self, 1)
        maximumNumberOfMessages = container.decode(.maximumNumberOfMessages, Int.self, 5)
        maximumAge = container.decode(.maximumAge, Int.self, 30)
        maximumAgeEnabled = container.decode(.maximumAgeEnabled, Bool.self, false)
    }

    func update(other: SettingsWidgetChat) {
        fontSize = other.fontSize
        font = other.font
        usernameColor = other.usernameColor
        usernameColorColor = other.usernameColorColor
        messageColor = other.messageColor
        messageColorColor = other.messageColorColor
        backgroundColor = other.backgroundColor
        backgroundColorColor = other.backgroundColorColor
        backgroundColorEnabled = other.backgroundColorEnabled
        shadowColor = other.shadowColor
        shadowColorColor = other.shadowColorColor
        shadowColorEnabled = other.shadowColorEnabled
        boldUsername = other.boldUsername
        boldMessage = other.boldMessage
        badges = other.badges
        displayStyle = other.displayStyle
        sharedChatIcons = other.sharedChatIcons
        animatedEmotes = other.animatedEmotes
        maximumNumberOfMessages = other.maximumNumberOfMessages
        maximumAge = other.maximumAge
        maximumAgeEnabled = other.maximumAgeEnabled
    }
}

class SettingsWidgetSlideshowSlide: Codable, ObservableObject, Identifiable {
    var id: UUID = .init()
    @Published var widgetId: UUID?
    @Published var time: Int = 15

    enum CodingKeys: CodingKey {
        case id
        case widgetId
        case time
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.widgetId, widgetId)
        try container.encode(.time, time)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        widgetId = container.decode(.widgetId, UUID.self, .init())
        time = container.decode(.time, Int.self, .init())
    }
}

class SettingsWidgetSlideshow: Codable, ObservableObject {
    var id: UUID = .init()
    @Published var slides: [SettingsWidgetSlideshowSlide] = []

    enum CodingKeys: CodingKey {
        case id
        case slides
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.slides, slides)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        slides = container.decode(.slides, [SettingsWidgetSlideshowSlide].self, [])
    }
}

class SettingsWidgetWheelOfLuckOption: Codable, ObservableObject, Identifiable, Equatable {
    var id: UUID = .init()
    @Published var text: String = ""
    @Published var weight: Int = 1
    @Published var function: SettingsControllerFunction = .unused
    @Published var functionData: SettingsControllerFunctionData = .init()

    static func == (lhs: SettingsWidgetWheelOfLuckOption, rhs: SettingsWidgetWheelOfLuckOption) -> Bool {
        lhs.id == rhs.id
    }

    enum CodingKeys: CodingKey {
        case id
        case text
        case weight
        case function
        case sceneId
        case widgetId
        case gimbalPresetId
        case gimbalMotion
        case macroId
        case streamDeckLayoutId
        case soundId
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.text, text)
        try container.encode(.weight, weight)
        try container.encode(.function, function)
        try container.encode(.sceneId, functionData.sceneId)
        try container.encode(.widgetId, functionData.widgetId)
        try container.encode(.gimbalPresetId, functionData.gimbalPresetId)
        try container.encode(.gimbalMotion, functionData.gimbalMotion)
        try container.encode(.macroId, functionData.macroId)
        try container.encode(.streamDeckLayoutId, functionData.streamDeckLayoutId)
        try container.encode(.soundId, functionData.soundId)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        text = container.decode(.text, String.self, "")
        weight = container.decode(.weight, Int.self, 1)
        function = container.decode(.function, SettingsControllerFunction.self, .unused)
        functionData.sceneId = container.decode(.sceneId, UUID?.self, nil)
        functionData.widgetId = container.decode(.widgetId, UUID?.self, nil)
        functionData.gimbalPresetId = container.decode(.gimbalPresetId, UUID?.self, nil)
        functionData.gimbalMotion = container.decode(.gimbalMotion, SettingsGimbalMotion.self, .kapow)
        functionData.macroId = container.decode(.macroId, UUID?.self, nil)
        functionData.streamDeckLayoutId = container.decode(.streamDeckLayoutId, UUID?.self, nil)
        functionData.soundId = container.decode(.soundId, UUID?.self, nil)
    }
}

class SettingsWidgetWheelOfLuck: Codable, ObservableObject {
    @Published var advanced: Bool = false
    @Published var onlyShowWhenSpinning: Bool = false
    @Published var totalWeight: Int = 1
    @Published var options: [SettingsWidgetWheelOfLuckOption] = []
    @Published var text: String = ""
    @Published var results: [WheelOfLuckSpinResult] = []
    var layoutMigrated: Bool = true

    enum CodingKeys: CodingKey {
        case advanced
        case onlyShowWhenSpinning
        case options
        case layoutMigrated
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.advanced, advanced)
        try container.encode(.onlyShowWhenSpinning, onlyShowWhenSpinning)
        try container.encode(.options, options)
        try container.encode(.layoutMigrated, layoutMigrated)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        advanced = container.decode(.advanced, Bool.self, false)
        onlyShowWhenSpinning = container.decode(.onlyShowWhenSpinning, Bool.self, false)
        options = container.decode(.options, [SettingsWidgetWheelOfLuckOption].self, [])
        layoutMigrated = container.decode(.layoutMigrated, Bool.self, false)
        updateText()
        updateTotalWeight()
    }

    func updateTotalWeight() {
        totalWeight = max(options.reduce(0) { $0 + $1.weight }, 1)
    }

    func appendResult(result: WheelOfLuckSpinResult) {
        results.insert(result, at: 0)
        if results.count > 100 {
            results.removeLast()
        }
    }

    func updateText() {
        text = optionsToText()
    }

    func shuffle() {
        options.shuffle()
        updateText()
    }

    func optionsFromText(text: String) {
        options.removeAll()
        for line in text.trim().split(separator: "\n", omittingEmptySubsequences: false) {
            let option = SettingsWidgetWheelOfLuckOption()
            option.text = line.trim()
            options.append(option)
        }
        if options.isEmpty {
            options.append(SettingsWidgetWheelOfLuckOption())
        }
        updateTotalWeight()
    }

    private func optionsToText() -> String {
        options.map(\.text).joined(separator: "\n")
    }
}

struct SettingsBingoCardSquare: Codable, Identifiable, Equatable {
    var id: UUID = .init()
    var text: String
    var checked: Bool

    init(id: UUID = .init(), text: String, checked: Bool) {
        self.id = id
        self.text = text
        self.checked = checked
    }

    enum CodingKeys: CodingKey {
        case id
        case text
        case checked
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.text, text)
        try container.encode(.checked, checked)
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        text = container.decode(.text, String.self, "")
        checked = container.decode(.checked, Bool.self, false)
    }
}

class SettingsWidgetBingoCard: Codable, ObservableObject {
    private static let baseBackgroundColor = RgbColor.black.withOpacity(opacity: 0.75)
    private static let baseForegroundColor = RgbColor.white
    var backgroundColor: RgbColor = baseBackgroundColor
    @Published var backgroundColorColor: Color = baseBackgroundColor.color()
    var foregroundColor: RgbColor = baseForegroundColor
    @Published var foregroundColorColor: Color = baseForegroundColor.color()
    @Published var squares: [SettingsBingoCardSquare] = []
    @Published var squaresText: String = ""

    enum CodingKeys: CodingKey {
        case backgroundColor
        case foregroundColor
        case squares
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.backgroundColor, backgroundColor)
        try container.encode(.foregroundColor, foregroundColor)
        try container.encode(.squares, squares)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        backgroundColor = container.decode(.backgroundColor, RgbColor.self, Self.baseBackgroundColor)
        backgroundColorColor = backgroundColor.color()
        foregroundColor = container.decode(.foregroundColor, RgbColor.self, Self.baseForegroundColor)
        foregroundColorColor = foregroundColor.color()
        squares = container.decode(.squares, [SettingsBingoCardSquare].self, [])
        squaresText = squares.map(\.text).joined(separator: "\n")
    }

    func squaresTextChanged() {
        let lines = squaresText.split(separator: "\n", omittingEmptySubsequences: false)
        squares.truncate(length: lines.count, create: { .init(text: "", checked: false) })
        for (index, line) in lines.enumerated() {
            squares[index].text = line.trim()
        }
    }

    func uncheckAll() {
        squares = squares.map { .init(text: $0.text, checked: false) }
    }

    func size() -> Int {
        if squares.count <= 4 {
            2
        } else if squares.count <= 9 {
            3
        } else if squares.count <= 16 {
            4
        } else {
            5
        }
    }
}

enum PomodoroPhase: String, Codable {
    case focus = "Focus"
    case shortBreak = "Break"
}

enum PomodoroFocusIcon: String, Codable, CaseIterable {
    case sun = "sun.max"
    case bolt = "bolt.circle"
    case cap = "graduationcap"
    case book = "text.book.closed"
    case play = "arrowtriangle.right.circle"
    case brain = "brain.head.profile"
    case pencil
    case flame
    case timer
    case target

    func toString() -> String {
        switch self {
        case .sun:
            String(localized: "Sun")
        case .bolt:
            String(localized: "Bolt")
        case .cap:
            String(localized: "Cap")
        case .book:
            String(localized: "Book")
        case .play:
            String(localized: "Play")
        case .brain:
            String(localized: "Brain")
        case .pencil:
            String(localized: "Pencil")
        case .flame:
            String(localized: "Flame")
        case .timer:
            String(localized: "Timer")
        case .target:
            String(localized: "Target")
        }
    }
}

enum PomodoroBreakIcon: String, Codable, CaseIterable {
    case cup = "cup.and.saucer"
    case dance = "figure.dance"
    case walk = "figure.walk"
    case music = "music.note"
    case leaf
    case game = "gamecontroller"
    case fork = "fork.knife"

    func toString() -> String {
        switch self {
        case .cup:
            String(localized: "Cup")
        case .dance:
            String(localized: "Dance")
        case .walk:
            String(localized: "Walk")
        case .music:
            String(localized: "Music")
        case .leaf:
            String(localized: "Leaf")
        case .game:
            String(localized: "Controller")
        case .fork:
            String(localized: "Fork and knife")
        }
    }
}

class SettingsWidgetPomodoroTimer: Codable, ObservableObject {
    private static let baseBackgroundColor = RgbColor.black.withOpacity(opacity: 0.75)
    private static let baseForegroundColor = RgbColor.white
    private static let baseFocusColor = RgbColor(red: 122, green: 181, blue: 255)
    private static let baseBreakColor = RgbColor(red: 103, green: 208, blue: 69)
    static let heightToSideRatio = 0.42
    @Published var focusDuration: Int = 30
    @Published var breakDuration: Int = 5
    var widthToBeMigrated: Double = 1.6
    var layoutMigrated: Bool = true
    @Published var focusName: String = "Focus"
    @Published var breakName: String = "Break"
    @Published var focusIcon: PomodoroFocusIcon = .sun
    @Published var breakIcon: PomodoroBreakIcon = .cup
    var backgroundColor: RgbColor = baseBackgroundColor
    @Published var backgroundColorColor: Color = baseBackgroundColor.color()
    var foregroundColor: RgbColor = baseForegroundColor
    @Published var foregroundColorColor: Color = baseForegroundColor.color()
    var focusColor: RgbColor = baseFocusColor
    @Published var focusColorColor: Color = baseFocusColor.color()
    var breakColor: RgbColor = baseBreakColor
    @Published var breakColorColor: Color = baseBreakColor.color()
    @Published var isRunning: Bool = false
    @Published var phase: PomodoroPhase = .focus
    @Published var secondsRemaining: Int = 30 * 60
    @Published var focusToBreakSoundId: UUID?
    @Published var breakToFocusSoundId: UUID?
    @Published var focusToBreakChatMessage: String = ""
    @Published var breakToFocusChatMessage: String = ""
    var onPhaseChanged: ((PomodoroPhase) -> Void)?
    private var timer = MainTimer()

    enum CodingKeys: CodingKey {
        case focusDuration
        case breakDuration
        case width
        case focusName
        case breakName
        case focusIcon
        case breakIcon
        case backgroundColor
        case foregroundColor
        case focusColor
        case breakColor
        case focusToBreakSoundId
        case breakToFocusSoundId
        case focusToBreakChatMessage
        case breakToFocusChatMessage
        case layoutMigrated
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.focusDuration, focusDuration)
        try container.encode(.breakDuration, breakDuration)
        try container.encode(.focusName, focusName)
        try container.encode(.breakName, breakName)
        try container.encode(.focusIcon, focusIcon)
        try container.encode(.breakIcon, breakIcon)
        try container.encode(.backgroundColor, backgroundColor)
        try container.encode(.foregroundColor, foregroundColor)
        try container.encode(.focusColor, focusColor)
        try container.encode(.breakColor, breakColor)
        try container.encode(.focusToBreakSoundId, focusToBreakSoundId)
        try container.encode(.breakToFocusSoundId, breakToFocusSoundId)
        try container.encode(.focusToBreakChatMessage, focusToBreakChatMessage)
        try container.encode(.breakToFocusChatMessage, breakToFocusChatMessage)
        try container.encode(.layoutMigrated, layoutMigrated)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        focusDuration = container.decode(.focusDuration, Int.self, 30)
        breakDuration = container.decode(.breakDuration, Int.self, 5)
        widthToBeMigrated = container.decode(.width, Double.self, 1.6)
        focusName = container.decode(.focusName, String.self, "Focus")
        breakName = container.decode(.breakName, String.self, "Break")
        focusIcon = container.decode(.focusIcon, PomodoroFocusIcon.self, .sun)
        breakIcon = container.decode(.breakIcon, PomodoroBreakIcon.self, .cup)
        backgroundColor = container.decode(.backgroundColor, RgbColor.self, Self.baseBackgroundColor)
        backgroundColorColor = backgroundColor.color()
        foregroundColor = container.decode(.foregroundColor, RgbColor.self, Self.baseForegroundColor)
        foregroundColorColor = foregroundColor.color()
        focusColor = container.decode(.focusColor, RgbColor.self, Self.baseFocusColor)
        focusColorColor = focusColor.color()
        breakColor = container.decode(.breakColor, RgbColor.self, Self.baseBreakColor)
        breakColorColor = breakColor.color()
        focusToBreakSoundId = container.decode(.focusToBreakSoundId, UUID?.self, nil)
        breakToFocusSoundId = container.decode(.breakToFocusSoundId, UUID?.self, nil)
        focusToBreakChatMessage = container.decode(.focusToBreakChatMessage, String.self, "")
        breakToFocusChatMessage = container.decode(.breakToFocusChatMessage, String.self, "")
        layoutMigrated = container.decode(.layoutMigrated, Bool.self, false)
        secondsRemaining = focusDuration * 60
    }

    @MainActor
    func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        timer.startPeriodic(interval: 1.0) { [weak self] in
            self?.tick()
        }
    }

    @MainActor
    func pause() {
        isRunning = false
        timer.stop()
    }

    @MainActor
    func reset() {
        pause()
        phase = .focus
        secondsRemaining = focusDuration * 60
    }

    func focusDurationChanged() {
        if phase == .focus, !isRunning {
            secondsRemaining = focusDuration * 60
        }
    }

    func breakDurationChanged() {
        if phase == .shortBreak, !isRunning {
            secondsRemaining = breakDuration * 60
        }
    }

    func totalSecondsForCurrentPhase() -> Int {
        switch phase {
        case .focus:
            focusDuration * 60
        case .shortBreak:
            breakDuration * 60
        }
    }

    private func tick() {
        if secondsRemaining > 0 {
            secondsRemaining -= 1
        } else {
            advancePhase()
        }
    }

    func advancePhase() {
        switch phase {
        case .focus:
            phase = .shortBreak
            secondsRemaining = breakDuration * 60
        case .shortBreak:
            phase = .focus
            secondsRemaining = focusDuration * 60
        }
        onPhaseChanged?(phase)
    }
}

class SettingsWidgetChatEmoteCombo: Codable, ObservableObject {
    @Published var minimumCombo: Int = 3
    @Published var resetAfter: Int = 5

    enum CodingKeys: CodingKey {
        case minimumCombo
        case resetAfter
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.minimumCombo, minimumCombo)
        try container.encode(.resetAfter, resetAfter)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        minimumCombo = container.decode(.minimumCombo, Int.self, 3)
        resetAfter = container.decode(.resetAfter, Int.self, 5)
    }
}

class SettingsWidget: Codable, Identifiable, Equatable, ObservableObject, Named, @unchecked Sendable {
    static let baseName = String(localized: "My widget")
    @Published var name: String
    var id: UUID = .init()
    @Published var type: SettingsWidgetType = .text
    var text: SettingsWidgetText = .init()
    var browser: SettingsWidgetBrowser = .init()
    var map: SettingsWidgetMap = .init()
    var scene: SettingsWidgetScene = .init()
    var qrCode: SettingsWidgetQrCode = .init()
    var alerts: SettingsWidgetAlerts = .init()
    var videoSource: SettingsWidgetVideoSource = .init()
    var scoreboard: SettingsWidgetScoreboard = .init()
    var vTuber: SettingsWidgetVTuber = .init()
    var pngTuber: SettingsWidgetPngTuber = .init()
    var snapshot: SettingsWidgetSnapshot = .init()
    var chat: SettingsWidgetChat = .init()
    var chatEmoteCombo: SettingsWidgetChatEmoteCombo = .init()
    var slideshow: SettingsWidgetSlideshow = .init()
    var wheelOfLuck: SettingsWidgetWheelOfLuck = .init()
    var bingoCard: SettingsWidgetBingoCard = .init()
    var pomodoroTimer: SettingsWidgetPomodoroTimer = .init()
    @Published var enabled: Bool = true
    @Published var effects: [SettingsVideoEffect] = []

    init(name: String) {
        self.name = name
    }

    static func == (lhs: SettingsWidget, rhs: SettingsWidget) -> Bool {
        lhs.id == rhs.id
    }

    enum CodingKeys: CodingKey {
        case name
        case id
        case type
        case text
        case browser
        case map
        case scene
        case qrCode
        case alerts
        case videoSource
        case scoreboard
        case vTuber
        case pngTuber
        case snapshot
        case chat
        case chatEmoteCombo
        case slideshow
        case wheelOfLuck
        case bingoCard
        case pomodoroTimer
        case enabled
        case effects
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.name, name)
        try container.encode(.id, id)
        try container.encode(.type, type)
        switch type {
        case .text:
            try container.encode(.text, text)
        case .browser:
            try container.encode(.browser, browser)
        case .map:
            try container.encode(.map, map)
        case .scene:
            try container.encode(.scene, scene)
        case .qrCode:
            try container.encode(.qrCode, qrCode)
        case .alerts:
            try container.encode(.alerts, alerts)
        case .videoSource:
            try container.encode(.videoSource, videoSource)
        case .scoreboard:
            try container.encode(.scoreboard, scoreboard)
        case .vTuber:
            try container.encode(.vTuber, vTuber)
        case .pngTuber:
            try container.encode(.pngTuber, pngTuber)
        case .snapshot:
            try container.encode(.snapshot, snapshot)
        case .chat:
            try container.encode(.chat, chat)
        case .chatEmoteCombo:
            try container.encode(.chatEmoteCombo, chatEmoteCombo)
        case .slideshow:
            try container.encode(.slideshow, slideshow)
        case .wheelOfLuck:
            try container.encode(.wheelOfLuck, wheelOfLuck)
        case .bingoCard:
            try container.encode(.bingoCard, bingoCard)
        case .pomodoroTimer:
            try container.encode(.pomodoroTimer, pomodoroTimer)
        case .image:
            break
        }
        try container.encode(.enabled, enabled)
        try container.encode(.effects, effects)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        name = container.decode(.name, String.self, Self.baseName)
        id = container.decode(.id, UUID.self, .init())
        type = container.decode(.type, SettingsWidgetType.self, .text)
        text = container.decode(.text, SettingsWidgetText.self, .init(), when: type == .text)
        browser = container.decode(.browser, SettingsWidgetBrowser.self, .init(), when: type == .browser)
        map = container.decode(.map, SettingsWidgetMap.self, .init(), when: type == .map)
        scene = container.decode(.scene, SettingsWidgetScene.self, .init(), when: type == .scene)
        qrCode = container.decode(.qrCode, SettingsWidgetQrCode.self, .init(), when: type == .qrCode)
        alerts = container.decode(.alerts, SettingsWidgetAlerts.self, .init(), when: type == .alerts)
        videoSource = container.decode(
            .videoSource,
            SettingsWidgetVideoSource.self,
            .init(),
            when: type == .videoSource
        )
        scoreboard = container.decode(
            .scoreboard,
            SettingsWidgetScoreboard.self,
            .init(),
            when: type == .scoreboard
        )
        vTuber = container.decode(.vTuber, SettingsWidgetVTuber.self, .init(), when: type == .vTuber)
        pngTuber = container.decode(.pngTuber, SettingsWidgetPngTuber.self, .init(), when: type == .pngTuber)
        snapshot = container.decode(.snapshot, SettingsWidgetSnapshot.self, .init(), when: type == .snapshot)
        chat = container.decode(.chat, SettingsWidgetChat.self, .init(), when: type == .chat)
        chatEmoteCombo = container.decode(
            .chatEmoteCombo,
            SettingsWidgetChatEmoteCombo.self,
            .init(),
            when: type == .chatEmoteCombo
        )
        slideshow = container.decode(
            .slideshow,
            SettingsWidgetSlideshow.self,
            .init(),
            when: type == .slideshow
        )
        wheelOfLuck = container.decode(
            .wheelOfLuck,
            SettingsWidgetWheelOfLuck.self,
            .init(),
            when: type == .wheelOfLuck
        )
        bingoCard = container.decode(
            .bingoCard,
            SettingsWidgetBingoCard.self,
            .init(),
            when: type == .bingoCard
        )
        pomodoroTimer = container.decode(
            .pomodoroTimer,
            SettingsWidgetPomodoroTimer.self,
            .init(),
            when: type == .pomodoroTimer
        )
        enabled = container.decode(.enabled, Bool.self, true)
        effects = container.decode(.effects, [SettingsVideoEffect].self, [])
        migrateFromOlderVersions()
    }

    private func migrateFromOlderVersions() {
        if type == .videoSource, !effects.contains(where: { $0.type == .shape }) {
            let shape = SettingsVideoEffectShape()
            shape.cornerRadius = 0
            var updated = false
            if videoSource.cornerRadius != 0 || videoSource.borderWidth != 0 {
                shape.cornerRadius = videoSource.cornerRadius
                shape.borderWidth = videoSource.borderWidth
                shape.borderColor = videoSource.borderColor
                shape.borderColorColor = videoSource.borderColorColor
                updated = true
                videoSource.cornerRadius = 0
                videoSource.borderWidth = 0
            }
            if videoSource.cropEnabled, !videoSource.trackFaceEnabled {
                shape.cropEnabled = videoSource.cropEnabled
                shape.cropX = videoSource.cropX
                shape.cropY = videoSource.cropY
                shape.cropWidth = videoSource.cropWidth
                shape.cropHeight = videoSource.cropHeight
                updated = true
                videoSource.cropEnabled = false
            }
            if updated {
                let effect = SettingsVideoEffect()
                effect.type = .shape
                effect.shape = shape
                effects.append(effect)
            }
        }
    }

    func removeSecrets() {
        alerts.ai.baseUrl = ""
        alerts.ai.apiKey = ""
        alerts.ttsMonster.apiToken = ""
    }

    func keepSecrets(from old: SettingsWidget) {
        alerts.ai.baseUrl = old.alerts.ai.baseUrl
        alerts.ai.apiKey = old.alerts.ai.apiKey
        alerts.ttsMonster.apiToken = old.alerts.ttsMonster.apiToken
    }

    @MainActor
    func getEffects(model: Model) -> [VideoEffect] {
        effects.filter(\.enabled).map { $0.getEffect(model: model) }
    }

    func image() -> String {
        type.image()
    }

    func getVideoSource() -> SettingsVideoSource? {
        switch type {
        case .videoSource:
            videoSource.videoSource
        case .vTuber:
            vTuber.videoSource
        case .pngTuber:
            pngTuber.videoSource
        default:
            nil
        }
    }

    func hasQuickButtonControls() -> Bool {
        switch type {
        case .text:
            !text.timers.isEmpty
                || !text.stopwatches.isEmpty
                || !text.checkboxes.isEmpty
                || !text.ratings.isEmpty
                || !text.lapTimes.isEmpty
        case .scoreboard:
            [.generic, .padel].contains(scoreboard.sport)
        case .wheelOfLuck, .bingoCard, .pomodoroTimer:
            true
        default:
            false
        }
    }

    func hasPosition() -> Bool {
        [
            .image,
            .browser,
            .text,
            .map,
            .qrCode,
            .alerts,
            .videoSource,
            .vTuber,
            .pngTuber,
            .snapshot,
            .chat,
            .chatEmoteCombo,
            .slideshow,
            .scoreboard,
            .wheelOfLuck,
            .bingoCard,
            .pomodoroTimer,
        ].contains(type)
    }

    func hasSize() -> Bool {
        if isBrowserWithSceneSize() {
            return false
        }
        return [
            .browser,
            .image,
            .map,
            .qrCode,
            .videoSource,
            .vTuber,
            .pngTuber,
            .snapshot,
            .chatEmoteCombo,
            .slideshow,
            .bingoCard,
            .scoreboard,
            .wheelOfLuck,
        ].contains(type)
    }

    func hasWidthAndHeight() -> Bool {
        if isBrowserWithSceneSize() {
            return true
        }
        return [.chat, .pomodoroTimer].contains(type)
    }

    func hasAlignment() -> Bool {
        [
            .image,
            .browser,
            .text,
            .map,
            .qrCode,
            .alerts,
            .videoSource,
            .vTuber,
            .pngTuber,
            .snapshot,
            .chat,
            .chatEmoteCombo,
            .slideshow,
            .scoreboard,
            .wheelOfLuck,
            .bingoCard,
            .pomodoroTimer,
        ].contains(type)
    }

    func hasCrop() -> Bool {
        [.image, .browser, .map, .qrCode, .videoSource, .snapshot].contains(type)
    }

    private func isBrowserWithSceneSize() -> Bool {
        type == .browser && browser.matchSceneSize
    }
}

struct SettingsWidgetLayoutCrop: Equatable {
    var x: Double = 0.0
    var y: Double = 0.0
    var width: Double = 1.0
    var height: Double = 1.0

    func isFull() -> Bool {
        self == .init()
    }

    func region(_ region: CGRect) -> CGRect {
        CGRect(x: region.minX + x * region.width,
               y: region.minY + y * region.height,
               width: width * region.width,
               height: height * region.height)
    }

    func cropped(_ crop: SettingsWidgetLayoutCrop) -> SettingsWidgetLayoutCrop {
        .init(x: x + crop.x * width,
              y: y + crop.y * height,
              width: crop.width * width,
              height: crop.height * height)
    }

    func mirrored() -> SettingsWidgetLayoutCrop {
        .init(x: 1 - x - width, y: y, width: width, height: height)
    }
}

let widgetLayoutWidthAndHeightRange: ClosedRange<Double> = 1 ... 100

struct SettingsWidgetLayout: Equatable {
    var x: Double = 0.0
    var y: Double = 0.0
    var size: Double = 100.0
    var width: Double = 100.0
    var height: Double = 100.0
    var alignment: SettingsAlignment = .topLeft
    var crop: SettingsWidgetLayoutCrop = .init()

    func extent() -> CGRect {
        .init(x: x, y: y, width: size, height: size)
    }

    mutating func resetCenterOffsets() {
        if alignment.isHorizontalCenter() {
            x = 0
        }
        if alignment.isVerticalCenter() {
            y = 0
        }
    }
}

class SettingsSceneWidget: Codable, Identifiable, Equatable, ObservableObject, @unchecked Sendable {
    static func == (lhs: SettingsSceneWidget, rhs: SettingsSceneWidget) -> Bool {
        lhs.id == rhs.id
    }

    var id: UUID = .init()
    @Published var widgetId: UUID
    @Published var layout: SettingsWidgetLayout = .init()
    var centerOffsetMigrated: Bool = true
    var widthAndHeightMigrated: Bool = true

    init(widgetId: UUID) {
        self.widgetId = widgetId
    }

    convenience init(widget: SettingsWidget) {
        self.init(widgetId: widget.id)
        switch widget.type {
        case .image, .slideshow:
            layout.size = 30
        case .map, .qrCode:
            layout.size = 23
        case .videoSource, .vTuber, .pngTuber:
            layout.size = 28
            layout.alignment = .bottomRight
        case .snapshot:
            layout.size = 40
            layout.alignment = .topRight
        case .chat:
            layout.alignment = .bottomLeft
            layout.width = 20
        case .chatEmoteCombo:
            layout.x = 2
            layout.y = 25
            layout.size = 10
        case .alerts:
            layout.x = 20
            layout.y = 5
        case .scoreboard:
            layout.size = defaultScoreboardSize
            layout.x = 0.78
            layout.y = 1.388
            switch widget.scoreboard.sport {
            case .golfFullScorecard:
                layout.alignment = .bottomRight
            default:
                break
            }
        case .wheelOfLuck:
            layout.alignment = .topRight
            layout.x = 1.3
            layout.y = 31
            layout.size = 37
        case .bingoCard:
            layout.alignment = .topRight
            layout.x = 1.3
            layout.y = 33
            layout.size = 33
        case .pomodoroTimer:
            layout.alignment = .topRight
            layout.x = 0.78
            layout.y = 1.388
            layout.width = 18
            layout.height = 8.4
        default:
            break
        }
    }

    enum CodingKeys: CodingKey {
        case widgetId
        case id
        case x
        case y
        case size
        case width
        case height
        case alignment
        case cropX
        case cropY
        case cropWidth
        case cropHeight
        case centerOffsetMigrated
        case widthAndHeightMigrated
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.widgetId, widgetId)
        try container.encode(.id, id)
        try container.encode(.x, layout.x)
        try container.encode(.y, layout.y)
        try container.encode(.size, layout.size)
        try container.encode(.width, layout.width)
        try container.encode(.height, layout.height)
        try container.encode(.alignment, layout.alignment)
        try container.encode(.cropX, layout.crop.x)
        try container.encode(.cropY, layout.crop.y)
        try container.encode(.cropWidth, layout.crop.width)
        try container.encode(.cropHeight, layout.crop.height)
        try container.encode(.centerOffsetMigrated, centerOffsetMigrated)
        try container.encode(.widthAndHeightMigrated, widthAndHeightMigrated)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        widgetId = container.decode(.widgetId, UUID.self, .init())
        id = container.decode(.id, UUID.self, .init())
        layout.x = container.decode(.x, Double.self, 0.0)
        layout.y = container.decode(.y, Double.self, 0.0)
        layout.size = container.decode(.size, Double.self, 100.0)
        layout.width = container.decode(.width, Double.self, 100.0)
        layout.height = container.decode(.height, Double.self, 100.0)
        layout.alignment = container.decode(.alignment, SettingsAlignment.self, .topLeft)
        layout.crop.x = container.decode(.cropX, Double.self, 0.0)
        layout.crop.y = container.decode(.cropY, Double.self, 0.0)
        layout.crop.width = container.decode(.cropWidth, Double.self, 1.0)
        layout.crop.height = container.decode(.cropHeight, Double.self, 1.0)
        centerOffsetMigrated = container.decode(.centerOffsetMigrated, Bool.self, false)
        widthAndHeightMigrated = container.decode(.widthAndHeightMigrated, Bool.self, false)
        if !centerOffsetMigrated {
            layout.resetCenterOffsets()
            centerOffsetMigrated = true
        }
    }

    func clone() -> SettingsSceneWidget {
        let new = SettingsSceneWidget(widgetId: widgetId)
        new.layout = layout
        return new
    }
}

enum SettingsSceneCameraPosition: String, Codable, CaseIterable {
    case back = "Back"
    case front = "Front"
    case rtmp = "RTMP"
    case external = "External"
    case srtla = "SRT(LA)"
    case srtClient = "SRT client"
    case rist = "RIST"
    case rtsp = "RTSP"
    case whip = "WHIP"
    case whep = "WHEP"
    case mobcam = "Mobcam"
    case mediaPlayer = "Media player"
    case screenCapture = "Screen capture"
    case backTripleLowEnergy = "Back triple"
    case backDualLowEnergy = "Back dual"
    case backWideDualLowEnergy = "Back wide dual"
    case none = "None"

    init(from decoder: any Decoder) throws {
        self = try SettingsSceneCameraPosition(rawValue: decoder.singleValueContainer()
            .decode(RawValue.self)) ?? .back
    }

    func isBuiltin() -> Bool {
        builtinCameraPositions.contains(self)
    }
}

private let builtinCameraPositions: [SettingsSceneCameraPosition] = [
    .back,
    .front,
    .backTripleLowEnergy,
    .backDualLowEnergy,
    .backWideDualLowEnergy,
]

protocol SettingsVideoSourceCodingKeys: CodingKey {
    static var cameraPosition: Self { get }
    static var backCameraId: Self { get }
    static var frontCameraId: Self { get }
    static var rtmpCameraId: Self { get }
    static var srtlaCameraId: Self { get }
    static var srtClientCameraId: Self { get }
    static var ristCameraId: Self { get }
    static var rtspCameraId: Self { get }
    static var whipCameraId: Self { get }
    static var whepCameraId: Self { get }
    static var mobcamCameraId: Self { get }
    static var mediaPlayerCameraId: Self { get }
    static var screenCaptureCameraId: Self { get }
    static var externalCameraId: Self { get }
    static var externalCameraName: Self { get }
}

struct SettingsVideoSource {
    var cameraPosition: SettingsSceneCameraPosition = .none
    var backCameraId: CameraId = bestBackCameraId
    var frontCameraId: CameraId = bestFrontCameraId
    var rtmpCameraId: UUID = .init()
    var srtlaCameraId: UUID = .init()
    var srtClientCameraId: UUID = .init()
    var ristCameraId: UUID = .init()
    var rtspCameraId: UUID = .init()
    var whipCameraId: UUID = .init()
    var whepCameraId: UUID = .init()
    var mobcamCameraId: UUID = .init()
    var mediaPlayerCameraId: UUID = .init()
    var screenCaptureCameraId: UUID = defaultScreenCaptureCameraId
    var externalCameraId: CameraId = ""
    private var externalCameraName: String = ""

    init() {}

    init(from container: KeyedDecodingContainer<some SettingsVideoSourceCodingKeys>,
         defaultCameraPosition: SettingsSceneCameraPosition)
    {
        cameraPosition = decodeCameraPosition(container, .cameraPosition, defaultCameraPosition)
        backCameraId = decodeCameraId(container, .backCameraId, bestBackCameraId)
        frontCameraId = decodeCameraId(container, .frontCameraId, bestFrontCameraId)
        rtmpCameraId = container.decode(.rtmpCameraId, UUID.self, .init())
        srtlaCameraId = container.decode(.srtlaCameraId, UUID.self, .init())
        srtClientCameraId = container.decode(.srtClientCameraId, UUID.self, .init())
        ristCameraId = container.decode(.ristCameraId, UUID.self, .init())
        rtspCameraId = container.decode(.rtspCameraId, UUID.self, .init())
        whipCameraId = container.decode(.whipCameraId, UUID.self, .init())
        whepCameraId = container.decode(.whepCameraId, UUID.self, .init())
        mobcamCameraId = container.decode(.mobcamCameraId, UUID.self, .init())
        mediaPlayerCameraId = container.decode(.mediaPlayerCameraId, UUID.self, .init())
        screenCaptureCameraId = container.decode(.screenCaptureCameraId,
                                                 UUID.self,
                                                 defaultScreenCaptureCameraId)
        externalCameraId = container.decode(.externalCameraId, String.self, "")
        externalCameraName = container.decode(.externalCameraName, String.self, "")
    }

    func encode(to container: inout KeyedEncodingContainer<some SettingsVideoSourceCodingKeys>) throws {
        try container.encode(.cameraPosition, cameraPosition)
        switch cameraPosition {
        case .back:
            try container.encode(.backCameraId, backCameraId)
        case .front:
            try container.encode(.frontCameraId, frontCameraId)
        case .rtmp:
            try container.encode(.rtmpCameraId, rtmpCameraId)
        case .srtla:
            try container.encode(.srtlaCameraId, srtlaCameraId)
        case .srtClient:
            try container.encode(.srtClientCameraId, srtClientCameraId)
        case .rist:
            try container.encode(.ristCameraId, ristCameraId)
        case .rtsp:
            try container.encode(.rtspCameraId, rtspCameraId)
        case .whip:
            try container.encode(.whipCameraId, whipCameraId)
        case .whep:
            try container.encode(.whepCameraId, whepCameraId)
        case .mobcam:
            try container.encode(.mobcamCameraId, mobcamCameraId)
        case .mediaPlayer:
            try container.encode(.mediaPlayerCameraId, mediaPlayerCameraId)
        case .external:
            try container.encode(.externalCameraId, externalCameraId)
            try container.encode(.externalCameraName, externalCameraName)
        case .screenCapture:
            try container.encode(.screenCaptureCameraId, screenCaptureCameraId)
        case .backTripleLowEnergy, .backDualLowEnergy, .backWideDualLowEnergy, .none:
            break
        }
    }

    func toCameraId() -> SettingsCameraId {
        switch cameraPosition {
        case .back:
            .back(id: backCameraId)
        case .front:
            .front(id: frontCameraId)
        case .rtmp:
            .rtmp(id: rtmpCameraId)
        case .external:
            .external(id: externalCameraId, name: externalCameraName)
        case .srtla:
            .srtla(id: srtlaCameraId)
        case .srtClient:
            .srt(id: srtClientCameraId)
        case .rist:
            .rist(id: ristCameraId)
        case .rtsp:
            .rtsp(id: rtspCameraId)
        case .whip:
            .whip(id: whipCameraId)
        case .whep:
            .whep(id: whepCameraId)
        case .mobcam:
            .mobcam(id: mobcamCameraId)
        case .mediaPlayer:
            .mediaPlayer(id: mediaPlayerCameraId)
        case .screenCapture:
            .screenCapture(id: screenCaptureCameraId)
        case .backTripleLowEnergy:
            .backTripleLowEnergy
        case .backDualLowEnergy:
            .backDualLowEnergy
        case .backWideDualLowEnergy:
            .backWideDualLowEnergy
        case .none:
            .none
        }
    }

    mutating func updateCameraId(settingsCameraId: SettingsCameraId) {
        switch settingsCameraId {
        case let .back(id: id):
            cameraPosition = .back
            backCameraId = id
        case let .front(id: id):
            cameraPosition = .front
            frontCameraId = id
        case let .rtmp(id: id):
            cameraPosition = .rtmp
            rtmpCameraId = id
        case let .srtla(id: id):
            cameraPosition = .srtla
            srtlaCameraId = id
        case let .srt(id: id):
            cameraPosition = .srtClient
            srtClientCameraId = id
        case let .rist(id: id):
            cameraPosition = .rist
            ristCameraId = id
        case let .rtsp(id: id):
            cameraPosition = .rtsp
            rtspCameraId = id
        case let .whip(id: id):
            cameraPosition = .whip
            whipCameraId = id
        case let .whep(id: id):
            cameraPosition = .whep
            whepCameraId = id
        case let .mobcam(id: id):
            cameraPosition = .mobcam
            mobcamCameraId = id
        case let .mediaPlayer(id: id):
            cameraPosition = .mediaPlayer
            mediaPlayerCameraId = id
        case let .external(id: id, name: name):
            cameraPosition = .external
            externalCameraId = id
            externalCameraName = name
        case let .screenCapture(id: id):
            cameraPosition = .screenCapture
            screenCaptureCameraId = id
        case .backTripleLowEnergy:
            cameraPosition = .backTripleLowEnergy
        case .backDualLowEnergy:
            cameraPosition = .backDualLowEnergy
        case .backWideDualLowEnergy:
            cameraPosition = .backWideDualLowEnergy
        case .none:
            cameraPosition = .none
        }
    }

    func isCaptureDevice() -> Bool {
        switch cameraPosition {
        case .back:
            true
        case .backWideDualLowEnergy:
            true
        case .backDualLowEnergy:
            true
        case .backTripleLowEnergy:
            true
        case .front:
            true
        case .external:
            true
        default:
            false
        }
    }

    func getCaptureDeviceCameraId() -> CameraId? {
        switch cameraPosition {
        case .back:
            backCameraId
        case .front:
            frontCameraId
        case .external:
            externalCameraId
        default:
            nil
        }
    }

    func getBufferedCameraId() -> UUID? {
        switch cameraPosition {
        case .rtmp:
            rtmpCameraId
        case .srtla:
            srtlaCameraId
        case .srtClient:
            srtClientCameraId
        case .rist:
            ristCameraId
        case .rtsp:
            rtspCameraId
        case .whip:
            whipCameraId
        case .whep:
            whepCameraId
        case .mobcam:
            mobcamCameraId
        case .mediaPlayer:
            mediaPlayerCameraId
        case .screenCapture:
            screenCaptureCameraId
        default:
            nil
        }
    }

    func isNetwork(cameraId: UUID) -> Bool {
        switch cameraPosition {
        case .rtmp:
            cameraId == rtmpCameraId
        case .srtla:
            cameraId == srtlaCameraId
        case .srtClient:
            cameraId == srtClientCameraId
        case .rist:
            cameraId == ristCameraId
        case .rtsp:
            cameraId == rtspCameraId
        case .whip:
            cameraId == whipCameraId
        case .whep:
            cameraId == whepCameraId
        case .mobcam:
            cameraId == mobcamCameraId
        default:
            false
        }
    }
}

class SettingsWidgetVideoSource: Codable, ObservableObject {
    @Published var cornerRadius: Float = 0
    @Published var videoSource: SettingsVideoSource = .init()
    var cropEnabled: Bool = false
    var cropX: Double = 0.25
    var cropY: Double = 0.0
    var cropWidth: Double = 0.5
    var cropHeight: Double = 1.0
    @Published var rotation: Double = 0.0
    @Published var trackFaceEnabled: Bool = false
    @Published var trackFaceZoom: Double = 0.75
    @Published var faceEffectsEnabled: Bool = false
    @Published var mirror: Bool = false
    @Published var borderWidth: Double = 0
    var borderColor: RgbColor = .init(red: 0, green: 0, blue: 0)
    @Published var borderColorColor: Color = .clear

    enum CodingKeys: SettingsVideoSourceCodingKeys {
        case cornerRadius
        case cameraPosition
        case backCameraId
        case frontCameraId
        case rtmpCameraId
        case srtlaCameraId
        case srtClientCameraId
        case ristCameraId
        case rtspCameraId
        case whipCameraId
        case whepCameraId
        case mobcamCameraId
        case mediaPlayerCameraId
        case screenCaptureCameraId
        case externalCameraId
        case externalCameraName
        case cropEnabled
        case cropX
        case cropY
        case cropWidth
        case cropHeight
        case rotation
        case trackFaceEnabled
        case trackFaceZoom
        case faceEffectsEnabled
        case mirror
        case borderWidth
        case borderColor
    }

    init() {
        borderColorColor = borderColor.color()
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.cornerRadius, cornerRadius)
        try videoSource.encode(to: &container)
        try container.encode(.cropEnabled, cropEnabled)
        try container.encode(.cropX, cropX)
        try container.encode(.cropY, cropY)
        try container.encode(.cropWidth, cropWidth)
        try container.encode(.cropHeight, cropHeight)
        try container.encode(.rotation, rotation)
        try container.encode(.trackFaceEnabled, trackFaceEnabled)
        try container.encode(.trackFaceZoom, trackFaceZoom)
        try container.encode(.faceEffectsEnabled, faceEffectsEnabled)
        try container.encode(.mirror, mirror)
        try container.encode(.borderWidth, borderWidth)
        try container.encode(.borderColor, borderColor)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        cornerRadius = container.decode(.cornerRadius, Float.self, 0)
        videoSource = SettingsVideoSource(from: container, defaultCameraPosition: .none)
        cropEnabled = container.decode(.cropEnabled, Bool.self, false)
        cropX = container.decode(.cropX, Double.self, 0.25)
        cropY = container.decode(.cropY, Double.self, 0.0)
        cropWidth = container.decode(.cropWidth, Double.self, 0.5)
        cropHeight = container.decode(.cropHeight, Double.self, 1.0)
        rotation = container.decode(.rotation, Double.self, 0.0)
        trackFaceEnabled = container.decode(.trackFaceEnabled, Bool.self, false)
        trackFaceZoom = container.decode(.trackFaceZoom, Double.self, 0.75)
        faceEffectsEnabled = container.decode(.faceEffectsEnabled, Bool.self, false)
        mirror = container.decode(.mirror, Bool.self, false)
        borderWidth = container.decode(.borderWidth, Double.self, 0)
        borderColor = container.decode(.borderColor, RgbColor.self, .init(red: 0, green: 0, blue: 0))
        borderColorColor = borderColor.color()
    }

    func toEffectSettings() -> VideoSourceEffectSettings {
        VideoSourceEffectSettings(rotation: rotation,
                                  trackFaceEnabled: trackFaceEnabled,
                                  trackFaceZoom: 1.5 + (1 - trackFaceZoom) * 4,
                                  mirror: mirror,
                                  faceEffectsEnabled: faceEffectsEnabled)
    }

    func toCameraId() -> SettingsCameraId {
        videoSource.toCameraId()
    }

    func updateCameraId(settingsCameraId: SettingsCameraId) {
        videoSource.updateCameraId(settingsCameraId: settingsCameraId)
    }
}

enum SettingsWidgetScoreboardSport: String, Codable, CaseIterable {
    case generic
    case padel
    case golf
    case golfFullScorecard
    case basketball
    case generic2
    case genericSets
    case hockey
    case football
    case tennis
    case volleyball

    func toString() -> String {
        switch self {
        case .generic:
            String(localized: "Generic")
        case .padel:
            String(localized: "Padel")
        case .golf:
            String(localized: "Golf")
        case .golfFullScorecard:
            String(localized: "Golf full scorecard")
        case .basketball:
            String(localized: "Basketball")
        case .generic2:
            String(localized: "Generic 2")
        case .genericSets:
            String(localized: "Generic sets")
        case .hockey:
            String(localized: "Hockey")
        case .football:
            String(localized: "Football")
        case .tennis:
            String(localized: "Tennis")
        case .volleyball:
            String(localized: "Volleyball")
        }
    }
}

enum SettingsWidgetScoreboardLayout: Codable, CaseIterable {
    case stacked
    case stackedInline
    case sideBySide
    case stackHistory

    func toString() -> String {
        switch self {
        case .stacked:
            String(localized: "Stacked")
        case .stackedInline:
            String(localized: "Stacked inline")
        case .sideBySide:
            String(localized: "Side by side")
        case .stackHistory:
            String(localized: "Stack history")
        }
    }
}

class SettingsWidgetScoreboardPlayer: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "🇸🇪 Moblin")
    var id: UUID = .init()
    @Published var name: String = baseName

    enum CodingKeys: CodingKey {
        case id
        case name
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
    }
}

class SettingsWidgetScoreboardScore: Codable, Identifiable {
    var home: Int = 0
    var away: Int = 0

    enum CodingKeys: CodingKey {
        case home
        case away
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.home, home)
        try container.encode(.away, away)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        home = container.decode(.home, Int.self, 0)
        away = container.decode(.away, Int.self, 0)
    }
}

enum SettingsWidgetPadelScoreboardGameType: String, Codable, CaseIterable {
    case doubles = "Double"
    case singles = "Single"

    func toString() -> String {
        switch self {
        case .doubles:
            String(localized: "Doubles")
        case .singles:
            String(localized: "Singles")
        }
    }
}

enum SettingsWidgetScoreboardScoreIncrement {
    case home
    case away
}

class SettingsWidgetPadelScoreboard: Codable, ObservableObject {
    @Published var type: SettingsWidgetPadelScoreboardGameType = .doubles
    @Published var homePlayer1: UUID = .init()
    @Published var homePlayer2: UUID = .init()
    @Published var awayPlayer1: UUID = .init()
    @Published var awayPlayer2: UUID = .init()
    var score: [SettingsWidgetScoreboardScore] = [.init()]
    var scoreChanges: [SettingsWidgetScoreboardScoreIncrement] = []

    enum CodingKeys: CodingKey {
        case type
        case homePlayer1
        case homePlayer2
        case awayPlayer1
        case awayPlayer2
        case score
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.type, type)
        try container.encode(.homePlayer1, homePlayer1)
        try container.encode(.homePlayer2, homePlayer2)
        try container.encode(.awayPlayer1, awayPlayer1)
        try container.encode(.awayPlayer2, awayPlayer2)
        try container.encode(.score, score)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        type = container.decode(.type, SettingsWidgetPadelScoreboardGameType.self, .doubles)
        homePlayer1 = container.decode(.homePlayer1, UUID.self, .init())
        homePlayer2 = container.decode(.homePlayer2, UUID.self, .init())
        awayPlayer1 = container.decode(.awayPlayer1, UUID.self, .init())
        awayPlayer2 = container.decode(.awayPlayer2, UUID.self, .init())
        score = container.decode(.score, [SettingsWidgetScoreboardScore].self, [.init()])
    }
}

class SettingsWidgetGolfScoreboardPlayer: Codable, Identifiable, ObservableObject, @unchecked Sendable {
    private static let defaultScores = Array(repeating: -1, count: 18)
    var id: UUID = .init()
    @Published var name: String = "Player"
    var scores: [Int] = defaultScores
    var color: RgbColor = .white

    enum CodingKeys: CodingKey {
        case id
        case name
        case scores
        case color
    }

    init(name: String = "Player") {
        self.name = name
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.scores, scores)
        try container.encode(.color, color)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, "Player")
        scores = container.decode(.scores, [Int].self, Self.defaultScores)
        color = container.decode(.color, RgbColor.self, .white)
    }

    func totalRelativeToPar(pars: [Int], numberOfHoles: Int) -> Int {
        var total = 0
        for holeIndex in 0 ..< min(numberOfHoles, min(pars.count, scores.count)) {
            let score = scores[holeIndex]
            if score != -1 {
                total += score - pars[holeIndex]
            }
        }
        return total
    }

    func totalStrokes(numberOfHoles: Int) -> Int {
        var total = 0
        for holeIndex in 0 ..< min(numberOfHoles, scores.count) {
            let score = scores[holeIndex]
            if score >= 0 {
                total += score
            }
        }
        return total
    }

    func holesPlayed(numHoles: Int) -> Int {
        scores.prefix(numHoles).count(where: { $0 != -1 })
    }
}

class SettingsWidgetGolfScoreboard: Codable, ObservableObject {
    private static let defaultTitle = "⛳ Masters 2026"
    private static let defaultPars = [4, 4, 3, 4, 5, 4, 3, 4, 4, 4, 4, 3, 5, 4, 4, 3, 4, 5]
    private static let defaultPlayers = [
        SettingsWidgetGolfScoreboardPlayer(name: "Player 1"),
        SettingsWidgetGolfScoreboardPlayer(name: "Player 2"),
    ]
    @Published var title: String = defaultTitle
    @Published var numberOfHoles: Int = 18
    @Published var currentHole: Int = 0
    @Published var pars: [Int] = defaultPars
    @Published var players: [SettingsWidgetGolfScoreboardPlayer] = defaultPlayers
    @Published var playerColors: Bool = false
    @Published var showPars: Bool = true

    enum CodingKeys: CodingKey {
        case eventName
        case numberOfHoles
        case currentHole
        case pars
        case players
        case playerColors
        case showPars
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.eventName, title)
        try container.encode(.numberOfHoles, numberOfHoles)
        try container.encode(.currentHole, currentHole)
        try container.encode(.pars, pars)
        try container.encode(.players, players)
        try container.encode(.playerColors, playerColors)
        try container.encode(.showPars, showPars)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        title = container.decode(.eventName, String.self, Self.defaultTitle)
        numberOfHoles = container.decode(.numberOfHoles, Int.self, 18)
        currentHole = container.decode(.currentHole, Int.self, 0)
        setPars(container.decode(.pars, [Int].self, Self.defaultPars))
        players = container.decode(.players, [SettingsWidgetGolfScoreboardPlayer].self, Self.defaultPlayers)
        playerColors = container.decode(.playerColors, Bool.self, false)
        showPars = container.decode(.showPars, Bool.self, true)
    }

    func setPars(_ pars: [Int]) {
        self.pars = pars
        while self.pars.count < 18 {
            self.pars.append(Self.defaultPars[self.pars.count])
        }
    }

    func numberOfHolesChanged() {
        currentHole = 0
    }
}

enum SettingsWidgetGenericScoreboardClockDirection: Codable, CaseIterable {
    case up
    case down

    func toString() -> String {
        switch self {
        case .up:
            String(localized: "Up")
        case .down:
            String(localized: "Down")
        }
    }
}

class SettingsWidgetGenericScoreboard: Codable, ObservableObject {
    static let baseName = String(localized: "🇸🇪 Moblin")
    private static let baseTitle = "⚽️"
    @Published var home: String = baseName
    @Published var away: String = baseName
    @Published var title: String = baseTitle
    @Published var period: String = "1"
    var clock: SettingsWidgetScoreboardClock = .init()
    var score: SettingsWidgetScoreboardScore = .init()
    var scoreChanges: [SettingsWidgetScoreboardScoreIncrement] = []

    enum CodingKeys: CodingKey {
        case home
        case away
        case title
        case period
        case clock
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.home, home)
        try container.encode(.away, away)
        try container.encode(.title, title)
        try container.encode(.period, period)
        try container.encode(.clock, clock)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        home = container.decode(.home, String.self, Self.baseName)
        away = container.decode(.away, String.self, Self.baseName)
        title = container.decode(.title, String.self, Self.baseTitle)
        period = container.decode(.period, String.self, "1")
        clock = container.decode(.clock, SettingsWidgetScoreboardClock.self, .init())
    }
}

class SettingsWidgetModularScoreboardTeam: Codable, ObservableObject {
    @Published var name: String = ""
    var textColor: RgbColor = .black
    @Published var textColorColor: Color = .clear
    var backgroundColor: RgbColor = .black
    @Published var backgroundColorColor: Color = .clear

    enum CodingKeys: CodingKey {
        case name
        case textColor
        case backgroundColor
    }

    init(name: String, textColor: RgbColor, backgroundColor: RgbColor) {
        self.name = name
        self.textColor = textColor
        self.backgroundColor = backgroundColor
        loadColors()
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.name, name)
        try container.encode(.textColor, textColor)
        try container.encode(.backgroundColor, backgroundColor)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        name = container.decode(.name, String.self, "")
        textColor = container.decode(.textColor, RgbColor.self, .black)
        backgroundColor = container.decode(.backgroundColor, RgbColor.self, .black)
        loadColors()
    }

    func setHexColors(_ textColor: String, _ backgroundColor: String) {
        if let color = RgbColor.fromHex(string: textColor) {
            self.textColor = color
        }
        if let color = RgbColor.fromHex(string: backgroundColor) {
            self.backgroundColor = color
        }
        loadColors()
    }

    func loadColors() {
        textColorColor = textColor.color()
        backgroundColorColor = backgroundColor.color()
    }
}

class SettingsWidgetScoreboardClock: Codable, ObservableObject {
    @Published var maximum: Int = 45
    @Published var direction: SettingsWidgetGenericScoreboardClockDirection = .up
    var minutes: Int = 0
    var seconds: Int = 0
    @Published var isStopped: Bool = true

    enum CodingKeys: CodingKey {
        case maximum
        case direction
    }

    init() {
        reset()
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.maximum, maximum)
        try container.encode(.direction, direction)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        maximum = container.decode(.maximum, Int.self, 45)
        direction = container.decode(.direction,
                                     SettingsWidgetGenericScoreboardClockDirection.self,
                                     .up)
        reset()
    }

    func format() -> String {
        if seconds < 10 {
            "\(minutes):0\(seconds)"
        } else {
            "\(minutes):\(seconds)"
        }
    }

    func tick() {
        switch direction {
        case .up:
            if minutes != maximum {
                if seconds == 59 {
                    seconds = 0
                    minutes += 1
                } else {
                    seconds += 1
                }
            }
        case .down:
            if minutes != 0 || seconds != 0 {
                if seconds == 0 {
                    seconds = 59
                    minutes -= 1
                } else {
                    seconds -= 1
                }
            }
        }
    }

    func reset() {
        switch direction {
        case .up:
            minutes = 0
            seconds = 0
        case .down:
            minutes = maximum
            seconds = 0
        }
    }
}

class SettingsWidgetModularScoreboard: Codable, ObservableObject {
    static let baseName = String(localized: "🇸🇪 Moblin")
    private static let baseTitle = "⚽️"
    private static let baseHomeTextColor: RgbColor = .white
    private static let baseHomeBackgroundColor: RgbColor = .init(red: 11, green: 16, blue: 172)
    private static let baseAwayTextColor: RgbColor = .white
    private static let baseAwayBackgroundColor: RgbColor = .init(red: 220, green: 38, blue: 38)
    @Published var home: SettingsWidgetModularScoreboardTeam = createHomeTeam()
    @Published var away: SettingsWidgetModularScoreboardTeam = createAwayTeam()
    @Published var title: String = baseTitle
    @Published var period: String = "1"
    @Published var infoBoxText: String = ""
    var score: SettingsWidgetScoreboardScore = .init()
    var clock: SettingsWidgetScoreboardClock = .init()
    @Published var layout: SettingsWidgetScoreboardLayout = .stacked
    @Published var config: RemoteControlScoreboardMatchConfig?
    @Published var width: Float = 350
    @Published var rowHeight: Float = 45
    @Published var isBold: Bool = true
    @Published var showTitle: Bool = false
    @Published var showMoreStats: Bool = false
    @Published var showGlobalStatsBlock: Bool = false
    @Published var showClock: Bool = true

    enum CodingKeys: CodingKey {
        case home
        case away
        case title
        case period
        case infoBoxText
        case clock
        case layout
        case width
        case rowHeight
        case isBold
        case showTitle
        case stacked
        case showMoreStats
        case showGlobalStatsBlock
        case showClock
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.home, home)
        try container.encode(.away, away)
        try container.encode(.title, title)
        try container.encode(.period, period)
        try container.encode(.infoBoxText, infoBoxText)
        try container.encode(.clock, clock)
        try container.encode(.layout, layout)
        try container.encode(.width, width)
        try container.encode(.rowHeight, rowHeight)
        try container.encode(.isBold, isBold)
        try container.encode(.showTitle, showTitle)
        try container.encode(.showMoreStats, showMoreStats)
        try container.encode(.showGlobalStatsBlock, showGlobalStatsBlock)
        try container.encode(.showClock, showClock)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        home = container.decode(.home, SettingsWidgetModularScoreboardTeam.self, Self.createHomeTeam())
        away = container.decode(.away, SettingsWidgetModularScoreboardTeam.self, Self.createAwayTeam())
        title = container.decode(.title, String.self, Self.baseTitle)
        period = container.decode(.period, String.self, "1")
        infoBoxText = container.decode(.infoBoxText, String.self, "")
        clock = container.decode(.clock, SettingsWidgetScoreboardClock.self, .init())
        layout = container.decode(.layout, SettingsWidgetScoreboardLayout.self, .stacked)
        width = container.decode(.width, Float.self, 350)
        rowHeight = container.decode(.rowHeight, Float.self, 45)
        isBold = container.decode(.isBold, Bool.self, true)
        showTitle = container.decode(.showTitle, Bool.self, false)
        showMoreStats = container.decode(.showMoreStats, Bool.self, false)
        showGlobalStatsBlock = container.decode(.showGlobalStatsBlock, Bool.self, false)
        showClock = container.decode(.showClock, Bool.self, true)
    }

    private static func createHomeTeam() -> SettingsWidgetModularScoreboardTeam {
        SettingsWidgetModularScoreboardTeam(name: baseName,
                                            textColor: baseHomeTextColor,
                                            backgroundColor: baseHomeBackgroundColor)
    }

    private static func createAwayTeam() -> SettingsWidgetModularScoreboardTeam {
        SettingsWidgetModularScoreboardTeam(name: baseName,
                                            textColor: baseAwayTextColor,
                                            backgroundColor: baseAwayBackgroundColor)
    }

    func fontSize() -> Double {
        Double(rowHeight * 0.8)
    }

    func setLayout(name: String) {
        switch name {
        case "sideBySide":
            layout = .sideBySide
        case "stackHistory":
            layout = .stackHistory
        case "stackedInline":
            layout = .stackedInline
        default:
            layout = .stacked
        }
    }
}

class SettingsWidgetScoreboard: Codable, ObservableObject, @unchecked Sendable {
    private static let baseTextColor = RgbColor.white
    private static let basePrimaryBackgroundColor = RgbColor(red: 0x0B, green: 0x10, blue: 0xAC)
    private static let baseSecondaryBackgroundColor = RgbColor(red: 0, green: 3, blue: 0x5B)
    @Published var sport: SettingsWidgetScoreboardSport = .generic
    var textColor = baseTextColor
    @Published var textColorColor: Color = .clear
    var primaryBackgroundColor = basePrimaryBackgroundColor
    @Published var primaryBackgroundColorColor: Color = .clear
    var secondaryBackgroundColor = baseSecondaryBackgroundColor
    @Published var secondaryBackgroundColorColor: Color = .clear
    var padel: SettingsWidgetPadelScoreboard = .init()
    var golf: SettingsWidgetGolfScoreboard = .init()
    var generic: SettingsWidgetGenericScoreboard = .init()
    var modular: SettingsWidgetModularScoreboard = .init()

    enum CodingKeys: CodingKey {
        case type
        case textColor
        case primaryBackgroundColor
        case secondaryBackgroundColor
        case padel
        case golf
        case generic
        case modular
    }

    init() {
        loadColors()
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.type, sport)
        try container.encode(.textColor, textColor)
        try container.encode(.primaryBackgroundColor, primaryBackgroundColor)
        try container.encode(.secondaryBackgroundColor, secondaryBackgroundColor)
        try container.encode(.padel, padel)
        try container.encode(.golf, golf)
        try container.encode(.generic, generic)
        try container.encode(.modular, modular)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        sport = container.decode(.type, SettingsWidgetScoreboardSport.self, .generic)
        textColor = container.decode(.textColor, RgbColor.self, Self.baseTextColor)
        primaryBackgroundColor = container.decode(.primaryBackgroundColor,
                                                  RgbColor.self,
                                                  Self.basePrimaryBackgroundColor)
        secondaryBackgroundColor = container.decode(.secondaryBackgroundColor,
                                                    RgbColor.self,
                                                    Self.baseSecondaryBackgroundColor)
        padel = container.decode(.padel, SettingsWidgetPadelScoreboard.self, .init())
        golf = container.decode(.golf, SettingsWidgetGolfScoreboard.self, .init())
        generic = container.decode(.generic, SettingsWidgetGenericScoreboard.self, .init())
        modular = container.decode(.modular, SettingsWidgetModularScoreboard.self, .init())
        loadColors()
    }

    func resetColors() {
        textColor = Self.baseTextColor
        primaryBackgroundColor = Self.basePrimaryBackgroundColor
        secondaryBackgroundColor = Self.baseSecondaryBackgroundColor
        loadColors()
    }

    func loadColors() {
        textColorColor = textColor.color()
        primaryBackgroundColorColor = primaryBackgroundColor.color()
        secondaryBackgroundColorColor = secondaryBackgroundColor.color()
    }

    func sportChanged() {
        modular.config = nil
    }

    func setModularSport(sportId: String) {
        guard isModularSport() else {
            return
        }
        switch sportId {
        case "basketball":
            sport = .basketball
        case "generic":
            sport = .generic2
        case "generic sets":
            sport = .genericSets
        case "hockey":
            sport = .hockey
        case "football":
            sport = .football
        case "tennis":
            sport = .tennis
        case "volleyball":
            sport = .volleyball
        default:
            break
        }
    }

    private func isModularSport() -> Bool {
        switch sport {
        case .basketball, .generic2, .genericSets, .hockey, .football, .tennis, .volleyball:
            true
        default:
            false
        }
    }
}

enum SettingsWidgetType: String, Codable, CaseIterable {
    case text = "Text"
    case browser = "Browser"
    case videoSource = "Video source"
    case image = "Image"
    case alerts = "Alerts"
    case map = "Map"
    case snapshot = "Snapshot"
    case chat = "Chat"
    case chatEmoteCombo = "Chat emote combo"
    case scene = "Scene"
    case slideshow = "Slideshow"
    case vTuber = "VTuber"
    case pngTuber = "PNGTuber"
    case qrCode = "QR code"
    case scoreboard = "Scoreboard"
    case wheelOfLuck = "Wheel of luck"
    case bingoCard = "Bingo card"
    case pomodoroTimer = "Pomodoro timer"

    func toString() -> String {
        switch self {
        case .text:
            String(localized: "Text")
        case .browser:
            String(localized: "Browser")
        case .videoSource:
            String(localized: "Video source")
        case .image:
            String(localized: "Image")
        case .alerts:
            String(localized: "Alerts")
        case .map:
            String(localized: "Map")
        case .snapshot:
            String(localized: "Snapshot")
        case .chat:
            String(localized: "Chat")
        case .chatEmoteCombo:
            String(localized: "Chat emote combo")
        case .scene:
            String(localized: "Scene")
        case .slideshow:
            String(localized: "Slideshow")
        case .vTuber:
            String(localized: "VTuber")
        case .pngTuber:
            String(localized: "PNGTuber")
        case .qrCode:
            String(localized: "QR code")
        case .scoreboard:
            String(localized: "Scoreboard")
        case .wheelOfLuck:
            String(localized: "Wheel of luck")
        case .bingoCard:
            String(localized: "Bingo card")
        case .pomodoroTimer:
            String(localized: "Pomodoro timer")
        }
    }

    func image() -> String {
        switch self {
        case .image:
            "photo"
        case .browser:
            "globe"
        case .text:
            "textformat"
        case .map:
            "map"
        case .snapshot:
            "camera.aperture"
        case .chat:
            "message"
        case .chatEmoteCombo:
            "hands.clap"
        case .scene:
            "photo.on.rectangle"
        case .slideshow:
            "play.rectangle"
        case .qrCode:
            "qrcode"
        case .alerts:
            "megaphone"
        case .videoSource:
            "video"
        case .scoreboard:
            "rectangle.split.2x1"
        case .vTuber:
            "person.crop.circle"
        case .pngTuber:
            "person.crop.circle.dashed"
        case .wheelOfLuck:
            "burn"
        case .bingoCard:
            "square.grid.3x3.square"
        case .pomodoroTimer:
            "timer"
        }
    }

    func description() -> String {
        switch self {
        case .text:
            String(localized: "A text widget shows text, weather, clock and much more.")
        case .browser:
            String(localized: "A browser widget shows a webpage.")
        case .videoSource:
            String(localized: "A video source widget shows another camera or screen capture.")
        case .image:
            String(localized: "An image widget shows an image.")
        case .alerts:
            String(localized: "An alerts widget shows various alerts (subscriptions, raids, ...).")
        case .map:
            String(localized: "A map widget shows a map with your location.")
        case .snapshot:
            String(localized: "A snapshot widget shows snapshots when taken.")
        case .chat:
            String(localized: "A chat widget shows your chat.")
        case .chatEmoteCombo:
            String(
                localized: "A chat emote combo widget shows an emote streak when chatters spam the same emote."
            )
        case .scene:
            String(localized: "A scene widget shows a scene's widgets.")
        case .slideshow:
            String(localized: "A slideshow widget shows a slideshow of widgets.")
        case .vTuber:
            String(
                localized: "A VTuber widget shows a VRM or Live2D model that imitates your facial movements."
            )
        case .pngTuber:
            String(
                localized: "A PNGTuber widget shows a PNGTuber model that imitates your facial movements."
            )
        case .qrCode:
            String(localized: "A QR code widget shows a QR code of any text.")
        case .scoreboard:
            String(
                localized: "A scoreboard widget shows a sports scoreboard, controlled with an Apple Watch."
            )
        case .wheelOfLuck:
            String(localized: "A wheel of luck widget shows a wheel of luck that you can spin.")
        case .bingoCard:
            String(localized: "A bingo card widget shows an interactive bingo card.")
        case .pomodoroTimer:
            String(localized: "A Pomodoro timer widget shows a focus and break timer.")
        }
    }
}

enum SettingsSceneMicMode: String, Codable, CaseIterable {
    case auto = "Auto"
    case on = "On"
    case off = "Off"

    func toString() -> String {
        switch self {
        case .auto:
            String(localized: "Auto")
        case .on:
            String(localized: "On")
        case .off:
            String(localized: "Off")
        }
    }
}

func isDefaultSceneMicMode(micId: String, mode: SettingsSceneMicMode) -> Bool {
    mode == .auto || (micId == builtInSceneMicId && mode == .on)
}

class SettingsScene: Codable, Identifiable, Equatable, ObservableObject, Named {
    static let baseName = String(localized: "My scene")
    @Published var name: String
    var id: UUID = .init()
    @Published var enabled: Bool = true
    @Published var videoSource: SettingsVideoSource = .init()
    @Published var widgets: [SettingsSceneWidget] = []
    @Published var videoSourceRotation: Double = 0.0
    @Published var videoStabilizationMode: SettingsVideoStabilizationMode = .off
    @Published var overrideVideoStabilizationMode: Bool = false
    @Published var fillFrame: Bool = false
    @Published var faceEffectsEnabled: Bool = true
    @Published var overrideMic: Bool = false
    @Published var micId: String = ""
    @Published var overrideBuiltInMic: Bool = false
    @Published var builtInMicId: String = ""
    @Published var micModes: [String: SettingsSceneMicMode] = [:]
    @Published var quickSwitchGroup: Int?
    @Published var mirror: Bool = false
    var backgroundColor: RgbColor = defaultSegmentedPickerSelectedColor
    @Published var backgroundColorColor: Color = defaultSegmentedPickerSelectedColor.color()

    init(name: String) {
        self.name = name
    }

    static func == (lhs: SettingsScene, rhs: SettingsScene) -> Bool {
        lhs.id == rhs.id
    }

    enum CodingKeys: SettingsVideoSourceCodingKeys {
        case name
        case id
        case enabled
        case cameraType
        case cameraPosition
        case backCameraId
        case frontCameraId
        case rtmpCameraId
        case srtlaCameraId
        case srtClientCameraId
        case ristCameraId
        case rtspCameraId
        case whipCameraId
        case whepCameraId
        case mobcamCameraId
        case mediaPlayerCameraId
        case screenCaptureCameraId
        case externalCameraId
        case externalCameraName
        case widgets
        case videoSourceRotation
        case videoStabilizationMode
        case overrideVideoStabilizationMode
        case fillFrame
        case faceEffectsEnabled
        case overrideMic
        case micId
        case overrideBuiltInMic
        case builtInMicId
        case micModes
        case quickSwitchGroup
        case mirror
        case backgroundColor
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.name, name)
        try container.encode(.id, id)
        try container.encode(.enabled, enabled)
        try videoSource.encode(to: &container)
        try container.encode(.widgets, widgets)
        try container.encode(.videoSourceRotation, videoSourceRotation)
        try container.encode(.videoStabilizationMode, videoStabilizationMode)
        try container.encode(.overrideVideoStabilizationMode, overrideVideoStabilizationMode)
        try container.encode(.fillFrame, fillFrame)
        try container.encode(.faceEffectsEnabled, faceEffectsEnabled)
        try container.encode(.overrideMic, overrideMic)
        try container.encode(.micId, micId)
        try container.encode(.overrideBuiltInMic, overrideBuiltInMic)
        try container.encode(.builtInMicId, builtInMicId)
        try container.encode(.micModes, micModes)
        try container.encode(.quickSwitchGroup, quickSwitchGroup)
        try container.encode(.mirror, mirror)
        try container.encode(.backgroundColor, backgroundColor)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        name = container.decode(.name, String.self, Self.baseName)
        id = container.decode(.id, UUID.self, .init())
        enabled = container.decode(.enabled, Bool.self, true)
        videoSource = SettingsVideoSource(from: container, defaultCameraPosition: defaultBackCameraPosition)
        widgets = container.decode(.widgets, [SettingsSceneWidget].self, [])
        videoSourceRotation = container.decode(.videoSourceRotation, Double.self, 0.0)
        videoStabilizationMode = container.decode(
            .videoStabilizationMode,
            SettingsVideoStabilizationMode.self,
            .off
        )
        overrideVideoStabilizationMode = container.decode(.overrideVideoStabilizationMode, Bool.self, false)
        fillFrame = container.decode(.fillFrame, Bool.self, false)
        faceEffectsEnabled = container.decode(.faceEffectsEnabled, Bool.self, true)
        overrideMic = container.decode(.overrideMic, Bool.self, false)
        micId = container.decode(.micId, String.self, "")
        overrideBuiltInMic = container.decode(.overrideBuiltInMic, Bool.self, false)
        builtInMicId = container.decode(.builtInMicId, String.self, "")
        micModes = container.decode(.micModes, [String: SettingsSceneMicMode].self, [:])
        quickSwitchGroup = container.decode(.quickSwitchGroup, Int?.self, nil)
        mirror = container.decode(.mirror, Bool.self, false)
        backgroundColor = container.decode(
            .backgroundColor,
            RgbColor.self,
            defaultSegmentedPickerSelectedColor
        )
        backgroundColorColor = backgroundColor.color()
    }

    func clone() -> SettingsScene {
        let new = SettingsScene(name: name)
        new.enabled = enabled
        new.videoSource = videoSource
        for widget in widgets {
            new.widgets.append(widget.clone())
        }
        new.videoSourceRotation = videoSourceRotation
        new.videoStabilizationMode = videoStabilizationMode
        new.overrideVideoStabilizationMode = overrideVideoStabilizationMode
        new.fillFrame = fillFrame
        new.faceEffectsEnabled = faceEffectsEnabled
        new.overrideMic = overrideMic
        new.micId = micId
        new.overrideBuiltInMic = overrideBuiltInMic
        new.builtInMicId = builtInMicId
        new.micModes = micModes
        new.quickSwitchGroup = quickSwitchGroup
        new.mirror = mirror
        new.backgroundColor = backgroundColor
        new.backgroundColorColor = backgroundColorColor
        return new
    }

    func toCameraId() -> SettingsCameraId {
        videoSource.toCameraId()
    }

    func updateCameraId(settingsCameraId: SettingsCameraId) {
        videoSource.updateCameraId(settingsCameraId: settingsCameraId)
    }

    func getMicMode(mic: SettingsMicsMic) -> SettingsSceneMicMode {
        micModes[mic.sceneMicId()] ?? .auto
    }

    func setMicMode(mic: SettingsMicsMic, mode: SettingsSceneMicMode) {
        let micId = mic.sceneMicId()
        micModes[micId] = isDefaultSceneMicMode(micId: micId, mode: mode) ? nil : mode
    }
}

class SettingsAutoSceneSwitcherScene: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    @Published var sceneId: UUID?
    @Published var time: Int = 15

    enum CodingKeys: CodingKey {
        case id
        case sceneId
        case time
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.sceneId, sceneId)
        try container.encode(.time, time)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        sceneId = container.decode(.sceneId, UUID?.self, nil)
        time = container.decode(.time, Int.self, 15)
    }
}

class SettingsAutoSceneSwitcher: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My switcher")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var shuffle: Bool = false
    @Published var scenes: [SettingsAutoSceneSwitcherScene] = []

    enum CodingKeys: CodingKey {
        case id
        case name
        case shuffle
        case scenes
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.shuffle, shuffle)
        try container.encode(.scenes, scenes)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        shuffle = container.decode(.shuffle, Bool.self, false)
        scenes = container.decode(.scenes, [SettingsAutoSceneSwitcherScene].self, [])
    }
}

class SettingsAutoSceneSwitchers: Codable, Identifiable, ObservableObject {
    @Published var switcherId: UUID?
    @Published var switchers: [SettingsAutoSceneSwitcher] = []

    enum CodingKeys: CodingKey {
        case switcherId
        case switchers
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.switcherId, switcherId)
        try container.encode(.switchers, switchers)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        switcherId = try? container.decode(UUID?.self, forKey: .switcherId)
        switchers = container.decode(.switchers, [SettingsAutoSceneSwitcher].self, [])
    }
}

enum SettingsGraphicsImplementation: String, Codable, CaseIterable {
    case coreImage
    case metalPetal

    func toString() -> String {
        switch self {
        case .coreImage:
            "Core Image"
        case .metalPetal:
            "MetalPetal"
        }
    }
}
