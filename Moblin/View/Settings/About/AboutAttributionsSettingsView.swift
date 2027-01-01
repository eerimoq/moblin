import SwiftUI

private struct Attribution {
    let name: String
    let text: [String]
}

private let soundAttributions: [Attribution] = [
    Attribution(
        name: "Airhorn",
        text: [
            "DJ airhorn sound by pfranzen",
            "-- https://freesound.org/s/528807/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Applause",
        text: [
            "Applause #1 by Joseph Sardin",
            "-- https://bigsoundbank.com/applause-1-s2363.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Aww",
        text: [
            "aww.wav by phmiller42",
            "-- https://freesound.org/s/124996/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Bad chili fart",
        text: [
            "Bad Chili Fart.wav by deleted_user_1391979",
            "-- https://freesound.org/s/94989/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Boing",
        text: [
            "Boing.wav by juskiddink",
            "-- https://freesound.org/s/140867/",
            "-- License: Attribution 4.0",
        ]
    ),
    Attribution(
        name: "Boo",
        text: [
            "boooh.wav by valeriebbb96",
            "-- https://freesound.org/s/403060/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Boxing bell",
        text: [
            "Boxing bell #1 by Joseph Sardin",
            "-- https://bigsoundbank.com/boxing-bell-1-s1926.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Burp",
        text: [
            "Burp #1 by Joseph Sardin",
            "-- https://bigsoundbank.com/burp-1-s1707.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Cash register",
        text: [
            "Cash Register by kiddpark",
            "-- https://freesound.org/s/201159/",
            "-- License: Attribution 4.0",
        ]
    ),
    Attribution(
        name: "Cheering",
        text: [
            "Teenagers cheering and clapping #2 by Joseph Sardin",
            "-- https://bigsoundbank.com/shouts-and-applauses-of-teens-2-s0237.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Coin dropping",
        text: [
            "Coin dropping.wav by Jace",
            "-- https://freesound.org/s/17502/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Cow moo",
        text: [
            "Cow moos #3 by Joseph Sardin",
            "-- https://bigsoundbank.com/cow-moos-3-s2383.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Crickets",
        text: [
            "Lone cricket with other background crickets by ellie.vanderlip",
            "-- https://freesound.org/s/704380/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Crowd cheer",
        text: [
            "smallcrowd.wav by moxobna",
            "-- https://freesound.org/s/32260/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Crowd gasp",
        text: [
            "Crowd shock.wav by deleted_user_2104797",
            "-- https://freesound.org/s/324898/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Dingaling",
        text: [
            "dingaling by morrisjm",
            "-- https://freesound.org/s/268756/",
            "-- License: Attribution 4.0",
        ]
    ),
    Attribution(
        name: "Drum roll",
        text: [
            "Drum roll 3 M by Joseph Sardin",
            "-- https://bigsoundbank.com/drum-roll-3-m-s2407.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Fanfare",
        text: [
            "Success Fanfare Trumpets.mp3 by FunWithSound",
            "-- https://freesound.org/s/456966/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Fart",
        text: [
            "FART.aif by Manicciola",
            "-- https://freesound.org/s/121783/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Fart 2",
        text: [
            "Fart sound.wav by aditwayer",
            "-- https://freesound.org/s/520671/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Glass shattering",
        text: [
            "Glass shattering by Joseph Sardin",
            "-- https://bigsoundbank.com/glass-burst-s0148.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Heartbeat",
        text: [
            "Heartbeat by Joseph Sardin",
            "-- https://bigsoundbank.com/heart-beat-s0218.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Level up",
        text: [
            "320655__rhodesmas__level-up-01.mp3 by shinephoenixstormcrow",
            "-- https://freesound.org/s/337049/",
            "-- License: Attribution 3.0",
        ]
    ),
    Attribution(
        name: "Notification",
        text: [
            "Message Notification 4 by AnthonyRox",
            "-- https://freesound.org/s/740423/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Notification 2",
        text: [
            "notification2-freesound.wav by Thoribass",
            "-- https://freesound.org/s/254819/",
            "-- License: Attribution 4.0",
        ]
    ),
    Attribution(
        name: "Nya",
        text: [
            "Nya.wav by Mike_bes",
            "-- https://freesound.org/s/336012/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Perfect fart",
        text: [
            "perfect-fart.mp3 by TV_LING",
            "-- https://freesound.org/s/523467/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Referee whistle",
        text: [
            "Referee whistle blow, gymnasium.wav by SpliceSound",
            "-- https://freesound.org/s/218318/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Rimshot",
        text: [
            "Rimshot (ba dum tss) #1 by Joseph Sardin",
            "-- https://bigsoundbank.com/battery-joke-s0433.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Rooster",
        text: [
            "Crowing rooster by Joseph Sardin",
            "-- https://bigsoundbank.com/song-of-rooster-s0283.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Sad trombone",
        text: [
            "horn_fail_wahwah_1.wav by TaranP",
            "-- https://freesound.org/s/362206/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "SFX magic",
        text: [
            "SFX Magic by renatalmar",
            "-- https://freesound.org/s/264981/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Sheep",
        text: [
            "Sheep #1 by Joseph Sardin",
            "-- https://bigsoundbank.com/sheep-1-s2343.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Silence",
        text: [
            "C0000_silence5sec.mp3 by thanvannispen",
            "-- https://freesound.org/s/107061/",
            "-- License: Attribution 4.0",
        ]
    ),
    Attribution(
        name: "Splash",
        text: [
            "Splash, Big #1 by Joseph Sardin",
            "-- https://bigsoundbank.com/splash-big-1-s1519.html",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Tada",
        text: [
            "TaDa!.wav by jimhancock",
            "-- https://freesound.org/s/376318/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Whoosh",
        text: [
            "Whoosh by qubodup",
            "-- https://freesound.org/s/60013/",
            "-- License: Creative Commons 0",
        ]
    ),
    Attribution(
        name: "Wolf whistle",
        text: [
            "Wolf whistle by Joseph Sardin",
            "-- https://bigsoundbank.com/whistling-dredge-s1172.html",
            "-- License: Creative Commons 0",
        ]
    ),
]

private let imageAttributions: [Attribution] = [
    Attribution(
        name: "-100",
        text: [
            "Credit Richie Velasquez ",
            "https://www.deladeso.com/",
        ]
    ),
]

private struct AboutAttributionsSoundsSettingsView: View {
    var body: some View {
        ScrollView {
            HStack {
                LazyVStack(alignment: .leading) {
                    ForEach(soundAttributions, id: \.name) { attribution in
                        Text(attribution.name)
                            .font(.title2)
                            .padding(.top)
                        VStack(alignment: .leading) {
                            ForEach(attribution.text, id: \.self) { line in
                                Text(line)
                            }
                        }
                        .padding([.top, .leading], 5)
                    }
                    Spacer()
                }
                .padding()
                Spacer()
            }
        }
        .navigationTitle("Sounds")
    }
}

private struct AboutAttributionsImagesSettingsView: View {
    var body: some View {
        ScrollView {
            HStack {
                LazyVStack(alignment: .leading) {
                    ForEach(imageAttributions, id: \.name) { attribution in
                        Text(attribution.name)
                            .font(.title2)
                            .padding(.top)
                        VStack(alignment: .leading) {
                            ForEach(attribution.text, id: \.self) { line in
                                Text(line)
                            }
                        }
                        .padding([.top, .leading], 5)
                    }
                    Spacer()
                }
                .padding()
                Spacer()
            }
        }
        .navigationTitle("Images")
    }
}

struct AboutAttributionsSettingsView: View {
    var body: some View {
        Form {
            NavigationLink {
                AboutAttributionsSoundsSettingsView()
            } label: {
                Text("Sounds")
            }
            NavigationLink {
                AboutAttributionsImagesSettingsView()
            } label: {
                Text("Images")
            }
        }
        .navigationTitle("Attributions")
    }
}
