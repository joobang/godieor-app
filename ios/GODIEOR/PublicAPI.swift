import Foundation

// Matches the pinned backend contract in docs/api/contract-reference.json. Date-only values remain civil-date strings.
struct CatalogOptions: Decodable {
    struct QueryDefaults: Decodable {
        let country: String
        let timeZone: String
    }
    let contractVersion: String
    let categories: [String]
    let services: [String]
    let devices: [String]
    let countries: [String]
    let timeZones: [String]
    let queryDefaults: QueryDefaults
}

struct PublicFilters {
    let categories: [String]
    let services: [String]
    let devices: [String]
    let country: String
    let timeZone: String

    var query: [URLQueryItem] {
        [
            .init(name: "country", value: country),
            .init(name: "timeZone", value: timeZone),
            .init(name: "categories", value: categories.joined(separator: ",")),
            .init(name: "services", value: services.joined(separator: ",")),
            .init(name: "devices", value: devices.joined(separator: ","))
        ]
    }
}

struct ReleaseEvent: Decodable, Identifiable {
    let id: String
    let kind: String
    let ottCategory: String?
    let title: String
    let contentId: String?
    let status: String
    let time: ReleaseTime
    let releaseMarket: String?
    let venueCountry: String?
    let services: [String]
    let devices: [String]
    let dataOrigin: String
    let updatedAt: String

    var categoryTitle: String {
        switch kind {
        case "theatrical_release": "영화"
        case "ott_season_premiere":
            switch ottCategory {
            case "movie": "OTT · 영화"
            case "original_series": "OTT · 오리지널 시리즈"
            case "variety": "OTT · 예능"
            case "documentary": "OTT · 다큐"
            case "animation": "OTT · 애니"
            case "other": "OTT · 기타"
            default: "OTT · 시리즈"
            }
        case "game_release": "게임"
        case "epl_match": "EPL"
        default: kind
        }
    }

    var statusTitle: String {
        switch status {
        case "scheduled": "예정"
        case "postponed": "연기"
        case "cancelled": "취소"
        default: status
        }
    }
}

struct ReleaseTime: Decodable, Hashable {
    let type: String
    let date: String?
    let instantUtc: String?
    let displayDate: String?
    let displayTime: String?
    let announcedYear: Int?
    let announcedPeriod: String?

    var civilDate: String? {
        type == "date_only" ? date : displayDate
    }

    var description: String {
        switch type {
        case "date_only": date.map { "\($0) · 날짜만 확인" } ?? "날짜 확인 필요"
        case "instant": [displayDate, displayTime].compactMap { $0 }.joined(separator: " ")
        default: [announcedYear.map(String.init), announcedPeriod].compactMap { $0 }.joined(separator: " ").isEmpty ? "미정" : [announcedYear.map(String.init), announcedPeriod].compactMap { $0 }.joined(separator: " ")
        }
    }
}

enum GamePlatform {
    static let supported = ["playstation", "xbox", "switch", "ios", "android"]
}

/// Platform variants retain their IDs and can be opened individually.
struct ReleaseCard: Identifiable {
    private struct GameKey: Hashable {
        let contentId: String
        let time: ReleaseTime
        let status: String
        let origin: String
    }

    private struct OTTKey: Hashable {
        let contentId: String
        let category: String?
        let time: ReleaseTime
        let status: String
        let origin: String
        let market: String?
        let venueCountry: String?
    }

    private enum GroupKey: Hashable {
        case game(GameKey)
        case ott(OTTKey)
    }

    private static let serviceOrder = ["netflix", "disney_plus", "tving", "coupang_play"]

    private(set) var variants: [ReleaseEvent]
    var event: ReleaseEvent { variants[0] }
    var id: String { event.id }
    var devices: [String] {
        let available = Set(variants.flatMap(\.devices))
        return GamePlatform.supported.filter(available.contains)
    }
    var services: [String] {
        let available = Set(variants.flatMap(\.services))
        let known = Self.serviceOrder.filter(available.contains)
        return known + available.subtracting(Self.serviceOrder).sorted()
    }
    var markets: Set<String> { Set(variants.compactMap(\.releaseMarket)) }
    var commonMarket: String? { markets.count == 1 ? markets.first : nil }

    static func individual(_ event: ReleaseEvent) -> Self {
        Self(variants: [event])
    }

    static func group(_ events: [ReleaseEvent]) -> [Self] {
        var cards: [Self] = []
        var indices: [GroupKey: Int] = [:]
        for event in events {
            let key: GroupKey
            if event.kind == "game_release" {
                guard event.devices.contains(where: GamePlatform.supported.contains) else { continue }
                guard let contentId = event.contentId, event.time.type != "unknown" else {
                    cards.append(individual(event))
                    continue
                }
                key = .game(GameKey(contentId: contentId, time: event.time,
                                    status: event.status, origin: event.dataOrigin))
            } else if event.kind == "ott_season_premiere" {
                guard !event.services.isEmpty,
                      let contentId = event.contentId,
                      event.time.type != "unknown" else {
                    cards.append(individual(event))
                    continue
                }
                key = .ott(OTTKey(contentId: contentId, category: event.ottCategory,
                                  time: event.time, status: event.status, origin: event.dataOrigin,
                                  market: event.releaseMarket, venueCountry: event.venueCountry))
            } else {
                cards.append(individual(event))
                continue
            }
            if let index = indices[key] {
                cards[index].variants.append(event)
            } else {
                indices[key] = cards.count
                cards.append(individual(event))
            }
        }
        return cards
    }
}

struct ReleaseDay: Decodable, Identifiable {
    let date: String
    let total: Int
    let previews: [ReleaseEvent]
    var id: String { date }
}

struct ReleaseCalendar: Decodable {
    let month: String
    let catalogRevision: String
    let days: [ReleaseDay]
    let freshness: [SourceFreshness]
}

struct SourceFreshness: Decodable {
    let providerKey: String
    let coverage: String
    let lastAttemptStatus: String
    let lastSuccessfulAt: String?
    let dataOrigin: String
}

struct ReleasePage: Decodable {
    let catalogRevision: String
    let items: [ReleaseEvent]
    let nextCursor: String?
    let freshness: [SourceFreshness]
}

struct ReleaseDetail: Decodable {
    struct Source: Decodable {
        let providerKey: String
        let url: String
        let observedAt: String
    }
    let event: ReleaseEvent
    let sources: [Source]
    let previousTime: ReleaseTime?
}

struct CatalogContent: Decodable, Identifiable {
    let id: String
    let title: String
    let posterUrl: String?
    let synopsis: String?
}

enum PublicAPIError: LocalizedError {
    case invalidURL
    case unsupportedContract(String)
    case status(Int)
    case catalogChanged
    case tooManyPages

    var errorDescription: String? {
        switch self {
        case .invalidURL: "API 주소를 확인해 주세요."
        case .unsupportedContract(let version): "지원하지 않는 API 계약 버전(\(version))이에요."
        case .status(let code): "서버 요청 실패 (HTTP \(code)). 연결 및 서버 상태를 확인해 주세요."
        case .catalogChanged: "일정이 변경되어 새로 불러와야 해요."
        case .tooManyPages: "목록 페이지가 반복되어 조회를 중단했어요."
        }
    }
}

enum APIEndpointConfiguration {
    // Both clients use the same HTTPS configuration. Loopback HTTP is only
    // available to public browsing in Simulator, never account credentials.
    static func resolve(environment: [String: String], bundleValue: String?, allowSimulatorLoopback: Bool) -> URL? {
        let override = environment["GODIEOR_API_BASE_URL"]
        let raw = override ?? bundleValue
        let missing = raw == nil || (override == nil && (raw?.contains("YOUR_") == true || raw?.hasPrefix("$(") == true))
        if missing {
            return allowSimulatorLoopback ? URL(string: "http://localhost:3000/v1") : nil
        }
        guard let raw, !raw.isEmpty, raw == raw.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.contains("YOUR_"), !raw.contains("$("),
              let components = URLComponents(string: raw), let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil,
              let url = components.url else { return nil }
        if components.scheme?.lowercased() == "https" { return url }
        if allowSimulatorLoopback && components.scheme?.lowercased() == "http" && ["localhost", "127.0.0.1", "[::1]", "::1"].contains(host.lowercased()) { return url }
        return nil
    }

    static func current(allowSimulatorLoopback: Bool = false) -> URL? {
        resolve(environment: ProcessInfo.processInfo.environment,
                bundleValue: Bundle.main.object(forInfoDictionaryKey: "GODIEORAPIBaseURL") as? String,
                allowSimulatorLoopback: allowSimulatorLoopback)
    }

    static var publicURL: URL? {
        #if targetEnvironment(simulator)
        current(allowSimulatorLoopback: true)
        #else
        current()
        #endif
    }
}

struct PublicAPI {
    // Shared environment/bundle HTTPS setting; only Simulator public browsing permits loopback HTTP.
    private let baseURL: URL?
    private let session: URLSession

    init(baseURL: URL? = nil, session: URLSession = .shared) {
        self.baseURL = baseURL ?? APIEndpointConfiguration.publicURL
        self.session = session
    }

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        guard let baseURL, var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false) else {
            throw PublicAPIError.invalidURL
        }
        components.queryItems = query.isEmpty ? nil : query
        guard let url = components.url else { throw PublicAPIError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 10
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw PublicAPIError.status(0) }
        if http.statusCode == 409 { throw PublicAPIError.catalogChanged }
        guard (200..<300).contains(http.statusCode) else { throw PublicAPIError.status(http.statusCode) }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func options() async throws -> CatalogOptions {
        let options: CatalogOptions = try await get("catalog/options")
        guard options.contractVersion == "0.1.0-draft.5" else {
            throw PublicAPIError.unsupportedContract(options.contractVersion)
        }
        return options
    }

    func calendar(month: String, filters: PublicFilters) async throws -> ReleaseCalendar {
        try await get("calendar", query: [.init(name: "month", value: month)] + filters.query)
    }

    func events(date: String, filters: PublicFilters, revision: String) async throws -> [ReleaseEvent] {
        try await events(from: date, to: CalendarDay.next(date), filters: filters, revision: revision)
    }

    func events(from: String, to: String, filters: PublicFilters, revision: String? = nil) async throws -> [ReleaseEvent] {
        let baseQuery: [URLQueryItem] = [
            .init(name: "schedule", value: "dated"),
            .init(name: "from", value: from),
            .init(name: "to", value: to),
            .init(name: "limit", value: "100")
        ] + filters.query
        var items: [ReleaseEvent] = []
        var pinnedRevision = revision
        var nextCursor: String?
        var seen = Set<String>()
        while true {
            var query = baseQuery
            if let pinnedRevision { query.append(.init(name: "catalogRevision", value: pinnedRevision)) }
            if let nextCursor { query.append(.init(name: "cursor", value: nextCursor)) }
            let page: ReleasePage = try await get("events", query: query)
            if let pinnedRevision, page.catalogRevision != pinnedRevision { throw PublicAPIError.catalogChanged }
            pinnedRevision = page.catalogRevision
            items.append(contentsOf: page.items)
            guard let cursor = page.nextCursor else { return items }
            guard seen.insert(cursor).inserted else { throw PublicAPIError.tooManyPages }
            nextCursor = cursor
        }
    }

    func detail(id: String, filters: PublicFilters) async throws -> ReleaseDetail {
        try await get("events/\(id)", query: [
            .init(name: "timeZone", value: filters.timeZone)
        ])
    }

    func content(id: String) async throws -> CatalogContent {
        try await get("contents/\(id)")
    }
}

struct PosterFeedWindow {
    let yesterday: String
    let today: String
    let tomorrow: String

    init(today: String) {
        self.today = today
        yesterday = CalendarDay.offset(today, by: -1)
        tomorrow = CalendarDay.next(today)
    }

    var exclusiveEnd: String { CalendarDay.next(tomorrow) }
    var chronologicalDates: [String] { [yesterday, today, tomorrow] }

    func label(for date: String) -> String? {
        switch date {
        case yesterday: "어제"
        case today: "오늘"
        case tomorrow: "내일"
        default: nil
        }
    }

    func cards(from events: [ReleaseEvent]) -> [ReleaseCard] {
        let byDate = Dictionary(grouping: events) { $0.time.civilDate ?? "" }
        return ReleaseCard.group([today, tomorrow, yesterday].flatMap { byDate[$0] ?? [] })
    }
}

enum CalendarDay {
    static var iso: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    static func next(_ day: String) -> String { offset(day, by: 1) }

    static func offset(_ day: String, by days: Int) -> String {
        let components = day.split(separator: "-").compactMap { Int($0) }
        guard components.count == 3,
              let date = iso.date(from: DateComponents(year: components[0], month: components[1], day: components[2])),
              let next = iso.date(byAdding: .day, value: days, to: date) else { return day }
        let result = iso.dateComponents([.year, .month, .day], from: next)
        return String(format: "%04d-%02d-%02d", result.year!, result.month!, result.day!)
    }
}
