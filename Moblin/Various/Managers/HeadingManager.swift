import CoreMotion

/// Device-motion-derived heading (true-north-relative degrees), used as a fallback
/// for the server-side map overlay when GPS course isn't meaningful (stationary, or
/// too slow for CLLocation's course to mean anything).
///
/// Deliberately owns a DEDICATED CMMotionManager instance, not the one shared with
/// GForceManager/Model's own motion-based features (startMotionDetection()'s manual-
/// focus-shake detection in particular) — CMMotionManager only supports one active
/// startDeviceMotionUpdates registration at a time, and startMotionDetection() calls
/// stopDeviceMotionUpdates() + registers its own handler (no explicit reference
/// frame) whenever manual focus engages, which silently evicted this manager's
/// handler forever with no way for it to notice (confirmed live, 2026-11-29: the
/// server-side map overlay's heading froze at one exact value until the phone's
/// camera was no longer in manual focus). Multiple independent CMMotionManager
/// instances can each run their own device-motion stream concurrently with no
/// conflict — this is the correct fix, not a workaround.
class HeadingManager {
    private let motionManager = CMMotionManager()
    private var latest: Double?
    private var started = false

    func start() {
        guard !started, motionManager.isDeviceMotionAvailable else {
            return
        }
        started = true
        motionManager.deviceMotionUpdateInterval = 0.1
        motionManager.startDeviceMotionUpdates(using: .xMagneticNorthZVertical, to: .main) { data, error in
            guard let data, error == nil else {
                return
            }
            self.handleDeviceMotionUpdate(data: data)
        }
    }

    func stop() {
        guard started else {
            return
        }
        started = false
        motionManager.stopDeviceMotionUpdates()
    }

    func getLatest() -> Double? {
        latest
    }

    private func handleDeviceMotionUpdate(data: CMDeviceMotion) {
        guard data.heading >= 0 else {
            // Negative means invalid/unavailable per CMDeviceMotion's documented contract.
            return
        }
        latest = data.heading
    }
}
