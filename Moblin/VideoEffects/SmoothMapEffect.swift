import Collections
import CoreImage
import MapKit
import MetalPetal

private struct SmoothMapState {
    var latitude: Double
    var longitude: Double
    var course: Double
    var speed: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

private struct SmoothMapSnapshot: @unchecked Sendable {
    let snapshot: MKMapSnapshotter.Snapshot
    let image: CIImage
    let pixelsPerPoint: Double
    let pixelsPerMeter: Double
    let center: CLLocationCoordinate2D
    let sideInMeters: Double
    let heading: Double
}

final class SmoothMapEffect: MapEffect, @unchecked Sendable {
    private let smoothWidget: SettingsWidgetMap
    private var smoothSceneWidget: SettingsSceneWidget?
    private var smoothNewLocations: Deque<CLLocation> = []
    private let smoothDot: EffectImageCgImage?
    private var target: CLLocation?
    private var fromState: SmoothMapState?
    private var toState: SmoothMapState?
    private var segmentStart = Date.distantPast
    private var segmentDuration = 0.0
    private var zoomOutStart: Date?
    private var currentSnapshot: SmoothMapSnapshot?
    private var smoothSnapshotter: MKMapSnapshotter?
    private var isSmoothSnapshotInProgress = false
    private var latestSnapshotRequest = Date.distantPast

    override init(widget: SettingsWidgetMap) {
        smoothWidget = widget.clone()
        if let image = UIImage(named: "MapDot"), let image = image.cgImage {
            smoothDot = image.toEffectImage()
        } else {
            smoothDot = nil
        }
        super.init(widget: widget)
    }

    override func zoomOutTemporarily() {
        processorPipelineQueue.async {
            if self.zoomOutStart == nil {
                self.zoomOutStart = Date()
            }
        }
    }

    override func setSceneWidget(sceneWidget: SettingsSceneWidget?) {
        processorPipelineQueue.async {
            self.smoothSceneWidget = sceneWidget
        }
    }

    override func updateLocation(location: CLLocation) {
        processorPipelineQueue.async {
            self.smoothNewLocations.append(location)
            if self.smoothNewLocations.count > 10 {
                self.smoothNewLocations.removeFirst()
            }
        }
    }

    override func execute(_ image: CIImage, _ info: VideoEffectInfo) -> CIImage {
        guard let sceneWidget = smoothSceneWidget,
              let mapWithDotImage = makeMapWithDot(sceneWidget: sceneWidget, size: image.extent.size)
        else {
            return image
        }
        return applyEffectsResizeMirrorMove(mapWithDotImage, sceneWidget, false, image.extent, info)
            .composited(over: image)
    }

    override func executeMetalPetal(_ image: MTIImage, _ info: VideoEffectInfo) -> MTIImage {
        guard let sceneWidget = smoothSceneWidget,
              let mapWithDotImage = makeMapWithDot(sceneWidget: sceneWidget, size: image.extent.size)
        else {
            return image
        }
        return applyEffectsResizeMirrorMoveMetalPetal(MTIImage(ciImage: mapWithDotImage, isOpaque: true),
                                                      sceneWidget,
                                                      false,
                                                      image,
                                                      info)
    }

    private func makeMapWithDot(sceneWidget: SettingsSceneWidget, size: CGSize) -> CIImage? {
        let now = Date()
        updateTarget(now: now)
        guard let state = interpolatedState(now: now), let dot = smoothDot else {
            return nil
        }
        let zoomOutFactor = currentZoomOutFactor(now: now)
        var distance = smoothWidget.size
        var dotOffsetInMeters = 0.0
        if state.speed > 4, zoomOutFactor == nil {
            distance += 150 * (state.speed - 4)
            if !smoothWidget.northUp {
                let halfMapSideLength = tan(.pi / 12) * distance
                let maxDotOffsetFromCenter = halfMapSideLength / 2
                let k = maxDotOffsetFromCenter / (20 - 4)
                dotOffsetInMeters = min(k * (state.speed - 4), maxDotOffsetFromCenter)
            }
        }
        if let zoomOutFactor {
            distance *= pow(5, Double(zoomOutFactor))
        }
        let sideInMeters = 2 * tan(.pi / 12) * distance
        let course = state.course.toRadians()
        let visibleCenter = state.coordinate.translateMeters(x: sin(course) * dotOffsetInMeters,
                                                             y: cos(course) * dotOffsetInMeters)
        requestSnapshotIfNeeded(now: now,
                                center: visibleCenter,
                                sideInMeters: sideInMeters,
                                heading: smoothWidget.northUp ? 0 : state.course)
        guard let snapshot = currentSnapshot else {
            return nil
        }
        let imageHeight = snapshot.image.extent.height
        let imageWidth = snapshot.image.extent.width
        let centerPoint = snapshot.snapshot.point(for: visibleCenter)
        let centerX = centerPoint.x * snapshot.pixelsPerPoint
        let centerY = imageHeight - centerPoint.y * snapshot.pixelsPerPoint
        let dotPoint = snapshot.snapshot.point(for: state.coordinate)
        let dotX = dotPoint.x * snapshot.pixelsPerPoint
        let dotY = imageHeight - dotPoint.y * snapshot.pixelsPerPoint
        let rotation = smoothWidget.northUp ? 0 : headingDifference(state.course, snapshot.heading)
            .toRadians()
        let available = min(centerX, imageWidth - centerX, centerY, imageHeight - centerY)
        let maximumSide = 2 * available / (abs(cos(rotation)) + abs(sin(rotation)))
        let sideInPixels = min(sideInMeters * snapshot.pixelsPerMeter, maximumSide)
        guard sideInPixels > 1 else {
            return nil
        }
        let height = toPixels(sceneWidget.layout.size, size.height)
        let width = toPixels(sceneWidget.layout.size, size.width)
        let side = CGFloat(max(40, min(height, width)))
        let scale = side / sideInPixels
        let transform = CGAffineTransform(translationX: -centerX, y: -centerY)
            .concatenating(CGAffineTransform(rotationAngle: rotation))
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: side / 2, y: side / 2))
        let mapImage = snapshot.image
            .transformed(by: transform)
            .cropped(to: CGRect(x: 0, y: 0, width: side, height: side))
        let dotCenter = CGPoint(x: dotX, y: dotY).applying(transform)
        let dotImage = dot.getCiImage()
        return dotImage
            .translated(x: dotCenter.x - dotImage.extent.width / 2,
                        y: dotCenter.y - dotImage.extent.height / 2)
            .composited(over: mapImage)
    }

    private func nextNewLocation(now: Date) -> CLLocation? {
        let delay = smoothWidget.delay
        return smoothNewLocations.last(where: { $0.timestamp.advanced(by: delay) <= now })
            ?? smoothNewLocations.first
    }

    private func updateTarget(now: Date) {
        guard let location = nextNewLocation(now: now) else {
            return
        }
        if let target,
           target.coordinate.latitude == location.coordinate.latitude,
           target.coordinate.longitude == location.coordinate.longitude,
           target.speed == location.speed,
           target.course == location.course
        {
            return
        }
        let current = interpolatedState(now: now)
        let next = SmoothMapState(latitude: location.coordinate.latitude,
                                  longitude: location.coordinate.longitude,
                                  course: location.course >= 0 ? location.course : current?.course ?? 0,
                                  speed: max(location.speed, 0))
        if let current, target != nil,
           CLLocation(latitude: current.latitude, longitude: current.longitude)
               .distance(from: location) < 1000
        {
            fromState = current
            segmentDuration = min(max(now.timeIntervalSince(segmentStart), 0.5), 2)
        } else {
            fromState = next
            segmentDuration = 0
        }
        toState = next
        segmentStart = now
        target = location
    }

    private func interpolatedState(now: Date) -> SmoothMapState? {
        guard let fromState, let toState else {
            return nil
        }
        guard segmentDuration > 0 else {
            return toState
        }
        let t = min(max(now.timeIntervalSince(segmentStart) / segmentDuration, 0), 1)
        let courseDelta = (toState.course - fromState.course + 540).truncatingRemainder(dividingBy: 360) - 180
        var course = fromState.course + courseDelta * t
        if course < 0 {
            course += 360
        } else if course >= 360 {
            course -= 360
        }
        return SmoothMapState(latitude: fromState.latitude + (toState.latitude - fromState.latitude) * t,
                              longitude: fromState.longitude + (toState.longitude - fromState.longitude) * t,
                              course: course,
                              speed: fromState.speed + (toState.speed - fromState.speed) * t)
    }

    private func currentZoomOutFactor(now: Date) -> Int? {
        guard let zoomOutStart else {
            return nil
        }
        let factor = 2 + Int(now.timeIntervalSince(zoomOutStart))
        if factor >= 10 {
            self.zoomOutStart = nil
            return nil
        }
        return factor
    }

    private func headingDifference(_ heading: Double, _ otherHeading: Double) -> Double {
        (heading - otherHeading + 540).truncatingRemainder(dividingBy: 360) - 180
    }

    private func requestSnapshotIfNeeded(now: Date,
                                         center: CLLocationCoordinate2D,
                                         sideInMeters: Double,
                                         heading: Double)
    {
        guard !isSmoothSnapshotInProgress, now.timeIntervalSince(latestSnapshotRequest) > 0.25 else {
            return
        }
        if let currentSnapshot {
            let ratio = sideInMeters / currentSnapshot.sideInMeters
            let offset = CLLocation(latitude: center.latitude, longitude: center.longitude)
                .distance(from: CLLocation(latitude: currentSnapshot.center.latitude,
                                           longitude: currentSnapshot.center.longitude))
            let headingDrift = abs(headingDifference(heading, currentSnapshot.heading))
            guard ratio < 0.8 || ratio > 1.25 || offset > 0.4 * sideInMeters || headingDrift > 15 else {
                return
            }
        }
        let camera = MKMapCamera()
        camera.centerCoordinate = center
        camera.centerCoordinateDistance = 3 * sideInMeters / (2 * tan(.pi / 12))
        camera.heading = heading
        camera.pitch = 0
        let options = MKMapSnapshotter.Options()
        options.camera = camera
        let size = CGSize(width: 768, height: 768)
        options.size = size
        let mapSnapshotter = MKMapSnapshotter(options: options)
        smoothSnapshotter = mapSnapshotter
        isSmoothSnapshotInProgress = true
        latestSnapshotRequest = now
        mapSnapshotter.start(with: DispatchQueue.global(), completionHandler: { snapshot, error in
            guard let snapshot, error == nil, let image = snapshot.image.cgImage else {
                processorPipelineQueue.async {
                    self.isSmoothSnapshotInProgress = false
                }
                return
            }
            let pixelsPerPoint = Double(image.width) / size.width
            let centerPoint = snapshot.point(for: center)
            let northPoint = snapshot.point(for: center.translateMeters(x: 0, y: 100))
            let pixelsPerMeter = hypot(centerPoint.x - northPoint.x, centerPoint.y - northPoint.y) / 100
                * pixelsPerPoint
            let mapSnapshot = SmoothMapSnapshot(snapshot: snapshot,
                                                image: CIImage(cgImage: image),
                                                pixelsPerPoint: pixelsPerPoint,
                                                pixelsPerMeter: pixelsPerMeter,
                                                center: center,
                                                sideInMeters: sideInMeters,
                                                heading: heading)
            processorPipelineQueue.async {
                self.isSmoothSnapshotInProgress = false
                self.currentSnapshot = mapSnapshot
            }
        })
    }
}
