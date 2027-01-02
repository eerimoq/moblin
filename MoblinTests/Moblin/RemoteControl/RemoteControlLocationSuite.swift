import Foundation
@testable import Moblin
import Testing

private func json(_ text: String) -> RemoteControlJsonValue {
    try! JSONDecoder().decode(RemoteControlJsonValue.self, from: Data(text.utf8))
}

private func encoded(_ value: some Encodable) -> RemoteControlJsonValue {
    try! JSONDecoder().decode(RemoteControlJsonValue.self, from: JSONEncoder().encode(value))
}

private func makeLocation() -> SettingsLocation {
    let location = SettingsLocation()
    location.enabled = true
    location.distanceFilter = .tenMeters
    location.distance = 1200
    let region = SettingsPrivacyRegion()
    region.latitude = 57.7
    region.longitude = 11.9
    location.privacyRegions = [region]
    return location
}

struct RemoteControlLocationSuite {
    @Test
    func privacyRegionsAreNotSentWithoutSecrets() throws {
        let location = makeLocation()
        let sent = try #require(location.copy(privacyRegions: false))
        #expect(sent.privacyRegions.isEmpty)
        #expect(sent.enabled)
        #expect(sent.distanceFilter == .tenMeters)
        #expect(sent.distance == 1200)
        #expect(location.privacyRegions.count == 1)
        guard case let .object(members) = encoded(RemoteControlResponse.getLocation(location: sent)),
              case let .object(response) = members["getLocation"],
              case let .object(sentLocation) = response["location"]
        else {
            Issue.record("Not getLocation")
            return
        }
        #expect(sentLocation["privacyRegions"] == .array([]))
        #expect(sentLocation["desiredAccuracy"] == json(#"{"best":{}}"#))
        #expect(sentLocation["distanceFilter"] == json(#"{"tenMeters":{}}"#))
    }

    @Test
    func privacyRegionsAreSentWithSecrets() throws {
        let location = makeLocation()
        let sent = try #require(location.copy(privacyRegions: true))
        #expect(sent.privacyRegions.map(\.id) == location.privacyRegions.map(\.id))
        #expect(sent.privacyRegions.first?.latitude == 57.7)
    }

    @Test
    func patchChangesAPrivacyRegionById() throws {
        let location = try #require(makeLocation().copy(privacyRegions: true))
        let id = location.privacyRegions[0].id
        let patch = json(#"{"privacyRegions":[{"id":"\#(id.uuidString)","latitude":59.3}]}"#)
        let patched = try #require(try remoteControlPatched(location, patch))
        #expect(patched.privacyRegions.count == 1)
        #expect(patched.privacyRegions[0].latitude == 59.3)
        #expect(patched.privacyRegions[0].longitude == 11.9)
    }

    @Test
    func privacyRegionsAreValidated() {
        func region(_ change: (SettingsPrivacyRegion) -> Void) -> SettingsPrivacyRegion {
            let region = SettingsPrivacyRegion()
            change(region)
            return region
        }
        let valid = region { _ in }
        #expect(isValidRemoteControlPrivacyRegions([]))
        #expect(isValidRemoteControlPrivacyRegions([valid, region { $0.latitude = -90 }]))
        #expect(!isValidRemoteControlPrivacyRegions([valid, valid]))
        #expect(!isValidRemoteControlPrivacyRegions([region { $0.latitude = 91 }]))
        #expect(!isValidRemoteControlPrivacyRegions([region { $0.longitude = -181 }]))
        #expect(!isValidRemoteControlPrivacyRegions([region { $0.latitudeDelta = 0 }]))
        #expect(!isValidRemoteControlPrivacyRegions([region { $0.longitudeDelta = 361 }]))
        #expect(!isValidRemoteControlPrivacyRegions([region { $0.latitude = .nan }]))
        #expect(!isValidRemoteControlPrivacyRegions((0 ..< 51).map { _ in region { _ in } }))
    }

    @Test
    func patchKeepsWhatItDoesNotName() throws {
        let location = try #require(makeLocation().copy(privacyRegions: false))
        let patch = json(#"{"desiredAccuracy":{"hundredMeters":{}},"resetWhenGoingLive":true}"#)
        let patched = try #require(try remoteControlPatched(location, patch))
        #expect(patched.desiredAccuracy == .hundredMeters)
        #expect(patched.resetWhenGoingLive)
        #expect(patched.enabled)
        #expect(patched.distanceFilter == .tenMeters)
    }

    @Test
    func patchWithAnInvalidValueIsRefused() throws {
        let location = try #require(makeLocation().copy(privacyRegions: false))
        #expect((try? remoteControlPatched(location, json(#"{"distanceFilter":{"oneMile":{}}}"#))) == nil)
        #expect((try? remoteControlPatched(location, json(#"{"enabled":"yes"}"#))) == nil)
    }

    @Test
    func requestsDecode() throws {
        func decoded(_ text: String) throws -> RemoteControlRequest {
            try JSONDecoder().decode(RemoteControlRequest.self, from: Data(text.utf8))
        }
        guard case let .getLocation(secrets: secrets) = try decoded(#"{"getLocation":{"secrets":true}}"#)
        else {
            Issue.record("Not getLocation")
            return
        }
        #expect(secrets)
        #expect(throws: (any Error).self) { try decoded(#"{"getLocation":{}}"#) }
        guard case let .updateLocation(location: value, secrets: false) =
            try decoded(#"{"updateLocation":{"location":{"enabled":true},"secrets":false}}"#)
        else {
            Issue.record("Not updateLocation")
            return
        }
        let location = try #require(try remoteControlDecoded(SettingsLocation.self, value))
        #expect(location.enabled)
        #expect(location.desiredAccuracy == .best)
        guard case let .patchLocation(patch: patch, secrets: true) =
            try decoded(#"{"patchLocation":{"patch":{"enabled":true},"secrets":true}}"#)
        else {
            Issue.record("Not patchLocation")
            return
        }
        #expect(patch == json(#"{"enabled":true}"#))
        guard case let .resetLocationData(split: split) =
            try decoded(#"{"resetLocationData":{"split":true}}"#)
        else {
            Issue.record("Not resetLocationData")
            return
        }
        #expect(split)
    }
}
