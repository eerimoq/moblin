@testable import Moblin
import Testing

struct RecorderRestartBackoffSuite {
    struct ImmediateFailuresCase: CustomTestStringConvertible {
        let testDescription: String
        let failures: Int
        let delay: Double

        init(_ failures: Int, _ delay: Double) {
            testDescription = "\(failures) immediate failures then \(delay) seconds"
            self.failures = failures
            self.delay = delay
        }
    }

    struct RunningTimeCase: CustomTestStringConvertible {
        let testDescription: String
        let runningTime: Int
        let delay: Double

        init(_ runningTime: Int, _ delay: Double) {
            testDescription = "ran \(runningTime) seconds then \(delay) seconds"
            self.runningTime = runningTime
            self.delay = delay
        }
    }

    private static func makeBackoff(failures: Int) -> (RecorderRestartBackoff, ContinuousClock.Instant) {
        var backoff = RecorderRestartBackoff()
        var now = ContinuousClock.now
        for _ in 0 ..< failures {
            now += .seconds(backoff.nextDelay(now: now))
        }
        return (backoff, now)
    }

    @Test(arguments: [
        ImmediateFailuresCase(0, 1),
        ImmediateFailuresCase(1, 2),
        ImmediateFailuresCase(2, 4),
        ImmediateFailuresCase(5, 32),
        ImmediateFailuresCase(6, 60),
        ImmediateFailuresCase(20, 60),
    ])
    func delayAfterImmediateFailures(testCase: ImmediateFailuresCase) {
        var (backoff, restartTime) = Self.makeBackoff(failures: testCase.failures)
        #expect(backoff.nextDelay(now: restartTime) == testCase.delay)
    }

    @Test(arguments: [
        RunningTimeCase(0, 8),
        RunningTimeCase(59, 8),
        RunningTimeCase(60, 1),
        RunningTimeCase(3600, 1),
    ])
    func delayAfterRunningTime(testCase: RunningTimeCase) {
        var (backoff, restartTime) = Self.makeBackoff(failures: 3)
        #expect(backoff.nextDelay(now: restartTime + .seconds(testCase.runningTime)) == testCase.delay)
    }
}
