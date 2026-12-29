import Foundation

func isValidRemoteControlPrivacyRegions(_ regions: [SettingsPrivacyRegion]) -> Bool {
    regions.count <= 50
        && Set(regions.map(\.id)).count == regions.count
        && regions.allSatisfy {
            (-90 ... 90).contains($0.latitude)
                && (-180 ... 180).contains($0.longitude)
                && $0.latitudeDelta > 0 && $0.latitudeDelta <= 180
                && $0.longitudeDelta > 0 && $0.longitudeDelta <= 360
        }
}

private func isSame(_ regions: [SettingsPrivacyRegion], _ new: [SettingsPrivacyRegion]) -> Bool {
    regions.count == new.count && zip(regions, new).allSatisfy {
        $0.id == $1.id
            && $0.latitude == $1.latitude
            && $0.longitude == $1.longitude
            && $0.latitudeDelta == $1.latitudeDelta
            && $0.longitudeDelta == $1.longitudeDelta
    }
}

extension Model {
    func remoteControlGetLocation(secrets: Bool) -> SettingsLocation? {
        database.location.copy(privacyRegions: secrets)
    }

    func remoteControlPatchLocation(patch: RemoteControlJsonValue, secrets: Bool) -> Bool {
        guard let location = database.location.copy(privacyRegions: secrets),
              let patched = remoteControlPatched(location, patch)
        else {
            return false
        }
        return remoteControlUpdateLocation(location: patched, secrets: secrets)
    }

    func remoteControlUpdateLocation(location new: SettingsLocation, secrets: Bool) -> Bool {
        let location = database.location
        guard !secrets || isValidRemoteControlPrivacyRegions(new.privacyRegions) else {
            return false
        }
        var changes = ChangeTracker()
        changes.apply(&location.enabled, new.enabled)
        changes.apply(&location.desiredAccuracy, new.desiredAccuracy)
        changes.apply(&location.distanceFilter, new.distanceFilter)
        if secrets, !isSame(location.privacyRegions, new.privacyRegions) {
            location.privacyRegions = new.privacyRegions
            reloadLocation()
        } else if changes.changed {
            reloadLocation()
        }
        location.resetWhenGoingLive = new.resetWhenGoingLive
        return true
    }

    func remoteControlResetLocationData(split: Bool) {
        if split {
            resetSplitLocationData()
        } else {
            resetLocationData()
        }
    }
}
