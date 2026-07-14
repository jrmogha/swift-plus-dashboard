import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Codable {
    case preferred
    case english
    case arabic

    var locale: Locale {
        switch self {
        case .preferred: Locale.autoupdatingCurrent
        case .english: Locale(identifier: "en")
        case .arabic: Locale(identifier: "ar")
        }
    }

    var layoutDirection: LayoutDirection {
        self == .arabic ? .rightToLeft : .leftToRight
    }
}

struct SavedAccount: Identifiable, Codable, Equatable {
    let id: UUID
    var displayName: String
    var storeID: UUID?
    var storeCode: String
    var storeName: String
    var logoURL: URL?
    var subscriptionExpiresAt: Date?
    var lastUsedAt: Date?

    init(
        id: UUID = UUID(),
        displayName: String,
        storeID: UUID? = nil,
        storeCode: String,
        storeName: String,
        logoURL: URL? = nil,
        subscriptionExpiresAt: Date? = nil,
        lastUsedAt: Date? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.storeID = storeID
        self.storeCode = storeCode
        self.storeName = storeName
        self.logoURL = logoURL
        self.subscriptionExpiresAt = subscriptionExpiresAt
        self.lastUsedAt = lastUsedAt
    }
}

struct StorePublicConfig: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var storeCode: String
    var status: StoreStatus
    var startsAt: Date
    var expiresAt: Date
    var gracePeriodEnabled: Bool
    var gracePeriodHours: Int
    var primaryColorHex: String
    var secondaryColorHex: String
    var backgroundColorHex: String
    var logoURL: URL?
    var splashURL: URL?
    var heroBannerURL: URL?
    var supportURL: URL?
    var supportWhatsApp: String?
    var supportMessage: String
    var features: StoreFeatures

    // Returned only by protected backend runtime config. Never show these in UI or logs.
    var xtreamBaseURL: URL?
    var dnsRecords: [StoreDNSRecord]? = nil

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case storeCode
        case status
        case startsAt
        case expiresAt
        case gracePeriodEnabled
        case gracePeriodHours
        case primaryColorHex
        case secondaryColorHex
        case backgroundColorHex
        case logoURL = "logoUrl"
        case splashURL = "splashUrl"
        case heroBannerURL = "heroBannerUrl"
        case supportURL = "supportUrl"
        case supportWhatsApp
        case supportMessage
        case features
        case xtreamBaseURL = "xtreamBaseUrl"
        case dnsRecords
    }

    var theme: AppTheme {
        AppTheme(
            name: name,
            primary: Color(hex: primaryColorHex),
            secondary: Color(hex: secondaryColorHex),
            background: Color(hex: backgroundColorHex)
        )
    }
}

struct StoreDNSRecord: Identifiable, Codable, Equatable {
    let id: UUID
    var internalName: String?
    var baseURL: URL
    var priority: Int
    var healthStatus: String?

    enum CodingKeys: String, CodingKey {
        case id
        case internalName
        case baseURL = "baseUrl"
        case priority
        case healthStatus
    }
}

enum StoreStatus: String, Codable {
    case active
    case disabled
    case expired
}

enum StoreAccessState: String, Codable {
    case allowed
    case grace
    case blocked
}

struct StoreRuntimeContext: Codable, Equatable {
    var store: StorePublicConfig
    var access: StoreAccessState
    var reason: StoreBlockReason?
    var announcements: [Announcement]
    var activationToken: String?
}

enum StoreBlockReason: String, Codable {
    case invalidCode = "invalid_code"
    case notFound = "not_found"
    case expired
    case disabled
    case maintenance
    case invalidActivationToken = "invalid_activation_token"
    case serviceNotConfigured = "service_not_configured"
}

struct StoreActivation: Codable, Equatable {
    var storeID: UUID
    var storeCode: String
    var storeName: String
    var logoURL: URL?
    var primaryColorHex: String
    var secondaryColorHex: String
    var backgroundColorHex: String
    var supportURL: URL?
    var supportWhatsApp: String?
    var supportMessage: String
    var expiresAt: Date

    init(store: StorePublicConfig) {
        storeID = store.id
        storeCode = store.storeCode
        storeName = store.name
        logoURL = store.logoURL
        primaryColorHex = store.primaryColorHex
        secondaryColorHex = store.secondaryColorHex
        backgroundColorHex = store.backgroundColorHex
        supportURL = store.supportURL
        supportWhatsApp = store.supportWhatsApp
        supportMessage = store.supportMessage
        expiresAt = store.expiresAt
    }

    var theme: AppTheme {
        AppTheme(
            name: storeName,
            primary: Color(hex: primaryColorHex),
            secondary: Color(hex: secondaryColorHex),
            background: Color(hex: backgroundColorHex)
        )
    }
}

struct StoreFeatures: Codable, Equatable {
    var liveEnabled: Bool
    var moviesEnabled: Bool
    var seriesEnabled: Bool
    var favoritesEnabled: Bool
    var continueWatchingEnabled: Bool
    var parentalControlsEnabled: Bool
    var airplayEnabled: Bool
    var pictureInPictureEnabled: Bool
}

struct Announcement: Identifiable, Codable, Equatable {
    let id: UUID
    var type: AnnouncementType
    var title: String
    var body: String
    var imageURL: URL?
    var destinationURL: URL?
    var isActive: Bool
    var tickerDurationSeconds: Int
}

enum AnnouncementType: String, Codable {
    case popup
    case ticker
}

struct MediaCategory: Identifiable, Codable, Equatable, Hashable {
    var id: String
    var name: String
    var kind: MediaKind
    var isAdult: Bool
    var renderOccurrence: Int?
}

extension MediaCategory {
    var libraryKey: String {
        "\(kind.rawValue):\(id)"
    }

    var renderKey: String {
        "\(libraryKey):\(renderOccurrence ?? 0)"
    }
}

struct MediaItem: Identifiable, Codable, Equatable, Hashable {
    let id: String
    var title: String
    var subtitle: String
    var kind: MediaKind
    var categoryID: String
    var category: String
    var artworkURL: URL? = nil
    var backdropURL: URL? = nil
    var playbackURL: URL
    var progress: Double
    var year: String?
    var rating: String?
    var plot: String?
    var durationSeconds: Int?
    var containerExtension: String?
    var currentProgram: EPGProgram?
    var nextProgram: EPGProgram?
    var renderOccurrence: Int?

    init(
        id: String = UUID().uuidString,
        title: String,
        subtitle: String,
        kind: MediaKind,
        categoryID: String = "featured",
        category: String,
        artworkURL: URL? = nil,
        backdropURL: URL? = nil,
        playbackURL: URL,
        progress: Double = 0,
        year: String? = nil,
        rating: String? = nil,
        plot: String? = nil,
        durationSeconds: Int? = nil,
        containerExtension: String? = nil,
        currentProgram: EPGProgram? = nil,
        nextProgram: EPGProgram? = nil,
        renderOccurrence: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.categoryID = categoryID
        self.category = category
        self.artworkURL = artworkURL
        self.backdropURL = backdropURL
        self.playbackURL = playbackURL
        self.progress = progress
        self.year = year
        self.rating = rating
        self.plot = plot
        self.durationSeconds = durationSeconds
        self.containerExtension = containerExtension
        self.currentProgram = currentProgram
        self.nextProgram = nextProgram
        self.renderOccurrence = renderOccurrence
    }
}

extension MediaItem {
    var libraryKey: String {
        "\(kind.rawValue):\(categoryID):\(id):\(renderOccurrence ?? 0)"
    }

    var legacyTypedLibraryKey: String {
        "\(kind.rawValue):\(id)"
    }

    var categoryLibraryKey: String {
        "\(kind.rawValue):\(categoryID)"
    }

    var legacyLibraryKey: String {
        id
    }

    var renderKey: String {
        libraryKey
    }
}

enum MediaKind: String, Codable, Hashable {
    case live
    case movie
    case series
    case episode
}

struct EPGProgram: Identifiable, Codable, Equatable, Hashable {
    var id: String
    var title: String
    var description: String?
    var startsAt: Date
    var endsAt: Date
}

struct SeriesDetails: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var plot: String?
    var artworkURL: URL?
    var seasons: [Season]
}

struct Season: Identifiable, Codable, Equatable {
    var id: String
    var number: Int
    var title: String
    var episodes: [Episode]
}

struct Episode: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var episodeNumber: Int
    var seasonNumber: Int
    var plot: String?
    var durationSeconds: Int?
    var playbackURL: URL
    var containerExtension: String?
    var artworkURL: URL?
    var renderOccurrence: Int?

    var renderKey: String {
        "\(seasonNumber):\(episodeNumber):\(id):\(renderOccurrence ?? 0)"
    }
}

struct CatalogSnapshot: Codable, Equatable {
    var hero: MediaItem
    var liveCategories: [MediaCategory]
    var movieCategories: [MediaCategory]
    var seriesCategories: [MediaCategory]
    var live: [MediaItem]
    var movies: [MediaItem]
    var series: [MediaItem]
    var favorites: [MediaItem]
    var recentlyWatchedLive: [MediaItem]
    var watchHistory: [MediaItem]
    var continueWatching: [MediaItem]

    var all: [MediaItem] {
        live + movies + series
    }
}

struct IPTVCredentials: Codable, Equatable {
    var username: String
    var password: String
}

struct XtreamAccountInfo: Codable, Equatable {
    var username: String
    var status: String
    var expiresAt: Date?
    var activeConnections: Int?
    var maxConnections: Int?
    var allowedOutputFormats: [String]
    var timezone: String?
}

struct PlaybackProgress: Codable, Equatable {
    var itemID: String
    var positionSeconds: Double
    var durationSeconds: Double
    var updatedAt: Date

    var fraction: Double {
        guard durationSeconds > 0 else { return 0 }
        return min(max(positionSeconds / durationSeconds, 0), 1)
    }
}

struct ParentalSettings: Codable, Equatable {
    var pinHash: String?
    var lockedCategoryIDs: Set<String>
    var hiddenCategoryIDs: Set<String>
    var hideAdultCategories: Bool

    static let empty = ParentalSettings(
        pinHash: nil,
        lockedCategoryIDs: [],
        hiddenCategoryIDs: [],
        hideAdultCategories: true
    )
}

struct PlayerControlsState: Equatable {
    var isVisible = true
    var isPlaying = false
    var hasFailure = false

    var canAutoHide: Bool {
        isPlaying && !hasFailure
    }

    mutating func playbackStarted() {
        isPlaying = true
        hasFailure = false
        isVisible = true
    }

    mutating func playbackPaused() {
        isPlaying = false
        isVisible = true
    }

    mutating func playbackFailed() {
        isPlaying = false
        hasFailure = true
        isVisible = true
    }

    mutating func toggleVisibility() {
        isVisible.toggle()
    }

    mutating func autoHideIfAllowed() {
        if canAutoHide {
            isVisible = false
        }
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case live
    case movies
    case series
    case settings

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .home: "home.title"
        case .live: "live.title"
        case .movies: "movies.title"
        case .series: "series.title"
        case .settings: "settings.title"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .live: "dot.radiowaves.left.and.right"
        case .movies: "film.fill"
        case .series: "rectangle.stack.fill"
        case .settings: "gearshape.fill"
        }
    }

    var route: AppRoute {
        switch self {
        case .home: .home
        case .live: .live
        case .movies: .movies
        case .series: .series
        case .settings: .settings
        }
    }
}

extension String {
    var normalizedStoreCode: String {
        trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    var looksAdultCategory: Bool {
        let lowercased = localizedLowercase
        return ["adult", "xxx", "18+", "للكبار", "اباح"].contains { lowercased.contains($0) }
    }
}
