import CoreLocation
import MapKit
import SwiftUI

private func parseDay(day: String) -> Date? {
    try? Date.ISO8601FormatStyle(timeZone: .current).year().month().day().parse(day)
}

private func formatDays(place: RemoteControlPlace) -> String? {
    guard let day = place.date else {
        return nil
    }
    guard let date = parseDay(day: day) else {
        return day
    }
    if let endDay = place.endDate, endDay > day, let endDate = parseDay(day: endDay) {
        return (date ..< endDate).formatted(Date.IntervalFormatStyle().month(.abbreviated).day().year())
    } else {
        return date.formatted(Date.FormatStyle().month(.abbreviated).day().year())
    }
}

private struct PlaceMapView: View {
    @Binding var region: MKCoordinateRegion

    var body: some View {
        Map(coordinateRegion: $region)
            .overlay {
                Image("MapDot")
                    .resizable()
                    .frame(width: 24, height: 24)
                    .shadow(radius: 2)
                    .allowsHitTesting(false)
            }
    }
}

private let unknownPlaceRegion = MKCoordinateRegion(
    center: CLLocationCoordinate2D(latitude: 20, longitude: 0),
    span: MKCoordinateSpan(latitudeDelta: 120, longitudeDelta: 180)
)

private let placeSpan = MKCoordinateSpan(latitudeDelta: 0.25, longitudeDelta: 0.25)

private struct PlaceFormView: View {
    let model: Model
    @ObservedObject var orientation: Orientation
    let place: RemoteControlPlace?
    @State var name: String
    @State var region: MKCoordinateRegion
    @State var hasDate: Bool
    @State var date: Date
    @State var endDate: Date
    @State var published: Bool
    let onDone: () -> Void
    @State private var suggestedName = ""
    @State private var countryCode: String?

    private func isMoved() -> Bool {
        guard let place else {
            return true
        }
        return CLLocation(latitude: place.latitude, longitude: place.longitude)
            .distance(from: location()) > 10
    }

    private func location() -> CLLocation {
        CLLocation(latitude: region.center.latitude, longitude: region.center.longitude)
    }

    private func isPicked() -> Bool {
        place != nil
            || abs(region.center.latitude - unknownPlaceRegion.center.latitude) > 0.5
            || abs(region.center.longitude - unknownPlaceRegion.center.longitude) > 0.5
    }

    private func isInPrivacyRegion() -> Bool {
        isMoved() && model.isLocationInPrivacyRegion(location: location())
    }

    private func mapHelp() -> LocalizedStringKey {
        if !isPicked() {
            "Move the map to where the place is."
        } else if isInPrivacyRegion() {
            "The place is in a privacy region, so it can't be put there."
        } else {
            "Move the map to put the place somewhere else."
        }
    }

    private func isAvailable() -> Bool {
        isPicked() && !isInPrivacyRegion() && !name.trim().isEmpty && (hasDate || !published)
    }

    private func locate() -> Bool {
        guard !isPicked() else {
            return true
        }
        guard let location = model.moblinCloudNewPlaceLocation() else {
            return false
        }
        region = MKCoordinateRegion(center: location.coordinate, span: placeSpan)
        return true
    }

    private func lookUp() async {
        guard let placemark = try? await CLGeocoder().reverseGeocodeLocation(location()).first else {
            return
        }
        countryCode = placemark.isoCountryCode
        if name == suggestedName, let city = placemark.locality ?? placemark.administrativeArea {
            name = city
            suggestedName = city
        }
    }

    private func coordinate() -> String {
        String(format: "%.4f, %.4f", region.center.latitude, region.center.longitude)
    }

    private func edited() -> RemoteControlPlace {
        var coordinate = region.center
        if let place, !isMoved() {
            coordinate = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
        }
        let day = moblinCloudPlaceDay(date: date, timeZone: .current)
        let endDay = moblinCloudPlaceDay(date: endDate, timeZone: .current)
        return RemoteControlPlace(
            id: place?.id ?? "",
            name: name.trim(),
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            date: hasDate ? day : nil,
            endDate: hasDate && endDay > day ? endDay : nil,
            public: published
        )
    }

    private func save() {
        guard isAvailable() else {
            return
        }
        if place != nil {
            model.moblinCloudUpdatePlace(place: edited())
        } else {
            model.moblinCloudCreatePlace(place: edited(), countryCode: countryCode)
        }
        onDone()
    }

    private func form(map: Bool) -> some View {
        Form {
            Section {
                TextField("Name", text: $name)
            }
            if map {
                Section {
                    PlaceMapView(region: $region)
                        .aspectRatio(4 / 3, contentMode: .fill)
                        .listRowInsets(EdgeInsets())
                } footer: {
                    Text(mapHelp())
                }
            }
            Section {
                if hasDate {
                    DatePicker("Starts", selection: $date, displayedComponents: .date)
                    DatePicker("Ends", selection: $endDate, in: date..., displayedComponents: .date)
                    if !published {
                        TextButtonView("Remove dates") {
                            hasDate = false
                        }
                    }
                } else {
                    TextButtonView("Add dates") {
                        hasDate = true
                    }
                }
            }
            Section {
                Toggle("Published", isOn: $published)
            } footer: {
                if published, !hasDate {
                    Text("A published place needs a date.")
                } else {
                    Text("Published places are on your public map.")
                }
            }
            Section {
                TextButtonView(place == nil ? "Create" : "Save") {
                    save()
                }
                .disabled(!isAvailable())
            }
        }
    }

    var body: some View {
        Group {
            if orientation.isPortrait {
                form(map: true)
            } else {
                HStack(spacing: 0) {
                    VStack(alignment: .leading) {
                        PlaceMapView(region: $region)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        Text(mapHelp())
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding()
                    form(map: false)
                }
                .background(Color(uiColor: .systemGroupedBackground))
            }
        }
        .onChange(of: date) { [date] newDate in
            if Calendar.current.isDate(date, inSameDayAs: endDate) {
                endDate = newDate
            } else {
                endDate = max(newDate, endDate)
            }
        }
        .task {
            while !Task.isCancelled, !locate() {
                try? await sleep(seconds: 1)
            }
        }
        .task(id: coordinate()) {
            guard place == nil, isPicked() else {
                return
            }
            try? await sleep(seconds: 1)
            if !Task.isCancelled {
                await lookUp()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PlaceSheetView: View {
    let model: Model
    let title: LocalizedStringKey
    let place: RemoteControlPlace?
    @Binding var presenting: Bool

    private func region() -> MKCoordinateRegion {
        guard let place else {
            return unknownPlaceRegion
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude),
            span: placeSpan
        )
    }

    private func date() -> Date? {
        place?.date.flatMap { parseDay(day: $0) }
    }

    private func endDate() -> Date? {
        place?.endDate.flatMap { parseDay(day: $0) }
    }

    var body: some View {
        NavigationStack {
            PlaceFormView(
                model: model,
                orientation: model.orientation,
                place: place,
                name: place?.name ?? "",
                region: region(),
                hasDate: place == nil || date() != nil,
                date: date() ?? .now,
                endDate: endDate() ?? date() ?? .now,
                published: place?.public ?? true
            ) {
                presenting = false
            }
            .navigationTitle(title)
            .toolbar {
                CloseToolbar(presenting: $presenting)
            }
        }
    }
}

private struct CurrentPlaceLabelView: View {
    var body: some View {
        Text("Current")
            .font(.caption2)
            .bold()
            .textCase(.uppercase)
            .foregroundStyle(Color.green)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.green)
            }
            .fixedSize()
    }
}

private struct PlaceView: View {
    let place: RemoteControlPlace
    let current: Bool
    let today: String

    private func notes() -> String {
        var notes: [String] = []
        if let days = formatDays(place: place) {
            notes.append(days)
        }
        if let date = place.date, date > today {
            notes.append(String(localized: "Planned"))
        }
        return notes.joined(separator: " · ")
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                HStack {
                    Text(place.name)
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    if current {
                        CurrentPlaceLabelView()
                    }
                }
                if !notes().isEmpty {
                    Text(notes())
                        .font(.footnote)
                        .foregroundStyle(Color.gray)
                }
            }
            Spacer()
            if !place.public {
                Image(systemName: "lock")
                    .foregroundStyle(Color.gray)
            }
        }
    }
}

private struct PlaceRowView: View {
    let model: Model
    let place: RemoteControlPlace
    let current: Bool
    @State private var presentingEdit = false

    private func delete() {
        model.moblinCloudDeletePlace(id: place.id)
    }

    var body: some View {
        Button {
            presentingEdit = true
        } label: {
            PlaceView(place: place, current: current, today: model.moblinCloudPlaceToday())
        }
        .sheet(isPresented: $presentingEdit) {
            PlaceSheetView(model: model, title: "Place", place: place, presenting: $presentingEdit)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            SwipeLeftToDeleteButtonView {
                delete()
            }
        }
        .contextMenuDeleteButton {
            delete()
        }
    }
}

private struct PlacesView: View {
    let model: Model
    @ObservedObject var places: MoblinCloudPlaces
    @State private var presentingCreate = false

    var body: some View {
        Form {
            if places.loaded {
                Section {
                    CreateButtonView {
                        presentingCreate = true
                    }
                    .sheet(isPresented: $presentingCreate) {
                        PlaceSheetView(
                            model: model,
                            title: "Create place",
                            place: nil,
                            presenting: $presentingCreate
                        )
                    }
                }
                Section {
                    ForEach(places.places) { place in
                        PlaceRowView(
                            model: model,
                            place: place,
                            current: place.id == places.current?.id
                        )
                    }
                    if places.more {
                        HCenter {
                            ProgressView()
                        }
                        .id(places.loading)
                        .onAppear {
                            model.moblinCloudLoadMorePlaces()
                        }
                    }
                } footer: {
                    VStack(alignment: .leading) {
                        Text("The published place you are at today is current, by its dates.")
                        Text("")
                        SwipeLeftToDeleteHelpView(kind: String(localized: "a place"))
                        Text("")
                        Text("""
                        Add texts, pictures, links and tags to your places at \
                        [cloud.moblin.app](https://cloud.moblin.app/#travels).
                        """)
                    }
                }
            } else if !places.connected {
                Text("Not connected to Moblin Cloud.")
            }
        }
        .onAppear {
            model.moblinCloudLoadPlaces()
        }
        .onChange(of: places.connected) { connected in
            if connected {
                model.moblinCloudLoadPlaces()
            }
        }
        .navigationTitle("Places")
    }
}

struct QuickButtonLivePlaceView: View {
    let model: Model
    @ObservedObject var places: MoblinCloudPlaces

    private func current() -> String {
        guard places.loaded else {
            return noValue
        }
        return places.current?.name ?? String(localized: "-- None --")
    }

    var body: some View {
        NavigationLink {
            PlacesView(model: model, places: places)
        } label: {
            TextItemLocalizedView(name: "Place", value: current())
        }
        .onChange(of: places.connected) { connected in
            if connected {
                model.moblinCloudLoadPlaces()
            }
        }
    }
}
