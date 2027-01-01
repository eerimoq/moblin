import CoreLocation
import Foundation
@testable import Moblin
import Testing
import WeatherKit

private let streamId = "3F2B8C1E-5A4D-4E7F-9B6A-1C2D3E4F5A6B"

struct RemoteControlSuite {
    private func decode(_ json: String) throws -> RemoteControlRequest {
        try JSONDecoder().decode(RemoteControlRequest.self, from: Data(json.utf8))
    }

    @Test
    func moblinCloudStreamRequestsDecode() throws {
        guard case let .getStream(id: id, secrets: secrets) = try decode(
            #"{"getStream":{"id":"\#(streamId)","secrets":false}}"#
        ) else {
            Issue.record("Not getStream")
            return
        }
        #expect(id.uuidString == streamId && !secrets)
        guard case let .updateStream(stream: value, secrets: secrets) = try decode(
            #"{"updateStream":{"stream":{"id":"\#(streamId)","name":"Kick"},"secrets":true}}"#
        ) else {
            Issue.record("Not updateStream")
            return
        }
        let stream = try #require(remoteControlDecoded(SettingsStream.self, value))
        #expect(stream.id.uuidString == streamId && stream.name == "Kick" && secrets)
        guard case .createStream(stream: _, secrets: false) = try decode(
            #"{"createStream":{"stream":{"id":"\#(streamId)"},"secrets":false}}"#
        ) else {
            Issue.record("Not createStream")
            return
        }
        guard case .deleteStream = try decode(#"{"deleteStream":{"id":"\#(streamId)"}}"#) else {
            Issue.record("Not deleteStream")
            return
        }
        guard case .getWidgets(secrets: false) = try decode(#"{"getWidgets":{"secrets":false}}"#) else {
            Issue.record("Not getWidgets")
            return
        }
    }

    @Test(arguments: [
        #"{"getStream":{"id":"3F2B8C1E-5A4D-4E7F-9B6A-1C2D3E4F5A6B"}}"#,
        #"{"updateStream":{"stream":{"id":"3F2B8C1E-5A4D-4E7F-9B6A-1C2D3E4F5A6B"}}}"#,
        #"{"getWidgets":{}}"#,
    ])
    func requestsWithoutTheSecretsFlagAreRefused(json: String) {
        #expect(throws: (any Error).self) {
            try decode(json)
        }
    }

    @Test
    func settingsNameTheCurrentStream() throws {
        let settings = RemoteControlSettings(
            streams: [],
            currentStreamId: UUID(uuidString: streamId),
            scenes: [],
            autoSceneSwitchers: nil,
            bitratePresets: [],
            mics: [],
            srt: .init(connectionPrioritiesEnabled: false, connectionPriorities: [])
        )
        let json = try #require(try String(bytes: JSONEncoder().encode(settings), encoding: .utf8))
        #expect(json.contains(#""currentStreamId":"\#(streamId)""#))
    }

    private func encodeRequest(_ request: RemoteControlStreamerRequest) throws -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try String(
            bytes: encoder.encode(RemoteControlMessageToAssistant.request(id: 7, data: request)),
            encoding: .utf8
        )
    }

    private func encode(_ request: RemoteControlRequest) throws -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try String(bytes: encoder.encode(request), encoding: .utf8)
    }

    @Test(arguments: [
        (RemoteControlZoomCamera(position: .front, minX: 1, maxX: 2), ["1x", "2x"]),
        (RemoteControlZoomCamera(position: .front, minX: 1, maxX: 1.5), ["1x"]),
        (RemoteControlZoomCamera(position: .back, minX: 0.5, maxX: 15), ["0.5x", "1x", "5x"]),
        (RemoteControlZoomCamera(position: .back, minX: 1, maxX: 15), ["1x", "5x"]),
        (RemoteControlZoomCamera(position: .back, minX: 1, maxX: 4.9), ["1x"]),
        (RemoteControlZoomCamera(position: .other, minX: 0.5, maxX: 15), []),
    ])
    func activeZoomPresets(camera: RemoteControlZoomCamera, names: [String]) {
        let zoomPresets = RemoteControlSettingsZoomPresets(
            front: [
                RemoteControlZoomPreset(id: UUID(), name: "1x", x: 1),
                RemoteControlZoomPreset(id: UUID(), name: "2x", x: 2),
            ],
            back: [
                RemoteControlZoomPreset(id: UUID(), name: "0.5x", x: 0.5),
                RemoteControlZoomPreset(id: UUID(), name: "1x", x: 1),
                RemoteControlZoomPreset(id: UUID(), name: "5x", x: 5),
            ]
        )
        #expect(zoomPresets.active(camera: camera).map(\.name) == names)
    }

    @Test
    func stateChangesOnlyContainChangedFields() {
        var sent = RemoteControlState(zoom: 0.5, torchOn: false)
        #expect(sent.applyChanges(from: .init(zoom: 0.5, torchOn: true)) == .init(torchOn: true))
        #expect(sent == .init(zoom: 0.5, torchOn: true))
    }

    @Test
    func stateChangesContainTorchLevelOnlyWhenChanged() {
        var sent = RemoteControlState(torchOn: true, torchLevel: 1)
        #expect(sent.applyChanges(from: .init(torchOn: true, torchLevel: 0.5)) == .init(torchLevel: 0.5))
        #expect(sent.applyChanges(from: .init(torchLevel: 0.5)) == nil)
        #expect(sent == .init(torchOn: true, torchLevel: 0.5))
    }

    @Test
    func stateChangesAreNilWhenNothingChanged() {
        var sent = RemoteControlState(zoomPreset: UUID(uuidString: "7E3854FA-A449-4C72-B2BF-C2246541CCE8"),
                                      zoomCamera: .init(position: .back, minX: 0.5, maxX: 15))
        #expect(sent.applyChanges(from: sent) == nil)
    }

    @Test
    func stateChangesKeepFieldsMissingInUpdate() {
        var sent = RemoteControlState(torchOn: false)
        #expect(sent.applyChanges(from: .init(streaming: false)) == .init(streaming: false))
        #expect(sent == .init(streaming: false, torchOn: false))
    }

    @Test
    func stateChangesOnlyContainChangedFilters() {
        var sent = RemoteControlState(filters: [.movie: true])
        #expect(sent.applyChanges(from: .init(filters: [.movie: true, .sepia: true])) == .init(filters: [
            .sepia: true,
        ]))
        #expect(sent == .init(filters: [.movie: true, .sepia: true]))
    }

    @Test
    func stateChangesAreNilWhenNoFilterChanged() {
        var sent = RemoteControlState(filters: [.movie: true, .sepia: false])
        #expect(sent.applyChanges(from: .init(filters: [.sepia: false])) == nil)
    }

    @Test
    func gimbalRequests() throws {
        #expect(try encode(.setGimbalTracking(on: true)) == #"{"setGimbalTracking":{"on":true}}"#)
        #expect(try encode(.setGimbalMovement(x: 1, y: -1)) == #"{"setGimbalMovement":{"x":1,"y":-1}}"#)
        #expect(try encode(.animateGimbal(motion: .kapow)) == #"{"animateGimbal":{"motion":{"kapow":{}}}}"#)
        #expect(try encode(.saveGimbalPreset) == #"{"saveGimbalPreset":{}}"#)
    }

    @Test
    func placeResponses() throws {
        let message = try RemoteControlMessageToStreamer.fromJson(data: """
        {"response":{"id":3,"result":{"ok":{}},"data":{"getPlaces":{"places":[\
        {"id":"a","name":"Stockholm","latitude":59.5,"longitude":18.25,\
        "date":"2025-06-01","endDate":"2025-06-03","public":true},\
        {"id":"b","name":"Someday","latitude":1.5,"longitude":-2.5,"public":false}],"more":true}}}}
        """)
        guard case let .response(id: 3, result: .ok, data: .getPlaces(
            places: places,
            more: more,
            current: current
        )) = message else {
            Issue.record("Not getPlaces")
            return
        }
        #expect(places == [
            RemoteControlPlace(
                id: "a",
                name: "Stockholm",
                latitude: 59.5,
                longitude: 18.25,
                date: "2025-06-01",
                endDate: "2025-06-03",
                public: true
            ),
            RemoteControlPlace(
                id: "b",
                name: "Someday",
                latitude: 1.5,
                longitude: -2.5,
                date: nil,
                endDate: nil,
                public: false
            ),
        ])
        #expect(more)
        #expect(current == nil)
        let second = try RemoteControlMessageToStreamer.fromJson(data: """
        {"response":{"id":4,"result":{"ok":{}},"data":{"getPlaces":{"places":[],"more":false,\
        "current":{"id":"a","name":"Stockholm","latitude":59.5,"longitude":18.25,"date":"2025-06-01","public":true}}}}}
        """)
        guard case let .response(
            id: 4,
            result: .ok,
            data: .getPlaces(places: _, more: false, current: place)
        ) =
            second
        else {
            Issue.record("Not getPlaces")
            return
        }
        #expect(place == RemoteControlPlace(
            id: "a",
            name: "Stockholm",
            latitude: 59.5,
            longitude: 18.25,
            date: "2025-06-01",
            endDate: nil,
            public: true
        ))
        guard case .response(id: 5, result: .ok, data: nil) = try RemoteControlMessageToStreamer
            .fromJson(data: #"{"response":{"id":5,"result":{"ok":{}}}}"#)
        else {
            Issue.record("Not an empty response")
            return
        }
        guard case let .response(id: 6, result: .error, data: .error(message: message)) =
            try RemoteControlMessageToStreamer.fromJson(data: """
            {"response":{"id":6,"result":{"error":{}},"data":{"error":{"message":"At most 500 places can be added."}}}}
            """)
        else {
            Issue.record("Not an error")
            return
        }
        #expect(message == "At most 500 places can be added.")
    }

    @Test
    func placeRequests() throws {
        #expect(try encodeRequest(.getPlaces(offset: 25)) ==
            #"{"request":{"data":{"getPlaces":{"offset":25}},"id":7}}"#)
        #expect(try encodeRequest(.deletePlace(id: "a")) ==
            #"{"request":{"data":{"deletePlace":{"id":"a"}},"id":7}}"#)
        #expect(try encodeRequest(.createPlace(
            name: "Visby",
            latitude: 57.5,
            longitude: 18.25,
            date: "2025-06-04",
            endDate: "2025-06-06",
            public: true,
            countryCode: "SE"
        )) == """
        {"request":{"data":{"createPlace":{"countryCode":"SE","date":"2025-06-04","endDate":"2025-06-06",\
        "latitude":57.5,"longitude":18.25,"name":"Visby","public":true}},"id":7}}
        """)
        #expect(try encodeRequest(.updatePlace(
            id: "a",
            name: "Sea",
            latitude: 0.5,
            longitude: -0.5,
            date: nil,
            endDate: nil,
            public: false
        )) == """
        {"request":{"data":{"updatePlace":{"id":"a","latitude":0.5,"longitude":-0.5,"name":"Sea",\
        "public":false}},"id":7}}
        """)
    }

    struct PlaceDayCase: CustomTestStringConvertible {
        let timeZone: String
        let day: String

        var testDescription: String {
            timeZone
        }
    }

    @Test(arguments: [
        PlaceDayCase(timeZone: "UTC", day: "2025-06-04"),
        PlaceDayCase(timeZone: "Asia/Tokyo", day: "2025-06-05"),
        PlaceDayCase(timeZone: "America/Los_Angeles", day: "2025-06-04"),
    ])
    func placeDayIsInTheTimeZone(testCase: PlaceDayCase) throws {
        #expect(try moblinCloudPlaceDay(
            date: Date(timeIntervalSince1970: 1_749_078_000),
            timeZone: #require(TimeZone(identifier: testCase.timeZone))
        ) == testCase.day)
    }

    struct PlaceWithDayCase: CustomTestStringConvertible {
        let date: String?
        var endDate: String?
        let day: String
        let newDate: String?
        var newEndDate: String?

        var testDescription: String {
            "\(date ?? "-") to \(endDate ?? "-") with \(day)"
        }
    }

    @Test(arguments: [
        PlaceWithDayCase(date: "2025-06-04", day: "2025-06-04", newDate: "2025-06-04"),
        PlaceWithDayCase(
            date: "2025-06-04",
            day: "2025-06-05",
            newDate: "2025-06-04",
            newEndDate: "2025-06-05"
        ),
        PlaceWithDayCase(
            date: "2025-06-02",
            endDate: "2025-06-04",
            day: "2025-06-03",
            newDate: "2025-06-02",
            newEndDate: "2025-06-04"
        ),
        PlaceWithDayCase(
            date: "2025-06-02",
            endDate: "2025-06-04",
            day: "2025-06-05",
            newDate: "2025-06-02",
            newEndDate: "2025-06-05"
        ),
        PlaceWithDayCase(
            date: "2025-06-05",
            day: "2025-06-04",
            newDate: "2025-06-04",
            newEndDate: "2025-06-05"
        ),
        PlaceWithDayCase(date: "2025-06-04", endDate: "2025-06-04", day: "2025-06-04", newDate: "2025-06-04"),
        PlaceWithDayCase(date: nil, day: "2025-06-04", newDate: nil),
    ])
    func placeWithDayHoldsTheDay(testCase: PlaceWithDayCase) {
        let place = RemoteControlPlace(
            id: "1",
            name: "Stockholm",
            latitude: 59.33,
            longitude: 18.07,
            date: testCase.date,
            endDate: testCase.endDate,
            public: true
        )
        let changed = moblinCloudPlaceWithDay(place: place, day: testCase.day)
        #expect(changed.date == testCase.newDate && changed.endDate == testCase.newEndDate)
    }

    struct PlaceHoldsDayCase: CustomTestStringConvertible {
        let date: String?
        var endDate: String?
        let holds: Bool

        var testDescription: String {
            "\(date ?? "-") to \(endDate ?? "-")"
        }
    }

    @Test(arguments: [
        PlaceHoldsDayCase(date: "2025-06-04", holds: true),
        PlaceHoldsDayCase(date: "2025-06-04", endDate: "2025-06-04", holds: true),
        PlaceHoldsDayCase(date: "2025-06-02", endDate: "2025-06-05", holds: true),
        PlaceHoldsDayCase(date: "2025-06-02", endDate: "2025-06-03", holds: false),
        PlaceHoldsDayCase(date: "2025-06-03", holds: false),
        PlaceHoldsDayCase(date: "2025-06-05", holds: false),
        PlaceHoldsDayCase(date: nil, holds: false),
    ])
    func placeHoldsTheDaysFromItsFirstToItsLast(testCase: PlaceHoldsDayCase) {
        let place = RemoteControlPlace(
            id: "1",
            name: "Stockholm",
            latitude: 59.33,
            longitude: 18.07,
            date: testCase.date,
            endDate: testCase.endDate,
            public: true
        )
        #expect(moblinCloudPlaceHoldsDay(place: place, day: "2025-06-04") == testCase.holds)
    }

    struct CheckInCase: CustomTestStringConvertible {
        let name: String
        var date: String? = "2025-06-04"
        var latitude = 59.33
        var kind = "stay"
        var newEndDate: String?

        var testDescription: String {
            name
        }
    }

    @Test(arguments: [
        CheckInCase(name: "at the current place today"),
        CheckInCase(
            name: "at the current place that ended",
            date: "2025-06-03",
            kind: "extend",
            newEndDate: "2025-06-04"
        ),
        CheckInCase(name: "far from the current place", latitude: 60.33, kind: "none"),
    ])
    func checkInAtTheCurrentPlaceStaysOrExtendsIt(testCase: CheckInCase) {
        let current = RemoteControlPlace(
            id: "1",
            name: "Stockholm",
            latitude: 59.33,
            longitude: 18.07,
            date: testCase.date,
            endDate: nil,
            public: true
        )
        let plan = moblinCloudCheckInAtCurrentPlace(
            current: current,
            location: CLLocation(latitude: testCase.latitude, longitude: 18.07),
            day: "2025-06-04"
        )
        var extended = current
        extended.endDate = testCase.newEndDate
        let expected: MoblinCloudCheckIn? = switch testCase.kind {
        case "stay":
            .stay(place: current)
        case "extend":
            .extend(place: extended)
        default:
            nil
        }
        #expect(plan == expected)
    }

    @Test
    func checkInWithoutACurrentPlaceIsNotAtIt() {
        #expect(moblinCloudCheckInAtCurrentPlace(
            current: nil,
            location: CLLocation(latitude: 59.33, longitude: 18.07),
            day: "2025-06-04"
        ) == nil)
    }

    struct SamePlaceCase: CustomTestStringConvertible {
        let latitude: Double
        let same: Bool

        var testDescription: String {
            "\(latitude)"
        }
    }

    @Test(arguments: [
        SamePlaceCase(latitude: 59.33, same: true),
        SamePlaceCase(latitude: 59.53, same: true),
        SamePlaceCase(latitude: 59.57, same: false),
    ])
    func placeIsTheSameWithin25Kilometers(testCase: SamePlaceCase) {
        let place = RemoteControlPlace(
            id: "1",
            name: "Stockholm",
            latitude: 59.33,
            longitude: 18.07,
            date: nil,
            endDate: nil,
            public: true
        )
        #expect(moblinCloudIsSamePlace(
            place: place,
            location: CLLocation(latitude: testCase.latitude, longitude: 18.07)
        ) == testCase.same)
    }

    @Test
    func placeLocationIsRoundedToAboutAKilometer() {
        let rounded = moblinCloudRoundPlaceLocation(location: CLLocation(
            latitude: 59.32764,
            longitude: -18.07251
        ))
        #expect(rounded.coordinate.latitude == 59.33 && rounded.coordinate.longitude == -18.07)
    }

    @Test
    func tallyRequests() throws {
        #expect(try encode(.showTally(
            message: "On air",
            background: RgbColor(red: 255, green: 0, blue: 0),
            foreground: .white
        )) == """
        {"showTally":{"background":{"blue":0,"green":0,"red":255},\
        "foreground":{"blue":255,"green":255,"red":255},"message":"On air"}}
        """)
        #expect(try encode(.hideTally) == #"{"hideTally":{}}"#)
        let request = try JSONDecoder().decode(
            RemoteControlRequest.self,
            from: Data("""
            {"showTally":{"message":"Hi","background":{"red":1,"green":2,"blue":3},
            "foreground":{"red":4,"green":5,"blue":6}}}
            """.utf8)
        )
        guard case let .showTally(message: message, background: background, foreground: foreground) = request
        else {
            Issue.record("not a tally")
            return
        }
        #expect(background == RgbColor(red: 1, green: 2, blue: 3))
        #expect(foreground == RgbColor(red: 4, green: 5, blue: 6))
        #expect(message == "Hi")
    }

    @Test
    @MainActor
    func tallyShowAndHide() {
        let tally = Tally()
        #expect(tally.state == nil)
        tally.show(message: "Preview", background: .white, foreground: .black)
        #expect(tally.state?.background == .white)
        #expect(tally.state?.foreground == .black)
        #expect(tally.state?.message == "Preview")
        tally.show(message: "Program", background: .black, foreground: .white)
        #expect(tally.state?.background == .black)
        #expect(tally.state?.foreground == .white)
        #expect(tally.state?.message == "Program")
        tally.hide()
        #expect(tally.state == nil)
    }

    @Test
    func sendMessageRequest() throws {
        #expect(try encode(.sendMessage(name: nil, text: "Hello")) == #"{"sendMessage":{"text":"Hello"}}"#)
        #expect(try encode(.sendMessage(name: "Erik", text: "Hello")) ==
            #"{"sendMessage":{"name":"Erik","text":"Hello"}}"#)
        let request = try JSONDecoder().decode(
            RemoteControlRequest.self,
            from: Data(#"{"sendMessage":{"text":"Hello"}}"#.utf8)
        )
        guard case let .sendMessage(name: name, text: text) = request else {
            Issue.record("not a message")
            return
        }
        #expect(name == nil)
        #expect(text == "Hello")
    }

    @Test(arguments: [
        #"{"createPoll":{"duration":60,"options":["Yes","No"],"title":"Pizza?"}}"#,
        #"{"createPrediction":{"duration":300,"options":["Yes","No"],"title":"Win?"}}"#,
        #"{"raid":{"channel":"erik"}}"#,
        #"{"runCommercial":{"duration":30}}"#,
        #"{"sendAnnouncement":{"color":"primary","message":"Hi"}}"#,
        #"{"setSlowMode":{"duration":30}}"#,
        #"{"setSlowMode":{}}"#,
        #"{"setFollowersOnly":{"duration":600}}"#,
        #"{"setSubscribersOnly":{"on":true}}"#,
        #"{"setEmotesOnly":{"on":false}}"#,
        #"{"setShowViewCount":{"on":true}}"#,
        #"{"ban":{"reason":"Spam","user":"troll"}}"#,
        #"{"ban":{"user":"troll"}}"#,
        #"{"timeout":{"duration":60,"user":"troll"}}"#,
        #"{"unban":{"user":"troll"}}"#,
        #"{"mod":{"user":"friend"}}"#,
        #"{"unmod":{"user":"friend"}}"#,
        #"{"vip":{"user":"friend"}}"#,
        #"{"unvip":{"user":"friend"}}"#,
    ])
    func platformActionRequests(action: String) throws {
        let json = #"{"platformAction":{"action":\#(action),"platform":"twitch"}}"#
        #expect(try encode(decode(json)) == json)
    }

    @Test
    func platformActionResponse() throws {
        let data = try JSONEncoder().encode(RemoteControlResponse.platformAction(result: .notLoggedIn))
        #expect(String(bytes: data, encoding: .utf8) == #"{"platformAction":{"result":"notLoggedIn"}}"#)
    }

    @Test
    func musicRequests() throws {
        #expect(try encode(.music(command: .play)) == #"{"music":{"command":{"play":{}}}}"#)
        #expect(try encode(.music(command: .add(title: "Song", user: nil, requestId: nil))) ==
            #"{"music":{"command":{"add":{"title":"Song"}}}}"#)
        #expect(try encode(.music(command: .add(title: "Song", user: "Erik", requestId: nil))) ==
            #"{"music":{"command":{"add":{"title":"Song","user":"Erik"}}}}"#)
        #expect(try encode(.music(command: .add(title: "Song", user: "Erik", requestId: "ORDER1"))) ==
            #"{"music":{"command":{"add":{"requestId":"ORDER1","title":"Song","user":"Erik"}}}}"#)
        #expect(try encode(.music(command: .find(title: "Song"))) ==
            #"{"music":{"command":{"find":{"title":"Song"}}}}"#)
        #expect(try encode(.music(command: .remove(id: "1"))) ==
            #"{"music":{"command":{"remove":{"id":"1"}}}}"#)
        let request = try JSONDecoder().decode(
            RemoteControlRequest.self,
            from: Data(#"{"music":{"command":{"add":{"title":"Song","user":"Erik"}}}}"#.utf8)
        )
        guard case let .music(command: .add(title: title, user: user, requestId: requestId)) = request else {
            Issue.record("not an add")
            return
        }
        #expect(title == "Song")
        #expect(user == "Erik")
        #expect(requestId == nil)
    }

    @Test
    func tipRequests() throws {
        let message = RemoteControlRequest.tip(name: "Erik",
                                               message: "Hi",
                                               kind: .message(amount: "7.00", currency: "USD"),
                                               requestId: "ORDER1")
        #expect(try encode(message) == """
        {"tip":{"kind":{"message":{"amount":"7.00","currency":"USD"}},\
        "message":"Hi","name":"Erik","requestId":"ORDER1"}}
        """)
        let effect = RemoteControlRequest.tip(name: "Erik",
                                              message: "",
                                              kind: .effect(sound: "Bad chili fart"),
                                              requestId: "ORDER2")
        #expect(try encode(effect) == """
        {"tip":{"kind":{"effect":{"sound":"Bad chili fart"}},"message":"","name":"Erik","requestId":"ORDER2"}}
        """)
        let wheelOfLuck = """
        {"tip":{"name":"Erik","message":"Go!","kind":{"wheelOfLuck":{"count":3}},"requestId":"ORDER3"}}
        """
        let request = try JSONDecoder().decode(RemoteControlRequest.self, from: Data(wheelOfLuck.utf8))
        guard case let .tip(name, message, .wheelOfLuck(count), requestId) = request else {
            Issue.record("not a wheel of luck tip")
            return
        }
        #expect(name == "Erik")
        #expect(message == "Go!")
        #expect(count == 3)
        #expect(requestId == "ORDER3")
    }

    @Test
    func musicResponses() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let found = RemoteControlResponse.musicFind(song: RemoteControlMusicFoundSong(
            id: "1440818839",
            title: "Song",
            artist: "Band",
            duration: 213
        ))
        #expect(try String(bytes: encoder.encode(found), encoding: .utf8) ==
            #"{"musicFind":{"song":{"artist":"Band","duration":213,"id":"1440818839","title":"Song"}}}"#)
        #expect(try String(
            bytes: encoder.encode(RemoteControlResponse.musicFind(song: nil)),
            encoding: .utf8
        ) ==
            #"{"musicFind":{}}"#)
    }

    @Test
    func remoteSceneDataVariables() throws {
        let variables = RemoteControlRemoteSceneDataVariables(variables: createVariables())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        let encoded = try String(bytes: encoder.encode(variables), encoding: .utf8)
        #expect(encoded == """
        {
          "activeEnergyBurned" : 350,
          "altitude" : 243.5,
          "altitudeAscent" : 120.25,
          "altitudeDescent" : 80.5,
          "area" : "Malmö",
          "averageSpeed" : 7.25,
          "bitrate" : "5000 kbps",
          "bitrateAndTotal" : "5000 kbps, 1.2 GB",
          "bonding" : "60% Cellular, 40% WiFi",
          "browserTitle" : "Title",
          "city" : "Malmö",
          "condition" : "clear",
          "conditions" : "sun.max",
          "country" : "Sweden",
          "countryFlag" : "🇸🇪",
          "cyclingCadence" : "90",
          "cyclingPower" : "250 W",
          "cyclingSpeed" : 10,
          "date" : 745043166,
          "debugOverlayLines" : [
            "First line",
            "Second line"
          ],
          "distance" : 1700.75,
          "feelsLikeTemperature" : {
            "unit" : {
              "converter" : {
                "coefficient" : 1,
                "constant" : 273.15
              },
              "symbol" : "°C"
            },
            "value" : 17
          },
          "fps" : 30,
          "gForce" : {
            "max" : 3.5,
            "now" : 1.5,
            "recentMax" : 2.5
          },
          "heartRates" : {
            "Belt" : null,
            "Watch" : 75
          },
          "latestFollower" : "Follower",
          "latestSubscriber" : "Subscriber",
          "muted" : true,
          "neighborhood" : "Möllevången",
          "power" : 210,
          "resolution" : "1920x1080",
          "runningMetrics" : {
            "Foot pod" : {
              "cadence" : 180,
              "distance" : 4200,
              "speed" : 3.5
            }
          },
          "slope" : "5%",
          "speed" : 5.5,
          "splitAltitudeAscent" : 40.75,
          "splitAltitudeDescent" : 30.25,
          "splitDistance" : 5400.5,
          "state" : "Skåne",
          "stepCount" : 8000,
          "systemMonitor" : "12% 300 MB",
          "temperature" : {
            "unit" : {
              "converter" : {
                "coefficient" : 1,
                "constant" : 273.15
              },
              "symbol" : "°C"
            },
            "value" : 22
          },
          "teslaBatteryLevel" : "80%",
          "teslaDrive" : "D",
          "teslaMedia" : "Song",
          "windGust" : {
            "unit" : {
              "converter" : {
                "coefficient" : 1,
                "constant" : 0
              },
              "symbol" : "m\\/s"
            },
            "value" : 8.5
          },
          "windSpeed" : {
            "unit" : {
              "converter" : {
                "coefficient" : 1,
                "constant" : 0
              },
              "symbol" : "m\\/s"
            },
            "value" : 3
          },
          "workoutDistance" : 4200
        }
        """)
    }

    @Test
    func stats() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        let encoded = try String(bytes: encoder.encode(createRemoteControlStats()), encoding: .utf8)
        #expect(encoded == """
        {
          "activeEnergyBurned" : 350,
          "altitude" : 243.5,
          "altitudeAscent" : 120.25,
          "altitudeDescent" : 80.5,
          "area" : "Malmö",
          "averageSpeed" : 7.25,
          "city" : "Malmö",
          "condition" : "rain",
          "country" : "Sweden",
          "countryFlag" : "🇸🇪",
          "cyclingCadence" : 90,
          "cyclingPower" : 250,
          "cyclingSpeed" : 10,
          "date" : 745043166,
          "distance" : 1700.75,
          "feelsLikeTemperature" : 17,
          "gForce" : {
            "max" : 3.5,
            "now" : 1.5,
            "recentMax" : 2.5
          },
          "heartRates" : {
            "Belt" : null,
            "Watch" : 75
          },
          "humidity" : 0.75,
          "isDaylight" : true,
          "latitude" : 55.60587,
          "longitude" : 13.00073,
          "neighborhood" : "Möllevången",
          "power" : 210,
          "slopePercent" : 5.5,
          "speed" : 5.5,
          "splitAltitudeAscent" : 40.75,
          "splitAltitudeDescent" : 30.25,
          "splitDistance" : 5400.5,
          "state" : "Skåne",
          "stepCount" : 8000,
          "temperature" : 22,
          "timeZone" : "Europe\\/Stockholm",
          "windDirection" : 225,
          "windGust" : 8.5,
          "windSpeed" : 3,
          "workoutDistance" : 4200
        }
        """)
    }

    @Test
    func statsDecode() throws {
        let stats = createRemoteControlStats()
        let encoded = try JSONEncoder().encode(stats)
        let decoded = try JSONDecoder().decode(RemoteControlStats.self, from: encoded)
        #expect(decoded.date == stats.date)
        #expect(decoded.timeZone == "Europe/Stockholm")
        #expect(decoded.speed == 5.5)
        #expect(decoded.averageSpeed == 7.25)
        #expect(decoded.altitude == 243.5)
        #expect(decoded.latitude == 55.60587)
        #expect(decoded.longitude == 13.00073)
        #expect(decoded.distance == 1700.75)
        #expect(decoded.splitDistance == 5400.5)
        #expect(decoded.slopePercent == 5.5)
        #expect(decoded.altitudeAscent == 120.25)
        #expect(decoded.altitudeDescent == 80.5)
        #expect(decoded.splitAltitudeAscent == 40.75)
        #expect(decoded.splitAltitudeDescent == 30.25)
        #expect(decoded.temperature == 22)
        #expect(decoded.feelsLikeTemperature == 17)
        #expect(decoded.windSpeed == 3)
        #expect(decoded.windGust == 8.5)
        #expect(decoded.windDirection == 225)
        #expect(decoded.humidity == 0.75)
        #expect(decoded.condition == "rain")
        #expect(decoded.isDaylight == true)
        #expect(decoded.country == "Sweden")
        #expect(decoded.countryFlag == "🇸🇪")
        #expect(decoded.state == "Skåne")
        #expect(decoded.area == "Malmö")
        #expect(decoded.city == "Malmö")
        #expect(decoded.neighborhood == "Möllevången")
        #expect(decoded.heartRates == ["Watch": 75, "Belt": nil])
        #expect(decoded.activeEnergyBurned == 350)
        #expect(decoded.workoutDistance == 4200)
        #expect(decoded.power == 210)
        #expect(decoded.stepCount == 8000)
        #expect(decoded.cyclingPower == 250)
        #expect(decoded.cyclingCadence == 90)
        #expect(decoded.cyclingSpeed == 10)
        #expect(decoded.gForce?.now == 1.5)
        #expect(decoded.gForce?.recentMax == 2.5)
        #expect(decoded.gForce?.max == 3.5)
    }

    private func createRemoteControlStats() -> RemoteControlStats {
        RemoteControlStats(date: Date(timeIntervalSince1970: 1_723_350_366),
                           timeZone: "Europe/Stockholm",
                           speed: 5.5,
                           averageSpeed: 7.25,
                           altitude: 243.5,
                           latitude: 55.60587,
                           longitude: 13.00073,
                           distance: 1700.75,
                           splitDistance: 5400.5,
                           slopePercent: 5.5,
                           altitudeAscent: 120.25,
                           altitudeDescent: 80.5,
                           splitAltitudeAscent: 40.75,
                           splitAltitudeDescent: 30.25,
                           temperature: 22,
                           feelsLikeTemperature: 17,
                           windSpeed: 3,
                           windGust: 8.5,
                           windDirection: 225,
                           humidity: 0.75,
                           condition: "rain",
                           isDaylight: true,
                           country: "Sweden",
                           countryFlag: "🇸🇪",
                           state: "Skåne",
                           area: "Malmö",
                           city: "Malmö",
                           neighborhood: "Möllevången",
                           heartRates: ["Watch": 75, "Belt": nil],
                           activeEnergyBurned: 350,
                           workoutDistance: 4200,
                           power: 210,
                           stepCount: 8000,
                           cyclingPower: 250,
                           cyclingCadence: 90,
                           cyclingSpeed: 10,
                           gForce: GForce(now: 1.5, recentMax: 2.5, max: 3.5))
    }

    private func createVariables() -> Variables {
        Variables(timestamp: .now,
                  bitrate: "5000 kbps",
                  bitrateAndTotal: "5000 kbps, 1.2 GB",
                  bonding: "60% Cellular, 40% WiFi",
                  resolution: "1920x1080",
                  fps: 30,
                  date: Date(timeIntervalSince1970: 1_723_350_366),
                  debugOverlayLines: ["First line", "Second line"],
                  speed: 5.5,
                  averageSpeed: 7.25,
                  altitude: 243.5,
                  distance: 1700.75,
                  splitDistance: 5400.5,
                  altitudeAscent: 120.25,
                  altitudeDescent: 80.5,
                  splitAltitudeAscent: 40.75,
                  splitAltitudeDescent: 30.25,
                  slope: "5%",
                  conditions: "sun.max",
                  condition: .clear,
                  temperature: Measurement(value: 22, unit: UnitTemperature.celsius),
                  feelsLikeTemperature: Measurement(value: 17, unit: UnitTemperature.celsius),
                  windSpeed: Measurement(value: 3, unit: UnitSpeed.metersPerSecond),
                  windGust: Measurement(value: 8.5, unit: UnitSpeed.metersPerSecond),
                  country: "Sweden",
                  countryFlag: "🇸🇪",
                  state: "Skåne",
                  area: "Malmö",
                  city: "Malmö",
                  neighborhood: "Möllevången",
                  muted: true,
                  heartRates: ["Watch": 75, "Belt": nil],
                  activeEnergyBurned: 350,
                  workoutDistance: 4200,
                  power: 210,
                  stepCount: 8000,
                  teslaBatteryLevel: "80%",
                  teslaDrive: "D",
                  teslaMedia: "Song",
                  cyclingPower: "250 W",
                  cyclingCadence: "90",
                  cyclingSpeed: 10,
                  runningMetrics: ["Foot pod": .init(speed: 3.5, cadence: 180, distance: 4200)],
                  browserTitle: "Title",
                  gForce: GForce(now: 1.5, recentMax: 2.5, max: 3.5),
                  latestSubscriber: "Subscriber",
                  latestFollower: "Follower",
                  systemMonitor: "12% 300 MB")
    }

    @Test
    func sceneWidgetWithoutSceneOverRemoteControl() throws {
        let data = try JSONEncoder().encode(RemoteControlRemoteSceneSettingsWidgetTypeScene(
            scene: SettingsWidgetScene()
        ))
        #expect(String(bytes: data, encoding: .utf8) ==
            #"{"sceneId":"00000000-0000-0000-0000-000000000000"}"#)
        let decoded = try JSONDecoder().decode(
            RemoteControlRemoteSceneSettingsWidgetTypeScene.self,
            from: data
        )
        #expect(decoded.toSettings().sceneId == nil)
    }

    @Test
    func sceneWidgetWithSceneOverRemoteControl() {
        let scene = SettingsWidgetScene()
        scene.sceneId = UUID()
        let wire = RemoteControlRemoteSceneSettingsWidgetTypeScene(scene: scene)
        #expect(wire.toSettings().sceneId == scene.sceneId)
    }

    @Test
    func browserWidgetMatchSceneSizeOverRemoteControl() throws {
        let browser = SettingsWidgetBrowser()
        browser.matchSceneSize = true
        let data = try JSONEncoder()
            .encode(RemoteControlRemoteSceneSettingsWidgetTypeBrowser(browser: browser))
        let decoded = try JSONDecoder().decode(RemoteControlRemoteSceneSettingsWidgetTypeBrowser.self,
                                               from: data)
        #expect(decoded.toSettings().matchSceneSize)
    }

    @Test
    func browserWidgetFromOlderPeerOverRemoteControl() throws {
        let data = Data("""
        {"url":"https://example.com","width":500,"height":500,"mode":"audioOnly","fps":5,"styleSheet":""}
        """.utf8)
        let decoded = try JSONDecoder().decode(RemoteControlRemoteSceneSettingsWidgetTypeBrowser.self,
                                               from: data)
        #expect(!decoded.toSettings().matchSceneSize)
    }

    @Test
    func macroRequestsDecode() throws {
        guard case let .createMacro(macro: created) = try decode(
            #"{"createMacro":{"macro":{"id":"\#(streamId)","name":"Intro"}}}"#
        ) else {
            Issue.record("Not createMacro")
            return
        }
        var macro = try #require(remoteControlDecoded(SettingsMacrosMacro.self, created))
        #expect(macro.id.uuidString == streamId && macro.name == "Intro")
        guard case let .updateMacro(macro: updated) = try decode(
            #"{"updateMacro":{"macro":{"id":"\#(streamId)","name":"Outro"}}}"#
        ) else {
            Issue.record("Not updateMacro")
            return
        }
        macro = try #require(remoteControlDecoded(SettingsMacrosMacro.self, updated))
        #expect(macro.id.uuidString == streamId && macro.name == "Outro")
        guard case let .deleteMacro(id: id) = try decode(#"{"deleteMacro":{"id":"\#(streamId)"}}"#) else {
            Issue.record("Not deleteMacro")
            return
        }
        #expect(id.uuidString == streamId)
    }

    @Test
    func setMacrosOrderRequestDecodes() throws {
        guard case let .setMacrosOrder(ids: ids) = try decode(#"{"setMacrosOrder":{"ids":["\#(streamId)"]}}"#)
        else {
            Issue.record("Not setMacrosOrder")
            return
        }
        #expect(ids.map(\.uuidString) == [streamId])
    }
}
