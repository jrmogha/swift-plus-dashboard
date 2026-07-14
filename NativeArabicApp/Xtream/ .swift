import Foundation

protocol XtreamServicing {
    func authenticate(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> XtreamAccountInfo
    func liveCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory]
    func liveStreams(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem]
    func vodCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory]
    func movies(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem]
    func movieDetails(movieID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> MediaItem
    func seriesCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory]
    func series(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem]
    func seriesDetails(seriesID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> SeriesDetails
    func epg(streamID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [EPGProgram]
    func loadCatalog(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> CatalogSnapshot
    func streamURL(for item: MediaItem, credentials: IPTVCredentials, store: StorePublicConfig) throws -> URL
}

enum XtreamError: LocalizedError, Equatable {
    case missingRuntimeHost
    case authenticationFailed
    case accountExpired
    case accountDisabled
    case emptyResponse
    case htmlResponse
    case invalidResponse
    case timeout
    case networkFailure
    case server(String)

    var errorDescription: String? {
        switch self {
        case .missingRuntimeHost:
            String(localized: "error.service_host_missing")
        case .authenticationFailed:
            String(localized: "error.account_authentication")
        case .accountExpired:
            String(localized: "error.account_expired")
        case .accountDisabled:
            String(localized: "error.account_disabled")
        case .emptyResponse:
            String(localized: "error.service_empty_response")
        case .htmlResponse:
            String(localized: "error.service_html_response")
        case .invalidResponse:
            String(localized: "error.service_malformed_response")
        case .timeout:
            String(localized: "error.service_timeout")
        case .networkFailure:
            String(localized: "error.network_failure")
        case .server(let message):
            Redactor.redact(message)
        }
    }
}

struct XtreamHTTPService: XtreamServicing {
    let session: URLSession
    private static let unresolvedPlaybackURL = URL(string: "https://placeholder.invalid/unresolved-playback")!

    init(session: URLSession = .shared) {
        self.session = session
    }

    func authenticate(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> XtreamAccountInfo {
        let response = try await playerAPI(XtreamAuthResponse.self, action: nil, credentials: credentials, store: store)
        guard let auth = response.userInfo.auth else {
            throw XtreamError.invalidResponse
        }
        guard auth == 1 else {
            throw XtreamError.authenticationFailed
        }
        let status = response.userInfo.status.trimmingCharacters(in: .whitespacesAndNewlines)
        if status.localizedCaseInsensitiveContains("expired") {
            throw XtreamError.accountExpired
        }
        if status.localizedCaseInsensitiveContains("disabled") || status.localizedCaseInsensitiveContains("banned") {
            throw XtreamError.accountDisabled
        }
        guard status.isEmpty || status.localizedCaseInsensitiveContains("active") else {
            throw XtreamError.authenticationFailed
        }
        return response.userInfo.accountInfo(username: credentials.username)
    }

    func liveCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        let categories = try await playerAPI([XtreamCategoryDTO].self, action: "get_live_categories", credentials: credentials, store: store)
        return Self.normalizedCategories(categories.compactMap { $0.mediaCategory(kind: .live) })
    }

    func liveStreams(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        let categories = try await liveCategories(credentials: credentials, store: store)
        let categoryNames = Self.categoryNameMap(categories)
        let streams = try await playerAPI([XtreamLiveStreamDTO].self, action: "get_live_streams", credentials: credentials, store: store)
        let forbiddenCategoryNames = Array(categoryNames.values)
        var items = Self.normalizedLiveItems(
            streams.compactMap {
                $0.mediaItem(
                    categoryName: categoryNames[$0.categoryID ?? ""] ?? String(localized: "live.title"),
                    forbiddenCategoryNames: forbiddenCategoryNames,
                    baseURL: Self.unresolvedPlaybackURL
                )
            }
        )
        try await attachEPG(to: &items, credentials: credentials, store: store)
        return items
    }

    func vodCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        let categories = try await playerAPI([XtreamCategoryDTO].self, action: "get_vod_categories", credentials: credentials, store: store)
        return Self.normalizedCategories(categories.compactMap { $0.mediaCategory(kind: .movie) })
    }

    func movies(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        let categories = try await vodCategories(credentials: credentials, store: store)
        let categoryNames = Self.categoryNameMap(categories)
        let streams = try await playerAPI([XtreamMovieDTO].self, action: "get_vod_streams", credentials: credentials, store: store)
        let forbiddenCategoryNames = Array(categoryNames.values)
        return try Self.normalizedItems(streams.compactMap { dto in
            dto.mediaItem(
                categoryName: categoryNames[dto.categoryID ?? ""] ?? String(localized: "movies.title"),
                forbiddenCategoryNames: forbiddenCategoryNames,
                baseURL: Self.unresolvedPlaybackURL
            )
        }).map { item in
            var item = item
            item.playbackURL = try streamURL(for: item, credentials: credentials, store: store)
            return item
        }
    }

    func movieDetails(movieID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> MediaItem {
        let response = try await playerAPI(
            XtreamMovieInfoResponse.self,
            action: "get_vod_info",
            extraQueryItems: [URLQueryItem(name: "vod_id", value: movieID)],
            credentials: credentials,
            store: store
        )
        var item = response.resolvedInfo.mediaItem(movieID: movieID, baseURL: Self.unresolvedPlaybackURL)
        item.playbackURL = try streamURL(for: item, credentials: credentials, store: store)
        return item
    }

    func seriesCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        let categories = try await playerAPI([XtreamCategoryDTO].self, action: "get_series_categories", credentials: credentials, store: store)
        return Self.normalizedCategories(categories.compactMap { $0.mediaCategory(kind: .series) })
    }

    func series(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        let categories = try await seriesCategories(credentials: credentials, store: store)
        let categoryNames = Self.categoryNameMap(categories)
        let streams = try await playerAPI([XtreamSeriesDTO].self, action: "get_series", credentials: credentials, store: store)
        let forbiddenCategoryNames = Array(categoryNames.values)
        return Self.normalizedItems(
            streams.compactMap {
                $0.mediaItem(
                    categoryName: categoryNames[$0.categoryID ?? ""] ?? String(localized: "series.title"),
                    forbiddenCategoryNames: forbiddenCategoryNames,
                    baseURL: Self.unresolvedPlaybackURL
                )
            }
        )
    }

    func seriesDetails(seriesID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> SeriesDetails {
        let response = try await playerAPI(
            XtreamSeriesInfoResponse.self,
            action: "get_series_info",
            extraQueryItems: [URLQueryItem(name: "series_id", value: seriesID)],
            credentials: credentials,
            store: store
        )

        let seasons = response.episodes.keys.sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }.map { key in
            let episodes = (response.episodes[key] ?? []).compactMap { dto -> Episode? in
                guard let episodeID = dto.id else { return nil }
                let container = dto.containerExtension ?? "mp4"
                let playbackURL = buildStreamURL(pathPrefix: "series", streamID: episodeID, extension: container, credentials: credentials, store: store) ?? MockCatalog.demoURL
                return dto.episode(playbackURL: playbackURL)
            }
            return Season(id: key, number: Int(key) ?? 0, title: "\(String(localized: "series.season")) \(key)", episodes: episodes)
        }

        return SeriesDetails(
            id: seriesID,
            title: response.resolvedInfo.name ?? String(localized: "series.title"),
            plot: response.resolvedInfo.plot,
            artworkURL: firstArtworkURL([response.resolvedInfo.cover, response.resolvedInfo.backdropPath]),
            seasons: seasons
        )
    }

    func epg(streamID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [EPGProgram] {
        let response = try await playerAPI(
            XtreamEPGResponse.self,
            action: "get_short_epg",
            extraQueryItems: [URLQueryItem(name: "stream_id", value: streamID), URLQueryItem(name: "limit", value: "4")],
            credentials: credentials,
            store: store
        )
        return response.epgListings.compactMap(\.program)
    }

    func loadCatalog(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> CatalogSnapshot {
        async let rawLiveCategories = playerAPI([XtreamCategoryDTO].self, action: "get_live_categories", credentials: credentials, store: store)
        async let rawMovieCategories = playerAPI([XtreamCategoryDTO].self, action: "get_vod_categories", credentials: credentials, store: store)
        async let rawSeriesCategories = playerAPI([XtreamCategoryDTO].self, action: "get_series_categories", credentials: credentials, store: store)
        async let rawLiveStreams = playerAPI([XtreamLiveStreamDTO].self, action: "get_live_streams", credentials: credentials, store: store)
        async let rawMovies = playerAPI([XtreamMovieDTO].self, action: "get_vod_streams", credentials: credentials, store: store)
        async let rawSeries = playerAPI([XtreamSeriesDTO].self, action: "get_series", credentials: credentials, store: store)

        let liveCategoryDTOs = try await rawLiveCategories
        let movieCategoryDTOs = try await rawMovieCategories
        let seriesCategoryDTOs = try await rawSeriesCategories
        let liveStreamDTOs = try await rawLiveStreams
        let movieDTOs = try await rawMovies
        let seriesDTOs = try await rawSeries

        let liveCategories = Self.normalizedCategories(liveCategoryDTOs.compactMap { $0.mediaCategory(kind: .live) })
        let movieCategories = Self.normalizedCategories(movieCategoryDTOs.compactMap { $0.mediaCategory(kind: .movie) })
        let seriesCategories = Self.normalizedCategories(seriesCategoryDTOs.compactMap { $0.mediaCategory(kind: .series) })

        let liveCategoryNames = Self.categoryNameMap(liveCategories)
        let movieCategoryNames = Self.categoryNameMap(movieCategories)
        let seriesCategoryNames = Self.categoryNameMap(seriesCategories)

        let forbiddenLiveCategoryNames = Array(liveCategoryNames.values)
        let forbiddenMovieCategoryNames = Array(movieCategoryNames.values)
        let forbiddenSeriesCategoryNames = Array(seriesCategoryNames.values)

        var liveItems = Self.normalizedLiveItems(liveStreamDTOs.compactMap {
            $0.mediaItem(
                categoryName: liveCategoryNames[$0.categoryID ?? ""] ?? String(localized: "live.title"),
                forbiddenCategoryNames: forbiddenLiveCategoryNames,
                baseURL: Self.unresolvedPlaybackURL
            )
        })
        let movieItems = try Self.normalizedItems(movieDTOs.compactMap {
            $0.mediaItem(
                categoryName: movieCategoryNames[$0.categoryID ?? ""] ?? String(localized: "movies.title"),
                forbiddenCategoryNames: forbiddenMovieCategoryNames,
                baseURL: Self.unresolvedPlaybackURL
            )
        }).map { item in
            var item = item
            item.playbackURL = try streamURL(for: item, credentials: credentials, store: store)
            return item
        }
        let seriesItems = Self.normalizedItems(seriesDTOs.compactMap {
            $0.mediaItem(
                categoryName: seriesCategoryNames[$0.categoryID ?? ""] ?? String(localized: "series.title"),
                forbiddenCategoryNames: forbiddenSeriesCategoryNames,
                baseURL: Self.unresolvedPlaybackURL
            )
        })
        Self.debugLogCollectionNameDiagnostics(stage: "catalogSnapshot", items: liveItems + movieItems + seriesItems)
        Self.debugAssertRealCatalogNames(movies: movieItems, series: seriesItems)
        let hero = movieItems.first ?? liveItems.first ?? seriesItems.first
        guard let hero else {
            Self.debugLogCatalogSource("real_empty")
            throw XtreamError.emptyResponse
        }

        try await attachEPG(to: &liveItems, credentials: credentials, store: store)
        Self.debugLogLiveCatalogNormalization(rawCategories: liveCategoryDTOs, normalizedCategories: liveCategories, rawStreams: liveStreamDTOs, normalizedStreams: liveItems)
        Self.debugLogCatalogSource("real")
        return CatalogSnapshot(
            hero: hero,
            liveCategories: liveCategories,
            movieCategories: movieCategories,
            seriesCategories: seriesCategories,
            live: liveItems,
            movies: movieItems,
            series: seriesItems,
            favorites: [],
            recentlyWatchedLive: [],
            watchHistory: [],
            continueWatching: []
        )
    }

    func streamURL(for item: MediaItem, credentials: IPTVCredentials, store: StorePublicConfig) throws -> URL {
        switch item.kind {
        case .live:
            guard let url = buildStreamURL(pathPrefix: "live", streamID: item.id, extension: item.containerExtension ?? "ts", credentials: credentials, store: store) else {
                throw XtreamError.missingRuntimeHost
            }
            return url
        case .movie:
            guard let url = buildStreamURL(pathPrefix: "movie", streamID: item.id, extension: item.containerExtension ?? "mp4", credentials: credentials, store: store) else {
                throw XtreamError.missingRuntimeHost
            }
            return url
        case .series, .episode:
            guard let url = buildStreamURL(pathPrefix: "series", streamID: item.id, extension: item.containerExtension ?? "mp4", credentials: credentials, store: store) else {
                throw XtreamError.missingRuntimeHost
            }
            return url
        }
    }

    private func playerAPI<T: Decodable>(
        _ type: T.Type,
        action: String?,
        extraQueryItems: [URLQueryItem] = [],
        credentials: IPTVCredentials,
        store: StorePublicConfig
    ) async throws -> T {
        guard let baseURL = store.xtreamBaseURL, !baseURL.isPlaceholderServiceHost else {
            throw XtreamError.missingRuntimeHost
        }

        var components = URLComponents(url: baseURL.appending(path: "player_api.php"), resolvingAgainstBaseURL: false)
        var queryItems = [
            URLQueryItem(name: "username", value: credentials.username),
            URLQueryItem(name: "password", value: credentials.password)
        ]
        if let action {
            queryItems.append(URLQueryItem(name: "action", value: action))
        }
        queryItems.append(contentsOf: extraQueryItems)
        components?.queryItems = queryItems

        guard let url = components?.url else {
            throw XtreamError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                Self.debugLogHTTPDiagnostics(data: data, response: response, requestURL: url, category: "non_http_response")
                throw XtreamError.invalidResponse
            }
            Self.debugLogHTTPDiagnostics(data: data, response: http, requestURL: url, category: "received")
            guard 200..<300 ~= http.statusCode else {
                throw XtreamError.server("Xtream HTTP \(http.statusCode)")
            }
            guard !data.isEmpty else {
                Self.debugLogHTTPDiagnostics(data: data, response: http, requestURL: url, category: "empty_response")
                throw XtreamError.emptyResponse
            }
            if Self.looksLikeHTML(data: data, response: http) {
                Self.debugLogHTTPDiagnostics(data: data, response: http, requestURL: url, category: "html_response")
                throw XtreamError.htmlResponse
            }
            Self.debugLogEndpointSample(action: action, data: data)
            Self.debugLogRawEndpointSamples(action: action, data: data)
            return try JSONDecoder.xtream.decode(T.self, from: data)
        } catch let error as XtreamError {
            throw error
        } catch let error as DecodingError {
            _ = error
            Self.debugLogDecodeFailure(category: "json_decode_failed")
            throw XtreamError.invalidResponse
        } catch let error as URLError {
            switch error.code {
            case .timedOut:
                Self.debugLogTransportFailure(code: error.errorCode, category: "timeout")
                throw XtreamError.timeout
            case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .secureConnectionFailed, .appTransportSecurityRequiresSecureConnection:
                Self.debugLogTransportFailure(code: error.errorCode, category: "network_failure")
                throw XtreamError.networkFailure
            default:
                Self.debugLogTransportFailure(code: error.errorCode, category: "service_unavailable")
                throw XtreamError.server("service_unavailable")
            }
        } catch {
            throw XtreamError.server("service_unavailable")
        }
    }

    #if DEBUG
    private static var loggedEndpointSampleActions = Set<String>()
    private static var loggedRawEndpointSampleActions = Set<String>()
    private static var loggedMappingTraceKinds = Set<String>()

    private static func debugLogHTTPDiagnostics(data: Data, response: URLResponse, requestURL: URL, category: String) {
        let http = response as? HTTPURLResponse
        let finalURL = response.url
        let redirected = finalURL.map { sanitizedEndpointIdentity($0) != sanitizedEndpointIdentity(requestURL) } ?? false
        let contentType = http?.value(forHTTPHeaderField: "Content-Type") ?? "none"
        let jsonShape = jsonShape(data)
        let parseSucceeded = jsonShape != "invalid"
        let finalScheme = finalURL?.scheme ?? "none"
        let structure = jsonStructureSummary(data)
        print("XTREAM_DIAGNOSTIC category=\(category) status=\(http?.statusCode ?? -1) contentType=\(contentType) bytes=\(data.count) redirected=\(redirected) finalScheme=\(finalScheme) jsonParse=\(parseSucceeded) jsonType=\(jsonShape)\(structure)")
    }

    private static func debugLogDecodeFailure(category: String) {
        print("XTREAM_DIAGNOSTIC category=\(category)")
    }

    private static func debugLogTransportFailure(code: Int, category: String) {
        print("XTREAM_DIAGNOSTIC category=\(category) transportCode=\(code)")
    }

    private static func debugLogEndpointSample(action: String?, data: Data) {
        guard
            let action,
            ["get_live_streams", "get_vod_streams", "get_series", "get_vod_info", "get_series_info"].contains(action),
            loggedEndpointSampleActions.insert(action).inserted,
            let root = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        else { return }

        let object: [String: Any]?
        if let array = root as? [[String: Any]] {
            object = array.first
        } else if let dictionary = root as? [String: Any] {
            if let info = dictionary["info"] as? [String: Any] {
                object = info
            } else {
                object = dictionary
            }
        } else {
            object = nil
        }
        guard let object else { return }

        let keys = object.keys.sorted().joined(separator: ",")
        let types = object.keys.sorted().map { "\($0):\(typeName(for: object[$0] as Any))" }.joined(separator: ",")
        let expectedFields: [String]
        let artworkFields: [String]
        switch action {
        case "get_live_streams":
            expectedFields = ["stream_id", "name", "stream_icon", "category_id", "stream_type", "epg_channel_id", "direct_source"]
            artworkFields = ["stream_icon"]
        case "get_vod_streams":
            expectedFields = ["stream_id", "name", "stream_icon", "category_id", "container_extension", "rating", "plot", "release_date"]
            artworkFields = ["stream_icon", "movie_image", "cover", "cover_big"]
        case "get_series":
            expectedFields = ["series_id", "name", "cover", "category_id", "plot", "releaseDate", "backdrop_path"]
            artworkFields = ["cover", "backdrop_path"]
        case "get_vod_info":
            expectedFields = ["name", "movie_image", "cover_big", "plot", "releasedate", "container_extension", "duration_secs"]
            artworkFields = ["movie_image", "cover_big", "cover"]
        case "get_series_info":
            expectedFields = ["name", "cover", "plot", "backdrop_path"]
            artworkFields = ["cover", "backdrop_path"]
        default:
            expectedFields = []
            artworkFields = []
        }
        let present = expectedFields.map { "\($0)=\(object[$0] != nil)" }.joined(separator: ",")
        let artwork = artworkSummary(fields: artworkFields, object: object)
        let idDecoded = ["stream_id", "series_id", "id"].contains { field in
            guard let value = object[field], !(value is NSNull) else { return false }
            if let string = value as? String { return !string.trimmedCatalogValue.isEmpty }
            if value is NSNumber { return true }
            return false
        }
        print("XTREAM_DIAGNOSTIC category=endpoint_sample action=\(action) sampleKeys=[\(keys)] sampleTypes=[\(types)] expected=[\(present)] artworkPresent=\(artwork.present) artworkURLValid=\(artwork.valid) artworkScheme=\(artwork.scheme) artworkFieldUsed=\(artwork.field) idDecodable=\(idDecoded)")
    }

    private static func debugLogRawEndpointSamples(action: String?, data: Data) {
        guard
            let action,
            ["get_live_streams", "get_vod_streams", "get_series"].contains(action),
            loggedRawEndpointSampleActions.insert(action).inserted,
            let objects = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? [[String: Any]]
        else { return }

        let kind: MediaKind
        switch action {
        case "get_live_streams":
            kind = .live
        case "get_vod_streams":
            kind = .movie
        case "get_series":
            kind = .series
        default:
            return
        }

        for object in objects.prefix(5) {
            let streamID = sanitizedScalar(object["stream_id"] ?? object["series_id"] ?? object["id"])
            let categoryID = sanitizedScalar(object["category_id"])
            let keys = object.keys.sorted().joined(separator: ",")
            let titleValues = titleLikeFieldSummary(in: object)
            let artworkKeys = artworkFieldNames(in: object).joined(separator: ",")
            print("XTREAM_RAW_ITEM_DIAGNOSTIC kind=\(kind.rawValue) action=\(action) id=\(streamID) categoryID=\(categoryID) keys=[\(keys)] titleValues=[\(titleValues)] artworkKeys=[\(artworkKeys)]")
        }
    }

    private static func debugLogMappingTrace(
        kind: MediaKind,
        sourceID: String?,
        categoryID: String?,
        rawStringFields: [String: String],
        decodedTitleFields: [(String, String?)],
        categoryName: String,
        selectedTitleSource: String,
        selectedTitle: String,
        outputTitle: String
    ) {
        let key = kind.rawValue
        guard loggedMappingTraceKinds.insert(key).inserted else { return }
        let rawTitles = titleLikeFieldSummary(in: rawStringFields)
        let decoded = decodedTitleFields.map { "\($0.0)=\(sanitizedStringValue($0.1))" }.joined(separator: "|")
        print("XTREAM_TITLE_TRACE kind=\(kind.rawValue) id=\(sanitizedStringValue(sourceID)) categoryID=\(sanitizedStringValue(categoryID)) rawTitleValues=[\(rawTitles)] decodedTitleFields=[\(decoded)] categoryName=\(sanitizedStringValue(categoryName)) selectedSource=\(selectedTitleSource) selectedTitle=\(sanitizedStringValue(selectedTitle)) mediaItemTitle=\(sanitizedStringValue(outputTitle))")
    }

    private static func debugLogCategoryTitleViolation(kind: MediaKind, sourceID: String, categoryID: String, rawStringFields: [String: String]) {
        let rawTitles = titleLikeFieldSummary(in: rawStringFields)
        print("XTREAM_CATEGORY_TITLE_VIOLATION kind=\(kind.rawValue) id=\(sanitizedStringValue(sourceID)) categoryID=\(sanitizedStringValue(categoryID)) rawTitleValues=[\(rawTitles)]")
    }

    private static func titleLikeFieldSummary(in object: [String: Any]) -> String {
        object.keys.sorted().compactMap { key -> String? in
            let normalizedKey = key.lowercased()
            let isCandidate = normalizedKey.contains("name")
                || normalizedKey.contains("title")
                || normalizedKey == "category"
                || normalizedKey == "category_name"
            guard isCandidate else { return nil }
            return "\(key)=\(sanitizedScalar(object[key]))"
        }.joined(separator: "|")
    }

    private static func titleLikeFieldSummary(in object: [String: String]) -> String {
        object.keys.sorted().compactMap { key -> String? in
            let normalizedKey = key.lowercased()
            let isCandidate = normalizedKey.contains("name")
                || normalizedKey.contains("title")
                || normalizedKey == "category"
                || normalizedKey == "category_name"
            guard isCandidate else { return nil }
            return "\(key)=\(sanitizedStringValue(object[key]))"
        }.joined(separator: "|")
    }

    private static func artworkFieldNames(in object: [String: Any]) -> [String] {
        object.keys.sorted().filter { key in
            let normalizedKey = key.lowercased()
            return normalizedKey.contains("icon")
                || normalizedKey.contains("poster")
                || normalizedKey.contains("image")
                || normalizedKey.contains("cover")
                || normalizedKey.contains("backdrop")
                || normalizedKey.contains("logo")
        }
    }

    private static func sanitizedScalar(_ value: Any?) -> String {
        switch value {
        case let string as String:
            return sanitizedStringValue(string)
        case let number as NSNumber:
            return number.stringValue
        case .some(is NSNull), .none:
            return "nil"
        case .some:
            return "type:\(typeName(for: value as Any))"
        }
    }

    private static func sanitizedStringValue(_ value: String?) -> String {
        guard let value else { return "nil" }
        return Redactor.redact(value.normalizedCatalogDisplayName)
    }

    private static func artworkSummary(fields: [String], object: [String: Any]) -> (present: Bool, valid: Bool, scheme: String, field: String) {
        for field in fields {
            guard let value = object[field], !(value is NSNull) else { continue }
            let candidate: String?
            if let string = value as? String {
                candidate = string
            } else if let array = value as? [String] {
                candidate = array.first
            } else {
                candidate = nil
            }
            guard let candidate, !candidate.trimmedCatalogValue.isEmpty else { continue }
            let url = candidate.catalogArtworkURL
            return (true, url != nil, url?.scheme ?? "none", field)
        }
        return (false, false, "none", "none")
    }

    private static func sanitizedEndpointIdentity(_ url: URL) -> String {
        "\(url.scheme ?? "")://\(url.host ?? "")\(url.path)"
    }

    private static func jsonShape(_ data: Data) -> String {
        guard !data.isEmpty else { return "invalid" }
        guard let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { return "invalid" }
        if value is [String: Any] { return "object" }
        if value is [Any] { return "array" }
        return "scalar"
    }

    private static func jsonStructureSummary(_ data: Data) -> String {
        guard
            !data.isEmpty,
            let root = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? [String: Any]
        else {
            return ""
        }

        let topLevelKeys = root.keys.sorted().joined(separator: ",")
        let nested = root.keys.sorted().compactMap { key -> String? in
            guard let object = root[key] as? [String: Any] else { return nil }
            let nestedKeys = object.keys.sorted().joined(separator: ",")
            return "\(key):\(nestedKeys)"
        }.joined(separator: "|")
        let nestedPart = nested.isEmpty ? "" : " nestedKeys=[\(nested)]"
        let authPart = authIndicator(in: root).map { " \($0)" } ?? ""
        return " jsonKeys=[\(topLevelKeys)]\(nestedPart)\(authPart)"
    }

    private static func authIndicator(in root: [String: Any]) -> String? {
        guard
            let userInfo = root["user_info"] as? [String: Any],
            let auth = userInfo["auth"]
        else {
            return nil
        }

        if let value = auth as? Bool {
            return "authBool=\(value)"
        }
        if let value = auth as? NSNumber {
            return "authNumber=\(value.intValue)"
        }
        if let value = auth as? String,
           let numeric = Int(value.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return "authStringNumber=\(numeric)"
        }
        return "authType=\(typeName(for: auth))"
    }

    private static func typeName(for value: Any) -> String {
        switch value {
        case is NSNull:
            return "null"
        case is Bool:
            return "bool"
        case is NSNumber:
            return "number"
        case is String:
            return "string"
        case is [Any]:
            return "array"
        case is [String: Any]:
            return "object"
        default:
            return "unknown"
        }
    }
    #else
    private static func debugLogHTTPDiagnostics(data: Data, response: URLResponse, requestURL: URL, category: String) {}
    private static func debugLogDecodeFailure(category: String) {}
    private static func debugLogTransportFailure(code: Int, category: String) {}
    private static func debugLogEndpointSample(action: String?, data: Data) {}
    private static func debugLogRawEndpointSamples(action: String?, data: Data) {}
    private static func debugLogMappingTrace(kind: MediaKind, sourceID: String?, categoryID: String?, rawStringFields: [String: String], decodedTitleFields: [(String, String?)], categoryName: String, selectedTitleSource: String, selectedTitle: String, outputTitle: String) {}
    private static func debugLogCategoryTitleViolation(kind: MediaKind, sourceID: String, categoryID: String, rawStringFields: [String: String]) {}
    #endif

    private static func looksLikeHTML(data: Data, response: HTTPURLResponse) -> Bool {
        let contentType = response.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
        if contentType.contains("text/html") { return true }
        let prefix = String(decoding: data.prefix(128), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return prefix.hasPrefix("<!doctype html") || prefix.hasPrefix("<html")
    }

    private func attachEPG(to items: inout [MediaItem], credentials: IPTVCredentials, store: StorePublicConfig) async throws {
        for index in items.indices.prefix(12) {
            let programs = (try? await epg(streamID: items[index].id, credentials: credentials, store: store)) ?? []
            items[index].currentProgram = programs.first
            items[index].nextProgram = programs.dropFirst().first
        }
    }

    private static func categoryNameMap(_ categories: [MediaCategory]) -> [String: String] {
        var values: [String: String] = [:]
        for category in categories {
            if values[category.id] != nil {
                debugLogDuplicateCategoryID(category.id)
                continue
            }
            values[category.id] = category.name
        }
        return values
    }

    private static func normalizedCategories(_ categories: [MediaCategory]) -> [MediaCategory] {
        var categoriesByID: [String: MediaCategory] = [:]
        var orderedIDs: [String] = []
        for category in categories {
            let id = category.id.trimmedCatalogValue
            guard !id.isEmpty else { continue }
            let name = category.name.normalizedCatalogDisplayName
            guard !name.isEmpty else { continue }
            var normalized = category
            normalized.id = id
            normalized.name = name
            normalized.isAdult = name.looksAdultCategory
            if categoriesByID[id] == nil {
                categoriesByID[id] = normalized
                orderedIDs.append(id)
            } else {
                debugLogDuplicateCategoryID(id)
            }
        }
        return orderedIDs.compactMap { categoriesByID[$0] }
    }

    private static func normalizedItems(_ items: [MediaItem]) -> [MediaItem] {
        var seenExact: Set<String> = []
        var normalized: [MediaItem] = []
        for item in items {
            let id = item.id.trimmedCatalogValue
            let categoryID = item.categoryID.trimmedCatalogValue
            let title = item.title.normalizedCatalogDisplayName
            guard !id.isEmpty, !categoryID.isEmpty, !title.isEmpty else { continue }
            var item = item
            item.categoryID = categoryID
            item.title = title
            item.category = item.category.normalizedCatalogDisplayName
            item.subtitle = item.subtitle.normalizedCatalogDisplayName
            let exactKey = [
                item.kind.rawValue,
                item.categoryID,
                item.id,
                item.title,
                item.containerExtension?.trimmedCatalogValue ?? ""
            ].joined(separator: "\u{1F}")
            guard seenExact.insert(exactKey).inserted else {
                debugLogExactDuplicateItem(kind: item.kind, id: item.id)
                continue
            }
            normalized.append(item)
        }
        return normalized
    }

    private static func debugLogCollectionNameDiagnostics(stage: String, items: [MediaItem]) {
        #if DEBUG
        for kind in [MediaKind.live, .movie, .series] {
            let kindItems = items.filter { $0.kind == kind }
            guard let item = kindItems.first else { continue }
            let titleEqualsCategoryCount = kindItems.filter {
                $0.title.normalizedCatalogComparisonKey == $0.category.normalizedCatalogComparisonKey
            }.count
            debugLogNameDiagnostic(
                stage: stage,
                kind: kind,
                selectedTitleSource: "item.title",
                mappedTitleLength: item.title.count,
                mappedCategoryLength: item.category.count,
                mappedTitleEqualsCategory: item.title.normalizedCatalogComparisonKey == item.category.normalizedCatalogComparisonKey
            )
            print("CATALOG_NAME_COUNT_DIAGNOSTIC stage=\(stage) kind=\(kind.rawValue) itemCount=\(kindItems.count) titleEqualsCategoryCount=\(titleEqualsCategoryCount)")
        }
        #endif
    }

    private static func debugAssertRealCatalogNames(movies: [MediaItem], series: [MediaItem]) {
        #if DEBUG
        if let movie = movies.first {
            assert(!movie.title.isEmpty, "Movie title should not be empty after catalog mapping.")
            assert(!movie.category.isEmpty, "Movie category should not be empty after catalog mapping.")
            assert(movie.title.normalizedCatalogComparisonKey != movie.category.normalizedCatalogComparisonKey, "Movie title must not equal category after catalog mapping.")
        }
        if let series = series.first {
            assert(!series.title.isEmpty, "Series title should not be empty after catalog mapping.")
            assert(!series.category.isEmpty, "Series category should not be empty after catalog mapping.")
            assert(series.title.normalizedCatalogComparisonKey != series.category.normalizedCatalogComparisonKey, "Series title must not equal category after catalog mapping.")
        }
        #endif
    }

    private static func normalizedLiveItems(_ items: [MediaItem]) -> [MediaItem] {
        var seenStreamIDs: Set<String> = []
        return normalizedItems(items).filter { item in
            guard seenStreamIDs.insert(item.id).inserted else {
                debugLogDuplicateLiveStreamID(item.id)
                return false
            }
            return true
        }
    }

    #if DEBUG
    private static func debugLogDuplicateCategoryID(_ id: String) {
        print("XTREAM_DIAGNOSTIC category=duplicate_category_id id=\(id)")
    }

    private static func debugLogExactDuplicateItem(kind: MediaKind, id: String) {
        print("XTREAM_DIAGNOSTIC category=duplicate_exact_item kind=\(kind.rawValue) sourceID=\(id)")
    }

    private static func debugLogDuplicateLiveStreamID(_ id: String) {
        print("XTREAM_DIAGNOSTIC category=duplicate_live_stream_id sourceID=\(id)")
    }

    private static func debugLogCatalogSource(_ source: String) {
        print("CATALOG_DIAGNOSTIC catalogSource=\(source)")
    }

    private static func debugLogLiveCatalogNormalization(rawCategories: [XtreamCategoryDTO], normalizedCategories: [MediaCategory], rawStreams: [XtreamLiveStreamDTO], normalizedStreams: [MediaItem]) {
        print(
            "CATALOG_DIAGNOSTIC category=live_normalization rawCategories=\(rawCategories.count) normalizedCategories=\(normalizedCategories.count) rawStreams=\(rawStreams.count) normalizedStreams=\(normalizedStreams.count)"
        )
    }

    private static func duplicateCount(_ values: [String]) -> Int {
        var seen: Set<String> = []
        var duplicates = 0
        for value in values where !seen.insert(value).inserted {
            duplicates += 1
        }
        return duplicates
    }
    #else
    private static func debugLogDuplicateCategoryID(_ id: String) {}
    private static func debugLogExactDuplicateItem(kind: MediaKind, id: String) {}
    private static func debugLogDuplicateLiveStreamID(_ id: String) {}
    private static func debugLogCatalogSource(_ source: String) {}
    private static func debugLogLiveCatalogNormalization(rawCategories: [XtreamCategoryDTO], normalizedCategories: [MediaCategory], rawStreams: [XtreamLiveStreamDTO], normalizedStreams: [MediaItem]) {}
    #endif

    private func buildStreamURL(pathPrefix: String, streamID: String, extension ext: String, credentials: IPTVCredentials, store: StorePublicConfig) -> URL? {
        guard let baseURL = store.xtreamBaseURL, !baseURL.isPlaceholderServiceHost else { return nil }
        return baseURL
            .appending(path: pathPrefix)
            .appending(path: credentials.username)
            .appending(path: credentials.password)
            .appending(path: "\(streamID).\(ext)")
    }
}

private extension URL {
    var isPlaceholderServiceHost: Bool {
        guard let host = host?.lowercased() else { return true }
        return host == "example.com" || host == "www.example.com" || host == "placeholder.invalid"
    }
}

struct MockXtreamService: XtreamServicing {
    func authenticate(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> XtreamAccountInfo {
        XtreamAccountInfo(username: credentials.username, status: "Active", expiresAt: store.expiresAt, activeConnections: 1, maxConnections: 2, allowedOutputFormats: ["m3u8", "ts"], timezone: "UTC")
    }

    func liveCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        MockCatalog.sample.liveCategories
    }

    func liveStreams(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        MockCatalog.sample.live
    }

    func vodCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        MockCatalog.sample.movieCategories
    }

    func movies(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        MockCatalog.sample.movies
    }

    func movieDetails(movieID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> MediaItem {
        MockCatalog.sample.movies.first(where: { $0.id == movieID }) ?? MockCatalog.sample.hero
    }

    func seriesCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        MockCatalog.sample.seriesCategories
    }

    func series(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        MockCatalog.sample.series
    }

    func seriesDetails(seriesID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> SeriesDetails {
        SeriesDetails(
            id: seriesID,
            title: "City Stories",
            plot: "A premium mock series used for local development.",
            artworkURL: nil,
            seasons: [
                Season(id: "1", number: 1, title: "\(String(localized: "series.season")) 1", episodes: [
                    Episode(id: "episode-1", title: "Pilot", episodeNumber: 1, seasonNumber: 1, plot: "Opening episode", durationSeconds: 2400, playbackURL: MockCatalog.demoURL, containerExtension: "m3u8")
                ])
            ]
        )
    }

    func epg(streamID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [EPGProgram] {
        MockCatalog.epg
    }

    func loadCatalog(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> CatalogSnapshot {
        #if DEBUG
        print("CATALOG_DIAGNOSTIC catalogSource=mock")
        #endif
        return MockCatalog.sample
    }

    func streamURL(for item: MediaItem, credentials: IPTVCredentials, store: StorePublicConfig) throws -> URL {
        item.playbackURL
    }
}

private struct XtreamAuthResponse: Decodable {
    var userInfo: XtreamUserInfoDTO

    enum CodingKeys: String, CodingKey {
        case userInfo = "user_info"
    }
}

private struct XtreamUserInfoDTO: Decodable {
    var auth: Int?
    var status: String
    var expDate: String?
    var activeCons: String?
    var maxConnections: String?
    var allowedOutputFormats: [String]?
    var timezone: String?

    enum CodingKeys: String, CodingKey {
        case auth
        case status
        case expDate = "exp_date"
        case activeCons = "active_cons"
        case maxConnections = "max_connections"
        case allowedOutputFormats = "allowed_output_formats"
        case timezone
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        auth = try container.decodeFlexibleInt(forKey: .auth)
        status = (try container.decodeFlexibleString(forKey: .status)) ?? ""
        expDate = try container.decodeFlexibleString(forKey: .expDate)
        activeCons = try container.decodeFlexibleString(forKey: .activeCons)
        maxConnections = try container.decodeFlexibleString(forKey: .maxConnections)
        allowedOutputFormats = try container.decodeFlexibleStringArray(forKey: .allowedOutputFormats)
        timezone = try container.decodeFlexibleString(forKey: .timezone)
    }

    func accountInfo(username: String) -> XtreamAccountInfo {
        XtreamAccountInfo(
            username: username,
            status: status,
            expiresAt: expDate.flatMap(Self.dateFromUnixString),
            activeConnections: activeCons.flatMap(Int.init),
            maxConnections: maxConnections.flatMap(Int.init),
            allowedOutputFormats: allowedOutputFormats ?? [],
            timezone: timezone
        )
    }

    private static func dateFromUnixString(_ value: String) -> Date? {
        guard let seconds = TimeInterval(value), seconds > 0 else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleString(forKey key: Key) throws -> String? {
        guard contains(key) else { return nil }
        if try decodeNil(forKey: key) { return nil }
        if let value = try? decode(String.self, forKey: key) { return value }
        if let value = try? decode(Int.self, forKey: key) { return String(value) }
        if let value = try? decode(Double.self, forKey: key) { return String(value) }
        if let value = try? decode(Bool.self, forKey: key) { return value ? "1" : "0" }
        return nil
    }

    func decodeFlexibleInt(forKey key: Key) throws -> Int? {
        guard contains(key) else { return nil }
        if try decodeNil(forKey: key) { return nil }
        if let value = try? decode(Int.self, forKey: key) { return value }
        if let value = try? decode(Bool.self, forKey: key) { return value ? 1 : 0 }
        if let value = try? decode(String.self, forKey: key) {
            let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if normalized == "true" { return 1 }
            if normalized == "false" { return 0 }
            return Int(normalized)
        }
        return nil
    }

    func decodeFlexibleStringArray(forKey key: Key) throws -> [String]? {
        guard contains(key) else { return nil }
        if try decodeNil(forKey: key) { return nil }
        if let value = try? decode([String].self, forKey: key) { return value }
        if let value = try? decode(String.self, forKey: key) {
            return value
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        return nil
    }
}

private struct AnyCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}

private extension Decoder {
    func decodeFlexibleString(forNames names: [String]) throws -> String? {
        let container = try container(keyedBy: AnyCodingKey.self)
        for name in names {
            guard let key = AnyCodingKey(stringValue: name), container.contains(key) else { continue }
            if try container.decodeNil(forKey: key) { continue }
            if let value = try? container.decode(String.self, forKey: key) { return value }
            if let value = try? container.decode(Int.self, forKey: key) { return String(value) }
            if let value = try? container.decode(Double.self, forKey: key) { return String(value) }
            if let value = try? container.decode(Bool.self, forKey: key) { return value ? "1" : "0" }
        }
        return nil
    }

    func decodeStringFields() throws -> [String: String] {
        let container = try container(keyedBy: AnyCodingKey.self)
        var values: [String: String] = [:]
        for key in container.allKeys {
            if try container.decodeNil(forKey: key) { continue }
            if let value = try? container.decode(String.self, forKey: key) {
                values[key.stringValue] = value
            } else if let value = try? container.decode(Int.self, forKey: key) {
                values[key.stringValue] = String(value)
            } else if let value = try? container.decode(Double.self, forKey: key) {
                values[key.stringValue] = String(value)
            }
        }
        return values
    }
}

private func bestCatalogTitle(_ candidates: [(source: String, value: String?)], categoryName: String, forbiddenCategoryNames: [String] = []) -> (title: String, source: String) {
    var forbiddenTitles = Set(forbiddenCategoryNames.map(\.normalizedCatalogComparisonKey).filter { !$0.isEmpty })
    forbiddenTitles.insert(categoryName.normalizedCatalogComparisonKey)
    for candidate in candidates {
        guard let value = candidate.value?.normalizedCatalogDisplayName, !value.isEmpty else { continue }
        guard !forbiddenTitles.contains(value.normalizedCatalogComparisonKey) else { continue }
        return (value, candidate.source)
    }
    return (String(localized: "media.untitled"), "unknown")
}

private func firstArtworkURL(_ values: [String?]) -> URL? {
    for value in values {
        if let url = value?.catalogArtworkURL {
            return url
        }
    }
    return nil
}

#if DEBUG
private var loggedNameDiagnosticStages = Set<String>()

private func debugLogNameDiagnostic(
    stage: String,
    kind: MediaKind,
    dtoNamePresent: Bool? = nil,
    dtoTitlePresent: Bool? = nil,
    dtoCategoryIDPresent: Bool? = nil,
    selectedTitleSource: String,
    mappedTitleLength: Int,
    mappedCategoryLength: Int,
    cardTitleLength: Int? = nil,
    mappedTitleEqualsCategory: Bool,
    cardTitleEqualsMappedTitle: Bool? = nil
) {
    let key = "\(stage):\(kind.rawValue)"
    guard loggedNameDiagnosticStages.insert(key).inserted else { return }
    let prefix: String
    switch kind {
    case .live:
        prefix = "LIVE_NAME_DIAGNOSTIC"
    case .movie:
        prefix = "MOVIE_NAME_DIAGNOSTIC"
    case .series:
        prefix = "SERIES_NAME_DIAGNOSTIC"
    case .episode:
        prefix = "EPISODE_NAME_DIAGNOSTIC"
    }
    let dtoNameText = dtoNamePresent.map { " dtoNamePresent=\($0)" } ?? ""
    let dtoTitleText = dtoTitlePresent.map { " dtoTitlePresent=\($0)" } ?? ""
    let dtoCategoryText = dtoCategoryIDPresent.map { " dtoCategoryIDPresent=\($0)" } ?? ""
    let cardLengthText = cardTitleLength.map { " cardTitleLength=\($0)" } ?? ""
    let cardEqualsText = cardTitleEqualsMappedTitle.map { " cardTitleEqualsMappedTitle=\($0)" } ?? ""
    print("\(prefix) stage=\(stage)\(dtoNameText)\(dtoTitleText)\(dtoCategoryText) selectedTitleSource=\(selectedTitleSource) mappedTitleLength=\(mappedTitleLength) mappedCategoryLength=\(mappedCategoryLength)\(cardLengthText) mappedTitleEqualsCategory=\(mappedTitleEqualsCategory)\(cardEqualsText)")
}

private var loggedTitleMappingTraceKinds = Set<String>()

private func debugLogTitleMappingTrace(
    kind: MediaKind,
    sourceID: String?,
    categoryID: String?,
    rawStringFields: [String: String],
    decodedTitleFields: [(String, String?)],
    categoryName: String,
    selectedTitleSource: String,
    selectedTitle: String,
    outputTitle: String
) {
    let key = kind.rawValue
    guard loggedTitleMappingTraceKinds.insert(key).inserted else { return }
    let rawTitles = mapperTitleLikeFieldSummary(in: rawStringFields)
    let decoded = decodedTitleFields.map { "\($0.0)=\(mapperSanitizedStringValue($0.1))" }.joined(separator: "|")
    print("XTREAM_TITLE_TRACE kind=\(kind.rawValue) id=\(mapperSanitizedStringValue(sourceID)) categoryID=\(mapperSanitizedStringValue(categoryID)) rawTitleValues=[\(rawTitles)] decodedTitleFields=[\(decoded)] categoryName=\(mapperSanitizedStringValue(categoryName)) selectedSource=\(selectedTitleSource) selectedTitle=\(mapperSanitizedStringValue(selectedTitle)) mediaItemTitle=\(mapperSanitizedStringValue(outputTitle))")
}

private func debugLogCategoryTitleViolation(kind: MediaKind, sourceID: String, categoryID: String, rawStringFields: [String: String]) {
    let rawTitles = mapperTitleLikeFieldSummary(in: rawStringFields)
    print("XTREAM_CATEGORY_TITLE_VIOLATION kind=\(kind.rawValue) id=\(mapperSanitizedStringValue(sourceID)) categoryID=\(mapperSanitizedStringValue(categoryID)) rawTitleValues=[\(rawTitles)]")
}

private func mapperTitleLikeFieldSummary(in object: [String: String]) -> String {
    object.keys.sorted().compactMap { key -> String? in
        let normalizedKey = key.lowercased()
        let isCandidate = normalizedKey.contains("name")
            || normalizedKey.contains("title")
            || normalizedKey == "category"
            || normalizedKey == "category_name"
        guard isCandidate else { return nil }
        return "\(key)=\(mapperSanitizedStringValue(object[key]))"
    }.joined(separator: "|")
}

private func mapperSanitizedStringValue(_ value: String?) -> String {
    guard let value else { return "nil" }
    return Redactor.redact(value.normalizedCatalogDisplayName)
}
#else
private func debugLogNameDiagnostic(
    stage: String,
    kind: MediaKind,
    dtoNamePresent: Bool? = nil,
    dtoTitlePresent: Bool? = nil,
    dtoCategoryIDPresent: Bool? = nil,
    selectedTitleSource: String,
    mappedTitleLength: Int,
    mappedCategoryLength: Int,
    cardTitleLength: Int? = nil,
    mappedTitleEqualsCategory: Bool,
    cardTitleEqualsMappedTitle: Bool? = nil
) {}
private func debugLogTitleMappingTrace(kind: MediaKind, sourceID: String?, categoryID: String?, rawStringFields: [String: String], decodedTitleFields: [(String, String?)], categoryName: String, selectedTitleSource: String, selectedTitle: String, outputTitle: String) {}
private func debugLogCategoryTitleViolation(kind: MediaKind, sourceID: String, categoryID: String, rawStringFields: [String: String]) {}
#endif

private struct XtreamCategoryDTO: Decodable {
    var categoryID: String?
    var categoryName: String?

    enum CodingKeys: String, CodingKey {
        case categoryID = "category_id"
        case categoryName = "category_name"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        categoryID = try container.decodeFlexibleString(forKey: .categoryID)
        categoryName = try container.decodeFlexibleString(forKey: .categoryName)
    }

    func mediaCategory(kind: MediaKind) -> MediaCategory? {
        guard
            let categoryID = categoryID?.trimmedCatalogValue,
            let categoryName = categoryName?.normalizedCatalogDisplayName,
            !categoryID.isEmpty,
            !categoryName.isEmpty
        else {
            return nil
        }
        return MediaCategory(id: categoryID, name: categoryName, kind: kind, isAdult: categoryName.looksAdultCategory)
    }
}

private struct XtreamLiveStreamDTO: Decodable {
    var streamID: String?
    var name: String?
    var title: String?
    var streamName: String?
    var streamIcon: String?
    var categoryID: String?
    var epgChannelID: String?
    var streamType: String?
    var containerExtension: String?
    var rawStringFields: [String: String] = [:]

    enum CodingKeys: String, CodingKey {
        case streamID = "stream_id"
        case name
        case title
        case streamIcon = "stream_icon"
        case categoryID = "category_id"
        case epgChannelID = "epg_channel_id"
        case streamType = "stream_type"
        case containerExtension = "container_extension"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rawStringFields = try decoder.decodeStringFields()
        streamID = try container.decodeFlexibleString(forKey: .streamID)
        name = try decoder.decodeFlexibleString(forNames: ["name"])
        title = try decoder.decodeFlexibleString(forNames: ["title"])
        streamName = try decoder.decodeFlexibleString(forNames: ["stream_name"])
        streamIcon = try decoder.decodeFlexibleString(forNames: ["stream_icon", "icon", "logo"])
        categoryID = try container.decodeFlexibleString(forKey: .categoryID)
        epgChannelID = try container.decodeFlexibleString(forKey: .epgChannelID)
        streamType = try container.decodeFlexibleString(forKey: .streamType)
        containerExtension = try container.decodeFlexibleString(forKey: .containerExtension)
    }

    func mediaItem(categoryName: String, forbiddenCategoryNames: [String] = [], baseURL: URL) -> MediaItem? {
        let titleSelection = bestCatalogTitle(
            [
                ("dto.stream_name", streamName),
                ("dto.title", title),
                ("dto.name", name)
            ],
            categoryName: categoryName,
            forbiddenCategoryNames: forbiddenCategoryNames
        )
        debugLogNameDiagnostic(
            stage: "dtoToMediaItem",
            kind: .live,
            dtoNamePresent: name?.normalizedCatalogDisplayName.isEmpty == false,
            dtoTitlePresent: title?.normalizedCatalogDisplayName.isEmpty == false,
            dtoCategoryIDPresent: categoryID?.trimmedCatalogValue.isEmpty == false,
            selectedTitleSource: titleSelection.source,
            mappedTitleLength: titleSelection.title.count,
            mappedCategoryLength: categoryName.count,
            mappedTitleEqualsCategory: titleSelection.title.normalizedCatalogComparisonKey == categoryName.normalizedCatalogComparisonKey
        )
        guard
            let streamID = streamID?.trimmedCatalogValue,
            let categoryID = categoryID?.trimmedCatalogValue,
            !streamID.isEmpty,
            !categoryID.isEmpty,
            !titleSelection.title.normalizedCatalogDisplayName.isEmpty
        else {
            return nil
        }
        let outputTitle = titleSelection.title.normalizedCatalogDisplayName
        debugLogTitleMappingTrace(
            kind: .live,
            sourceID: streamID,
            categoryID: categoryID,
            rawStringFields: rawStringFields,
            decodedTitleFields: [("stream_name", streamName), ("title", title), ("name", name)],
            categoryName: categoryName,
            selectedTitleSource: titleSelection.source,
            selectedTitle: titleSelection.title,
            outputTitle: outputTitle
        )
        if forbiddenCategoryNames.map(\.normalizedCatalogComparisonKey).contains(outputTitle.normalizedCatalogComparisonKey) {
            debugLogCategoryTitleViolation(kind: .live, sourceID: streamID, categoryID: categoryID, rawStringFields: rawStringFields)
        }
        return MediaItem(
            id: streamID,
            title: outputTitle,
            subtitle: categoryName,
            kind: .live,
            categoryID: categoryID,
            category: categoryName,
            artworkURL: streamIcon?.catalogArtworkURL,
            playbackURL: baseURL,
            containerExtension: containerExtension?.trimmedCatalogValue
        )
    }
}

private struct XtreamMovieDTO: Decodable {
    var streamID: String?
    var name: String?
    var title: String?
    var streamName: String?
    var streamIcon: String?
    var movieImage: String?
    var cover: String?
    var coverBig: String?
    var backdropPath: String?
    var categoryID: String?
    var containerExtension: String?
    var rating: String?
    var year: String?
    var plot: String?
    var rawStringFields: [String: String] = [:]

    enum CodingKeys: String, CodingKey {
        case streamID = "stream_id"
        case name
        case streamIcon = "stream_icon"
        case categoryID = "category_id"
        case containerExtension = "container_extension"
        case rating
        case movieImage = "movie_image"
        case cover
        case coverBig = "cover_big"
        case plot
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rawStringFields = try decoder.decodeStringFields()
        streamID = try container.decodeFlexibleString(forKey: .streamID)
        name = try decoder.decodeFlexibleString(forNames: ["name"])
        title = try decoder.decodeFlexibleString(forNames: ["title"])
        streamName = try decoder.decodeFlexibleString(forNames: ["stream_name"])
        streamIcon = try decoder.decodeFlexibleString(forNames: ["stream_icon", "icon", "poster"])
        movieImage = try decoder.decodeFlexibleString(forNames: ["movie_image"])
        cover = try decoder.decodeFlexibleString(forNames: ["cover"])
        coverBig = try decoder.decodeFlexibleString(forNames: ["cover_big"])
        backdropPath = try decoder.decodeFlexibleString(forNames: ["backdrop_path"])
        categoryID = try container.decodeFlexibleString(forKey: .categoryID)
        containerExtension = try container.decodeFlexibleString(forKey: .containerExtension)
        rating = try container.decodeFlexibleString(forKey: .rating)
        year = try decoder.decodeFlexibleString(forNames: ["release_date", "releasedate", "year", "added"])
        plot = try container.decodeFlexibleString(forKey: .plot)
    }

    func mediaItem(categoryName: String, forbiddenCategoryNames: [String] = [], baseURL: URL) -> MediaItem? {
        let titleSelection = bestCatalogTitle(
            [
                ("dto.stream_name", streamName),
                ("dto.title", title),
                ("dto.name", name)
            ],
            categoryName: categoryName,
            forbiddenCategoryNames: forbiddenCategoryNames
        )
        debugLogNameDiagnostic(
            stage: "dtoToMediaItem",
            kind: .movie,
            dtoNamePresent: name?.normalizedCatalogDisplayName.isEmpty == false,
            dtoTitlePresent: title?.normalizedCatalogDisplayName.isEmpty == false,
            dtoCategoryIDPresent: categoryID?.trimmedCatalogValue.isEmpty == false,
            selectedTitleSource: titleSelection.source,
            mappedTitleLength: titleSelection.title.count,
            mappedCategoryLength: categoryName.count,
            mappedTitleEqualsCategory: titleSelection.title.normalizedCatalogComparisonKey == categoryName.normalizedCatalogComparisonKey
        )
        guard
            let streamID = streamID?.trimmedCatalogValue,
            let categoryID = categoryID?.trimmedCatalogValue,
            !streamID.isEmpty,
            !categoryID.isEmpty,
            !titleSelection.title.normalizedCatalogDisplayName.isEmpty
        else {
            return nil
        }
        let outputTitle = titleSelection.title.normalizedCatalogDisplayName
        debugLogTitleMappingTrace(
            kind: .movie,
            sourceID: streamID,
            categoryID: categoryID,
            rawStringFields: rawStringFields,
            decodedTitleFields: [("stream_name", streamName), ("title", title), ("name", name)],
            categoryName: categoryName,
            selectedTitleSource: titleSelection.source,
            selectedTitle: titleSelection.title,
            outputTitle: outputTitle
        )
        if forbiddenCategoryNames.map(\.normalizedCatalogComparisonKey).contains(outputTitle.normalizedCatalogComparisonKey) {
            debugLogCategoryTitleViolation(kind: .movie, sourceID: streamID, categoryID: categoryID, rawStringFields: rawStringFields)
        }
        return MediaItem(
            id: streamID,
            title: outputTitle,
            subtitle: categoryName,
            kind: .movie,
            categoryID: categoryID,
            category: categoryName,
            artworkURL: firstArtworkURL([streamIcon, movieImage, coverBig, cover]),
            backdropURL: firstArtworkURL([backdropPath]),
            playbackURL: baseURL,
            year: year,
            rating: rating,
            plot: plot,
            containerExtension: containerExtension
        )
    }
}

private struct XtreamMovieInfoResponse: Decodable {
    var info: XtreamMovieInfoDTO?
    var movieData: XtreamMovieInfoDTO?

    enum CodingKeys: String, CodingKey {
        case info
        case movieData = "movie_data"
    }

    var resolvedInfo: XtreamMovieInfoDTO {
        var resolved = info ?? XtreamMovieInfoDTO()
        if resolved.name?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.name = movieData?.name
        }
        if resolved.movieImage?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.movieImage = movieData?.movieImage
        }
        if resolved.coverBig?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.coverBig = movieData?.coverBig
        }
        if resolved.backdropPath?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.backdropPath = movieData?.backdropPath
        }
        if resolved.plot?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.plot = movieData?.plot
        }
        if resolved.releasedate?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.releasedate = movieData?.releasedate
        }
        if resolved.rating?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.rating = movieData?.rating
        }
        resolved.durationSecs = resolved.durationSecs ?? movieData?.durationSecs
        if resolved.containerExtension?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.containerExtension = movieData?.containerExtension
        }
        if resolved.categoryID?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.categoryID = movieData?.categoryID
        }
        return resolved
    }
}

private struct XtreamMovieInfoDTO: Decodable {
    var name: String?
    var movieImage: String?
    var coverBig: String?
    var backdropPath: String?
    var plot: String?
    var releasedate: String?
    var rating: String?
    var durationSecs: Int?
    var containerExtension: String?
    var categoryID: String?

    enum CodingKeys: String, CodingKey {
        case name
        case movieImage = "movie_image"
        case coverBig = "cover_big"
        case plot
        case releasedate
        case rating
        case durationSecs = "duration_secs"
        case containerExtension = "container_extension"
        case categoryID = "category_id"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try decoder.decodeFlexibleString(forNames: ["name", "title"])
        movieImage = try decoder.decodeFlexibleString(forNames: ["movie_image", "stream_icon", "cover"])
        coverBig = try decoder.decodeFlexibleString(forNames: ["cover_big"])
        backdropPath = try decoder.decodeFlexibleString(forNames: ["backdrop_path"])
        plot = try container.decodeFlexibleString(forKey: .plot)
        releasedate = try decoder.decodeFlexibleString(forNames: ["releasedate", "release_date", "year"])
        rating = try container.decodeFlexibleString(forKey: .rating)
        durationSecs = try container.decodeFlexibleInt(forKey: .durationSecs)
        containerExtension = try container.decodeFlexibleString(forKey: .containerExtension)
        categoryID = try container.decodeFlexibleString(forKey: .categoryID)
    }

    func mediaItem(movieID: String, baseURL: URL) -> MediaItem {
        return MediaItem(
            id: movieID,
            title: name ?? String(localized: "movies.title"),
            subtitle: releasedate ?? String(localized: "movies.title"),
            kind: .movie,
            categoryID: categoryID ?? "movie",
            category: String(localized: "movies.title"),
            artworkURL: firstArtworkURL([coverBig, movieImage]),
            backdropURL: firstArtworkURL([backdropPath]),
            playbackURL: baseURL,
            year: releasedate,
            rating: rating,
            plot: plot,
            durationSeconds: durationSecs,
            containerExtension: containerExtension
        )
    }
}

private struct XtreamSeriesDTO: Decodable {
    var seriesID: String?
    var name: String?
    var title: String?
    var seriesName: String?
    var cover: String?
    var backdropPath: String?
    var categoryID: String?
    var plot: String?
    var rawStringFields: [String: String] = [:]

    enum CodingKeys: String, CodingKey {
        case seriesID = "series_id"
        case name
        case cover
        case categoryID = "category_id"
        case plot
        case backdropPath = "backdrop_path"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rawStringFields = try decoder.decodeStringFields()
        seriesID = try container.decodeFlexibleString(forKey: .seriesID)
        name = try decoder.decodeFlexibleString(forNames: ["name"])
        seriesName = try decoder.decodeFlexibleString(forNames: ["series_name"])
        title = try decoder.decodeFlexibleString(forNames: ["title"])
        cover = try decoder.decodeFlexibleString(forNames: ["cover", "stream_icon"])
        backdropPath = try decoder.decodeFlexibleString(forNames: ["backdrop_path"])
        categoryID = try container.decodeFlexibleString(forKey: .categoryID)
        plot = try container.decodeFlexibleString(forKey: .plot)
    }

    func mediaItem(categoryName: String, forbiddenCategoryNames: [String] = [], baseURL: URL) -> MediaItem? {
        let titleSelection = bestCatalogTitle(
            [
                ("dto.series_name", seriesName),
                ("dto.title", title),
                ("dto.name", name)
            ],
            categoryName: categoryName,
            forbiddenCategoryNames: forbiddenCategoryNames
        )
        debugLogNameDiagnostic(
            stage: "dtoToMediaItem",
            kind: .series,
            dtoNamePresent: name?.normalizedCatalogDisplayName.isEmpty == false,
            dtoTitlePresent: title?.normalizedCatalogDisplayName.isEmpty == false,
            dtoCategoryIDPresent: categoryID?.trimmedCatalogValue.isEmpty == false,
            selectedTitleSource: titleSelection.source,
            mappedTitleLength: titleSelection.title.count,
            mappedCategoryLength: categoryName.count,
            mappedTitleEqualsCategory: titleSelection.title.normalizedCatalogComparisonKey == categoryName.normalizedCatalogComparisonKey
        )
        guard
            let seriesID = seriesID?.trimmedCatalogValue,
            let categoryID = categoryID?.trimmedCatalogValue,
            !seriesID.isEmpty,
            !categoryID.isEmpty,
            !titleSelection.title.normalizedCatalogDisplayName.isEmpty
        else {
            return nil
        }
        let outputTitle = titleSelection.title.normalizedCatalogDisplayName
        debugLogTitleMappingTrace(
            kind: .series,
            sourceID: seriesID,
            categoryID: categoryID,
            rawStringFields: rawStringFields,
            decodedTitleFields: [("series_name", seriesName), ("title", title), ("name", name)],
            categoryName: categoryName,
            selectedTitleSource: titleSelection.source,
            selectedTitle: titleSelection.title,
            outputTitle: outputTitle
        )
        if forbiddenCategoryNames.map(\.normalizedCatalogComparisonKey).contains(outputTitle.normalizedCatalogComparisonKey) {
            debugLogCategoryTitleViolation(kind: .series, sourceID: seriesID, categoryID: categoryID, rawStringFields: rawStringFields)
        }
        return MediaItem(
            id: seriesID,
            title: outputTitle,
            subtitle: categoryName,
            kind: .series,
            categoryID: categoryID,
            category: categoryName,
            artworkURL: firstArtworkURL([cover, backdropPath]),
            backdropURL: firstArtworkURL([backdropPath]),
            playbackURL: baseURL,
            plot: plot
        )
    }
}

private struct XtreamSeriesInfoResponse: Decodable {
    var info: XtreamSeriesInfoDTO?
    var series: XtreamSeriesInfoDTO?
    var episodes: [String: [XtreamEpisodeDTO]]

    enum CodingKeys: String, CodingKey {
        case info
        case series
        case episodes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        info = try container.decodeIfPresent(XtreamSeriesInfoDTO.self, forKey: .info)
        series = try container.decodeIfPresent(XtreamSeriesInfoDTO.self, forKey: .series)
        episodes = (try? container.decode([String: [XtreamEpisodeDTO]].self, forKey: .episodes)) ?? [:]
    }

    var resolvedInfo: XtreamSeriesInfoDTO {
        var resolved = info ?? XtreamSeriesInfoDTO()
        if resolved.name?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.name = series?.name
        }
        if resolved.cover?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.cover = series?.cover
        }
        if resolved.plot?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.plot = series?.plot
        }
        if resolved.backdropPath?.normalizedCatalogDisplayName.isEmpty != false {
            resolved.backdropPath = series?.backdropPath
        }
        return resolved
    }
}

private struct XtreamSeriesInfoDTO: Decodable {
    var name: String?
    var cover: String?
    var plot: String?
    var backdropPath: String?

    enum CodingKeys: String, CodingKey {
        case name
        case cover
        case plot
        case backdropPath = "backdrop_path"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try decoder.decodeFlexibleString(forNames: ["name", "title"])
        cover = try decoder.decodeFlexibleString(forNames: ["cover", "stream_icon"])
        plot = try container.decodeFlexibleString(forKey: .plot)
        backdropPath = try decoder.decodeFlexibleString(forNames: ["backdrop_path"])
    }
}

private struct XtreamEpisodeDTO: Decodable {
    var id: String?
    var title: String?
    var episodeNum: Int?
    var season: Int?
    var info: XtreamEpisodeInfoDTO?
    var containerExtension: String?
    var image: String?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case episodeNum = "episode_num"
        case season
        case info
        case containerExtension = "container_extension"
        case image
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeFlexibleString(forKey: .id)
        title = try decoder.decodeFlexibleString(forNames: ["title", "name"])
        episodeNum = try container.decodeFlexibleInt(forKey: .episodeNum)
        season = try container.decodeFlexibleInt(forKey: .season)
        info = try container.decodeIfPresent(XtreamEpisodeInfoDTO.self, forKey: .info)
        containerExtension = try container.decodeFlexibleString(forKey: .containerExtension)
        image = try decoder.decodeFlexibleString(forNames: ["image", "movie_image", "cover"])
    }

    func episode(playbackURL: URL) -> Episode {
        Episode(
            id: id ?? UUID().uuidString,
            title: title ?? String(localized: "series.episode"),
            episodeNumber: episodeNum ?? 0,
            seasonNumber: season ?? 0,
            plot: info?.plot,
            durationSeconds: info?.durationSecs,
            playbackURL: playbackURL,
            containerExtension: containerExtension,
            artworkURL: firstArtworkURL([image, info?.movieImage])
        )
    }
}

private struct XtreamEpisodeInfoDTO: Decodable {
    var plot: String?
    var durationSecs: Int?
    var movieImage: String?

    enum CodingKeys: String, CodingKey {
        case plot
        case durationSecs = "duration_secs"
        case movieImage = "movie_image"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        plot = try container.decodeFlexibleString(forKey: .plot)
        durationSecs = try container.decodeFlexibleInt(forKey: .durationSecs)
        movieImage = try decoder.decodeFlexibleString(forNames: ["movie_image", "image", "cover"])
    }
}

private struct XtreamEPGResponse: Decodable {
    var epgListings: [XtreamEPGDTO]

    enum CodingKeys: String, CodingKey {
        case epgListings = "epg_listings"
    }
}

private struct XtreamEPGDTO: Decodable {
    var id: String?
    var title: String?
    var description: String?
    var startTimestamp: String?
    var stopTimestamp: String?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case description
        case startTimestamp = "start_timestamp"
        case stopTimestamp = "stop_timestamp"
    }

    var program: EPGProgram? {
        guard
            let title,
            let startTimestamp,
            let stopTimestamp,
            let startInterval = TimeInterval(startTimestamp),
            let stopInterval = TimeInterval(stopTimestamp)
        else {
            return nil
        }

        return EPGProgram(
            id: id ?? "\(startTimestamp)-\(stopTimestamp)",
            title: title.decodedBase64IfNeeded,
            description: description?.decodedBase64IfNeeded,
            startsAt: Date(timeIntervalSince1970: startInterval),
            endsAt: Date(timeIntervalSince1970: stopInterval)
        )
    }
}

extension JSONDecoder {
    static var xtream: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        return decoder
    }
}

private extension String {
    var decodedBase64IfNeeded: String {
        guard let data = Data(base64Encoded: self), let decoded = String(data: data, encoding: .utf8), !decoded.isEmpty else {
            return self
        }
        return decoded
    }

    var trimmedCatalogValue: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedCatalogDisplayName: String {
        trimmedCatalogValue
            .precomposedStringWithCanonicalMapping
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    var normalizedCatalogComparisonKey: String {
        normalizedCatalogDisplayName
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    var catalogLooksLikeURL: Bool {
        let value = trimmedCatalogValue.lowercased()
        return value.hasPrefix("http://") || value.hasPrefix("https://") || value.hasPrefix("//")
    }

    var catalogArtworkURL: URL? {
        let value = trimmedCatalogValue
        guard !value.isEmpty else { return nil }
        let absolute = value.hasPrefix("//") ? "https:\(value)" : value
        if let url = URL(string: absolute), ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
            return url
        }
        let encoded = absolute.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? absolute
        guard let url = URL(string: encoded), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            return nil
        }
        return url
    }
}

enum MockCatalog {
    static let demoURL = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8")!

    static let epg = [
        EPGProgram(id: "epg-now", title: "Now Playing", description: "Current demo program", startsAt: Date().addingTimeInterval(-1200), endsAt: Date().addingTimeInterval(1800)),
        EPGProgram(id: "epg-next", title: "Coming Up", description: "Next demo program", startsAt: Date().addingTimeInterval(1800), endsAt: Date().addingTimeInterval(3600))
    ]

    static let sample = CatalogSnapshot(
        hero: MediaItem(id: "movie-hero", title: "Gold Premiere", subtitle: "Featured demo stream", kind: .movie, categoryID: "featured", category: "Featured", playbackURL: demoURL, progress: 0.28, plot: "A cinematic Swift+ demo feature.", durationSeconds: 5400, containerExtension: "m3u8"),
        liveCategories: [
            MediaCategory(id: "news", name: "News", kind: .live, isAdult: false),
            MediaCategory(id: "sports", name: "Sports", kind: .live, isAdult: false)
        ],
        movieCategories: [
            MediaCategory(id: "drama", name: "Drama", kind: .movie, isAdult: false),
            MediaCategory(id: "thriller", name: "Thriller", kind: .movie, isAdult: false)
        ],
        seriesCategories: [
            MediaCategory(id: "series", name: "Series", kind: .series, isAdult: false)
        ],
        live: [
            MediaItem(id: "101", title: "Swift News", subtitle: "Now Playing", kind: .live, categoryID: "news", category: "News", playbackURL: demoURL, currentProgram: epg[0], nextProgram: epg[1]),
            MediaItem(id: "102", title: "Cinema Live", subtitle: "Live", kind: .live, categoryID: "news", category: "Entertainment", playbackURL: demoURL),
            MediaItem(id: "103", title: "Sports Desk", subtitle: "Live", kind: .live, categoryID: "sports", category: "Sports", playbackURL: demoURL)
        ],
        movies: [
            MediaItem(id: "201", title: "Midnight Signal", subtitle: "Movie", kind: .movie, categoryID: "drama", category: "Drama", playbackURL: demoURL, plot: "A premium mock movie.", durationSeconds: 6000, containerExtension: "m3u8"),
            MediaItem(id: "202", title: "Desert Lights", subtitle: "Movie", kind: .movie, categoryID: "drama", category: "Adventure", playbackURL: demoURL, containerExtension: "m3u8"),
            MediaItem(id: "203", title: "The Last Frame", subtitle: "Movie", kind: .movie, categoryID: "thriller", category: "Thriller", playbackURL: demoURL, containerExtension: "m3u8")
        ],
        series: [
            MediaItem(id: "301", title: "City Stories", subtitle: "Season 1", kind: .series, categoryID: "series", category: "Series", playbackURL: demoURL),
            MediaItem(id: "302", title: "Golden Hour", subtitle: "Season 2", kind: .series, categoryID: "series", category: "Series", playbackURL: demoURL),
            MediaItem(id: "303", title: "North Gate", subtitle: "Season 1", kind: .series, categoryID: "series", category: "Series", playbackURL: demoURL)
        ],
        favorites: [
            MediaItem(id: "101", title: "Swift News", subtitle: "Favorite", kind: .live, categoryID: "news", category: "News", playbackURL: demoURL, currentProgram: epg[0], nextProgram: epg[1])
        ],
        recentlyWatchedLive: [
            MediaItem(id: "102", title: "Cinema Live", subtitle: "Recently watched", kind: .live, categoryID: "news", category: "Entertainment", playbackURL: demoURL)
        ],
        watchHistory: [
            MediaItem(id: "201", title: "Midnight Signal", subtitle: "Watched yesterday", kind: .movie, categoryID: "drama", category: "Drama", playbackURL: demoURL, progress: 0.72, containerExtension: "m3u8")
        ],
        continueWatching: [
            MediaItem(id: "movie-hero", title: "Gold Premiere", subtitle: "28% watched", kind: .movie, categoryID: "featured", category: "Featured", playbackURL: demoURL, progress: 0.28, containerExtension: "m3u8")
        ]
    )
}
