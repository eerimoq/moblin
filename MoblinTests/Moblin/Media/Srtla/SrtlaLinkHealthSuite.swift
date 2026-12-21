import Foundation
@testable import Moblin
import Testing

private struct HealthCase: CustomTestStringConvertible {
    let testDescription: String
    let losses: Int
    let silenceMs: Int
    let rttMs: Int
    let stalled: Bool
}

private enum GrantStep: Sendable {
    case arm
    case consume
    case revoke
}

private struct GrantCase: CustomTestStringConvertible, Sendable {
    let testDescription: String
    let steps: [GrantStep]
    let granted: Bool
}

private func makeGrant(steps: [GrantStep]) -> SrtlaRegistrationGrant {
    var grant = SrtlaRegistrationGrant()
    for step in steps {
        switch step {
        case .arm:
            grant.arm()
        case .consume:
            _ = grant.consume()
        case .revoke:
            grant.revoke()
        }
    }
    return grant
}

private func makeHealth(now: ContinuousClock.Instant, losses: Int) -> SrtlaLinkHealth {
    var health = SrtlaLinkHealth(now: now)
    for _ in 0 ..< losses {
        health.recordLoss()
    }
    return health
}

struct SrtlaLinkHealthSuite {
    @Test(arguments: [
        HealthCase(testDescription: "idle", losses: 0, silenceMs: 2000, rttMs: 30, stalled: false),
        HealthCase(testDescription: "scattered losses", losses: 9, silenceMs: 500, rttMs: 40, stalled: false),
        HealthCase(testDescription: "short burst", losses: 15, silenceMs: 99, rttMs: 20, stalled: false),
        HealthCase(testDescription: "no uplink", losses: 10, silenceMs: 100, rttMs: 20, stalled: true),
        HealthCase(testDescription: "slow ACK", losses: 20, silenceMs: 240, rttMs: 150, stalled: false),
        HealthCase(testDescription: "two RTTs", losses: 20, silenceMs: 300, rttMs: 150, stalled: true),
    ])
    private func detectsStall(test: HealthCase) {
        let start = ContinuousClock.now
        let health = makeHealth(now: start, losses: test.losses)
        #expect(health.isStalled(now: start + .milliseconds(test.silenceMs), rtt: test.rttMs) == test.stalled)
    }

    @Test
    func firstProbeIsImmediate() {
        let start = ContinuousClock.now
        var health = SrtlaLinkHealth(now: start)
        let probe = health.shouldProbe(now: start)
        #expect(probe)
    }

    @Test
    func probesAreRateLimited() {
        let start = ContinuousClock.now
        var health = SrtlaLinkHealth(now: start)
        _ = health.shouldProbe(now: start)
        let probe = health.shouldProbe(now: start + .milliseconds(99))
        #expect(!probe)
    }

    @Test
    func probesResumeAtDeadline() {
        let start = ContinuousClock.now
        var health = SrtlaLinkHealth(now: start)
        _ = health.shouldProbe(now: start)
        let probe = health.shouldProbe(now: start + .milliseconds(100))
        #expect(probe)
    }

    @Test
    func confirmationClearsLosses() {
        let start = ContinuousClock.now
        var health = makeHealth(now: start, losses: 12)
        health.confirm(now: start + .seconds(1))
        #expect(!health.isStalled(now: start + .seconds(2), rtt: 20))
    }

    @Test
    func refreshWaitsForTwoRoundTripsAndBacksOff() {
        let start = ContinuousClock.now
        var health = SrtlaLinkHealth(now: start)
        let early = health.shouldRefresh(
            now: start + .milliseconds(649),
            received: start,
            rtt: 300,
            pending: true
        )
        #expect(!early)
        let first = health.shouldRefresh(
            now: start + .milliseconds(650),
            received: start,
            rtt: 300,
            pending: true
        )
        #expect(first)
        let second = health.shouldRefresh(
            now: start + .milliseconds(1250),
            received: start,
            rtt: 300,
            pending: true
        )
        #expect(second)
        let limited = health.shouldRefresh(now: start + .seconds(2), received: start, rtt: 300, pending: true)
        #expect(!limited)
    }

    @Test
    func idleLinkWaitsForKeepalive() {
        let start = ContinuousClock.now
        var health = SrtlaLinkHealth(now: start)
        let early = health.shouldRefresh(now: start + .seconds(1), received: start, rtt: 50, pending: false)
        #expect(!early)
        let stale = health.shouldRefresh(
            now: start + .milliseconds(1500),
            received: start,
            rtt: 50,
            pending: false
        )
        #expect(stale)
    }

    @Test
    func rejectedRefreshNeedsRegistrationOrDataAcknowledgement() {
        let start = ContinuousClock.now
        var health = SrtlaLinkHealth(now: start)
        health.rejectRegistration()
        #expect(!health.rejected)
        _ = health.shouldRefresh(now: start + .seconds(1), received: start, rtt: 20, pending: true)
        health.rejectRegistration()
        health.confirm(now: start + .seconds(2))
        #expect(health.rejected)
        let retry = health.shouldRefresh(now: start + .seconds(2), received: start + .seconds(2),
                                         rtt: 20, pending: false)
        #expect(retry)
        health.confirmRegistration(now: start + .seconds(3))
        health.rejectRegistration()
        #expect(!health.rejected)
    }

    @Test
    func existingStreamsKeepClassicRouting() throws {
        let settings = try JSONDecoder().decode(SettingsStreamSrt.self, from: Data("{}".utf8))
        #expect(settings.srtlaImplementation == .classic)
    }

    @Test
    func failoverIsSavedPerStream() throws {
        let settings = SettingsStreamSrt()
        #expect(settings.srtlaImplementation == .classic)
        settings.srtlaImplementation = .failover
        let data = try JSONEncoder().encode(settings)
        let saved = try JSONDecoder().decode(SettingsStreamSrt.self, from: data)
        #expect(saved.srtlaImplementation == .failover)
        #expect(saved.clone().srtlaImplementation == .failover)
    }

    @Test(arguments: [
        GrantCase(testDescription: "REG3 without REG2", steps: [], granted: false),
        GrantCase(testDescription: "REG3 answering REG2", steps: [.arm], granted: true),
        GrantCase(testDescription: "duplicate REG3", steps: [.arm, .consume], granted: false),
        GrantCase(testDescription: "several REG2 one grant", steps: [.arm, .arm, .consume], granted: false),
        GrantCase(testDescription: "REG3 after rejection", steps: [.arm, .revoke], granted: false),
        GrantCase(testDescription: "refresh REG2 re-arms", steps: [.arm, .consume, .arm], granted: true),
    ])
    private func reg3IsHonoredOncePerRegistrationRequest(grantCase: GrantCase) {
        var grant = makeGrant(steps: grantCase.steps)
        let granted = grant.consume()
        #expect(granted == grantCase.granted)
    }
}
