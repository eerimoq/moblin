import Foundation

struct ChatterinoOptions: Codable, Equatable {
    var enabled = false
    var badges = true
    var paints = true
    var effects = true
    var animations = true
}

struct ChatterinoPaint: Decodable, Equatable {
    struct Stop: Decodable, Equatable {
        let position: CGFloat
        let color: String

        init(from decoder: Decoder) throws {
            var values = try decoder.unkeyedContainer()
            position = try values.decode(CGFloat.self)
            color = try values.decode(String.self)
        }
    }

    struct Shadow: Decodable, Equatable {
        let x: CGFloat
        let y: CGFloat
        let blur: CGFloat
        let color: String

        init(from decoder: Decoder) throws {
            var values = try decoder.unkeyedContainer()
            x = try values.decode(CGFloat.self)
            y = try values.decode(CGFloat.self)
            blur = try values.decode(CGFloat.self)
            color = try values.decode(String.self)
        }
    }

    struct Animation: Decodable, Equatable {
        let kind: String
        let speed: Double?
    }

    let type: String
    let angle: CGFloat?
    let stops: [Stop]?
    let tiles: Int?
    let img: URL?
    let fit: String?
    let shadows: [Shadow]?
    let animation: Animation?
    let movingImage: Bool

    enum CodingKeys: String, CodingKey {
        case type, angle, stops, tiles, img, fit, shadows, anim
        case legacyRepeat = "repeat"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decode(String.self, forKey: .type)
        angle = try? c.decode(CGFloat.self, forKey: .angle)
        stops = try? c.decode([Stop].self, forKey: .stops)
        tiles = (try? c.decode(Int.self, forKey: .tiles)) ?? ((try? c.decode(
            Bool.self,
            forKey: .legacyRepeat
        )) == true ? 3 : 1)
        img = try? c.decode(URL.self, forKey: .img)
        fit = try? c.decode(String.self, forKey: .fit)
        shadows = try? c.decode([Shadow].self, forKey: .shadows)
        animation = try? c.decode(Animation.self, forKey: .anim)
        movingImage = (try? c.decode(Int.self, forKey: .anim)) == 1
    }
}

enum ChatterinoEffect: String, Codable {
    case spin, rainbow, hyper, jam, bounce, slide, arrive, leave, shake, cursed
    case growX = "grow_x"
    case flipX = "flip_x"
    case flipY = "flip_y"
}

struct ChatterinoRule: Decodable {
    let code: String
    let provider: String
    let position: String
    let applies_to: String
    let case_sensitive: Bool?
    let requires: String?
    let effect: String
}

struct ChatterinoAppearance {
    var badge: URL?
    var paint: ChatterinoPaint?
    var animations = false
    var segments: [ChatPostSegment]?
}

@MainActor
final class ChatterinoPlus {
    private struct User: Decodable {
        let id: String
        let login: String
        let badge: Bool
        let badge_id: String?
        let paint: Int?
    }

    private struct Paint: Decodable {
        let id: Int?
        let spec: ChatterinoPaint?
    }

    private struct Badge: Decodable {
        let urls: [String: URL]
    }

    private struct Catalog: Decodable {
        let set: [String: Badge]
    }

    private struct CatalogResponse: Decodable {
        let badges: [String: Badge]
    }

    private struct Change: Decodable {
        let login: String
        let user: User?
        let paint: Paint?
    }

    private struct Roster: Decodable {
        let version: String
        let since: String?
        let bs: String?
        let users: [User]?
        let paints: [String: Paint]?
        let badges: Catalog?
        let changes: [Change]?
    }

    private struct Effects: Decodable {
        let effects: [ChatterinoRule]
    }

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    private var users: [String: User] = [:]
    private var paints: [String: Paint] = [:]
    private var badges: [String: Badge] = [:]
    private var rules: [String: ChatterinoEffect] = [:]
    private var version: String?
    private var badgeStamp: String?
    private var task: Task<Void, Never>?
    private var nextRefresh = ContinuousClock.now
    private var lastEffectsFetch = Date.distantPast

    func configure(active: Bool, updated: @escaping @MainActor () -> Void) {
        guard active else {
            task?.cancel()
            task = nil
            return
        }
        guard task == nil else { return }
        task = Task {
            while !Task.isCancelled {
                do {
                    try await Task.sleep(until: nextRefresh, clock: .continuous)
                    try Task.checkCancellation()
                    nextRefresh = .now.advanced(by: .seconds(60))
                    try await refresh(updated: updated)
                } catch {
                    if !Task.isCancelled {
                        logger.debug("Chatterino+: \(error.localizedDescription)")
                    }
                }
            }
        }
    }

    func refresh(updated: () -> Void) async throws {
        var roster: Roster = try await fetch("plus/roster", since: version)
        if roster.users == nil, roster.since != version {
            roster = try await fetch("plus/roster")
        }
        let changed = version != roster.version || roster.users != nil
        if let all = roster.users {
            users.removeAll()
            for user in all {
                users[user.login.lowercased()] = user
            }
            paints = roster.paints ?? [:]
            badges = roster.badges?.set ?? [:]
            badgeStamp = roster.bs
        } else {
            for change in roster.changes ?? [] {
                users[change.login.lowercased()] = change.user
                if let paint = change.paint, let id = paint.id {
                    paints[String(id)] = paint
                }
            }
        }
        version = roster.version
        if changed {
            updated()
        }
        let catalogChanged = roster.bs != nil && roster.bs != badgeStamp
        if catalogChanged || users.values
            .contains(where: { $0.badge && badges[$0.badge_id ?? "m1"] == nil })
        {
            let catalog: CatalogResponse = try await fetch("plus/badges")
            badges = catalog.badges
            badgeStamp = roster.bs ?? badgeStamp
            updated()
        }
        if Date().timeIntervalSince(lastEffectsFetch) >= 3600 {
            let effects: Effects = try await fetch("effects")
            rules.removeAll()
            for rule in effects.effects
                where rule.provider == "plus" && rule.position == "before" && rule
                .applies_to == "third_party" && rule.requires == "plus_subscriber"
            {
                rules[rule.code.lowercased()] = ChatterinoEffect(rawValue: rule.effect)
            }
            lastEffectsFetch = Date()
            updated()
        }
    }

    private func fetch<T: Decodable>(_ path: String, since: String? = nil) async throws -> T {
        var url = URL(string: "https://chat.eblo.id/api/v1/")!.appending(path: path)
        if let since {
            url.append(queryItems: [URLQueryItem(name: "since", value: since)])
        }
        let (data, response) = try await session.data(from: url)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            if let http = response as? HTTPURLResponse,
               let delay = http.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
            {
                nextRefresh = .now.advanced(by: .seconds(max(60, delay)))
            }
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func appearance(post: ChatPost, options: ChatterinoOptions?) -> ChatterinoAppearance? {
        guard post.platform == .twitch, let options, options.enabled,
              let login = post.user?.lowercased(), let user = users[login],
              post.userId == nil || post.userId == user.id else { return nil }
        var result = ChatterinoAppearance()
        result.animations = options.animations
        if options.badges, user.badge {
            result.badge = (badges[user.badge_id ?? "m1"] ?? badges["m1"])?.urls["2x"]
        }
        if options.paints, let id = user.paint {
            result.paint = paints[String(id)]?.spec
        }
        if options.effects {
            result.segments = Self.apply(rules: rules, to: post.segments)
        }
        return result
    }

    static func apply(rules: [String: ChatterinoEffect],
                      to segments: [ChatPostSegment]) -> [ChatPostSegment]
    {
        var result: [ChatPostSegment] = []
        var pending: [ChatterinoEffect] = []
        for var segment in segments {
            if let text = segment.text,
               let rule = rules[text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()],
               segment.url == nil
            {
                pending.append(rule)
            } else {
                if segment.thirdPartyEmote == true, !pending.isEmpty {
                    result.removeLast(pending.count)
                    var combined: [ChatterinoEffect] = []
                    for effect in pending where !combined.contains(effect) {
                        if [.spin, .flipX, .flipY].contains(effect) {
                            combined.removeAll { [.spin, .flipX, .flipY].contains($0) }
                        }
                        combined.append(effect)
                    }
                    segment.chatterinoEffects = combined
                }
                pending.removeAll(keepingCapacity: true)
            }
            result.append(segment)
        }
        return result
    }
}
