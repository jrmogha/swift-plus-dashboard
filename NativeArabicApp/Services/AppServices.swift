import Foundation

struct AppServices {
    var supabase: SupabaseServicing
    var xtream: XtreamServicing
    var credentialStore: CredentialStore
    var accountRepository: AccountRepository
    var libraryRepository: LibraryRepository
    var parentalRepository: ParentalRepository
    var titleRepository: TitleResolutionRepository
    var preferences: AppPreferences

    static func makeMock() -> AppServices {
        AppServices(
            supabase: MockSupabaseService(),
            xtream: MockXtreamService(),
            credentialStore: KeychainCredentialStore(),
            accountRepository: UserDefaultsAccountRepository(),
            libraryRepository: UserDefaultsLibraryRepository(),
            parentalRepository: UserDefaultsParentalRepository(),
            titleRepository: UserDefaultsTitleResolutionRepository(),
            preferences: UserDefaultsAppPreferences()
        )
    }

    static func makeRuntime() -> AppServices {
        if let supabaseConfig = SupabaseConfig.fromRuntime {
            return AppServices(
                supabase: SupabaseHTTPService(config: supabaseConfig),
                xtream: XtreamHTTPService(),
                credentialStore: KeychainCredentialStore(),
                accountRepository: UserDefaultsAccountRepository(),
                libraryRepository: UserDefaultsLibraryRepository(),
                parentalRepository: UserDefaultsParentalRepository(),
                titleRepository: UserDefaultsTitleResolutionRepository(),
                preferences: UserDefaultsAppPreferences()
            )
        }
        return makeMock()
    }
}

protocol TitleResolutionRepository {
    func resolvedTitle(accountID: UUID, kind: MediaKind, itemID: String) -> String?
    func saveResolvedTitle(_ title: String, accountID: UUID, kind: MediaKind, itemID: String)
    func clear(accountID: UUID)
}

final class UserDefaultsTitleResolutionRepository: TitleResolutionRepository {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func resolvedTitle(accountID: UUID, kind: MediaKind, itemID: String) -> String? {
        defaults.string(forKey: key(accountID: accountID, kind: kind, itemID: itemID))
    }

    func saveResolvedTitle(_ title: String, accountID: UUID, kind: MediaKind, itemID: String) {
        defaults.set(title, forKey: key(accountID: accountID, kind: kind, itemID: itemID))
    }

    func clear(accountID: UUID) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("swiftPlus.\(accountID.uuidString).resolvedTitle.") {
            defaults.removeObject(forKey: key)
        }
    }

    private func key(accountID: UUID, kind: MediaKind, itemID: String) -> String {
        "swiftPlus.\(accountID.uuidString).resolvedTitle.\(kind.rawValue).\(itemID)"
    }
}

protocol AccountRepository {
    func loadAccounts() -> [SavedAccount]
    func upsert(_ account: SavedAccount)
    func delete(_ id: UUID)
    func clear()
}

final class UserDefaultsAccountRepository: AccountRepository {
    private let key = "swiftPlus.savedAccounts"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadAccounts() -> [SavedAccount] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder.app.decode([SavedAccount].self, from: data)) ?? []
    }

    func upsert(_ account: SavedAccount) {
        var accounts = loadAccounts()
        if let index = accounts.firstIndex(where: { $0.id == account.id }) {
            accounts[index] = account
        } else {
            accounts.append(account)
        }
        defaults.set(try? JSONEncoder.app.encode(accounts), forKey: key)
    }

    func delete(_ id: UUID) {
        let accounts = loadAccounts().filter { $0.id != id }
        defaults.set(try? JSONEncoder.app.encode(accounts), forKey: key)
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}

protocol LibraryRepository {
    func favoriteIDs(accountID: UUID) -> Set<String>
    func toggleFavorite(itemID: String, accountID: UUID)
    func recentlyWatchedLive(accountID: UUID) -> [String]
    func recordLiveWatch(itemID: String, accountID: UUID)
    func watchHistory(accountID: UUID) -> [String]
    func recordWatch(itemID: String, accountID: UUID)
    func playbackProgress(accountID: UUID) -> [PlaybackProgress]
    func savePlaybackProgress(_ progress: PlaybackProgress, accountID: UUID)
    func clear(accountID: UUID)
}

final class UserDefaultsLibraryRepository: LibraryRepository {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func favoriteIDs(accountID: UUID) -> Set<String> {
        Set(defaults.stringArray(forKey: key("favorites", accountID)) ?? [])
    }

    func toggleFavorite(itemID: String, accountID: UUID) {
        var ids = favoriteIDs(accountID: accountID)
        if ids.contains(itemID) {
            ids.remove(itemID)
        } else {
            ids.insert(itemID)
        }
        defaults.set(Array(ids), forKey: key("favorites", accountID))
    }

    func recentlyWatchedLive(accountID: UUID) -> [String] {
        defaults.stringArray(forKey: key("recentLive", accountID)) ?? []
    }

    func recordLiveWatch(itemID: String, accountID: UUID) {
        storeRecent(itemID: itemID, key: key("recentLive", accountID), limit: 20)
    }

    func watchHistory(accountID: UUID) -> [String] {
        defaults.stringArray(forKey: key("history", accountID)) ?? []
    }

    func recordWatch(itemID: String, accountID: UUID) {
        storeRecent(itemID: itemID, key: key("history", accountID), limit: 80)
    }

    func playbackProgress(accountID: UUID) -> [PlaybackProgress] {
        guard let data = defaults.data(forKey: key("progress", accountID)) else { return [] }
        return (try? JSONDecoder.app.decode([PlaybackProgress].self, from: data)) ?? []
    }

    func savePlaybackProgress(_ progress: PlaybackProgress, accountID: UUID) {
        var values = playbackProgress(accountID: accountID).filter { $0.itemID != progress.itemID }
        values.append(progress)
        defaults.set(try? JSONEncoder.app.encode(values), forKey: key("progress", accountID))
    }

    func clear(accountID: UUID) {
        ["favorites", "recentLive", "history", "progress"].forEach {
            defaults.removeObject(forKey: key($0, accountID))
        }
    }

    private func key(_ name: String, _ accountID: UUID) -> String {
        "swiftPlus.\(accountID.uuidString).\(name)"
    }

    private func storeRecent(itemID: String, key: String, limit: Int) {
        var ids = defaults.stringArray(forKey: key) ?? []
        ids.removeAll { $0 == itemID }
        ids.insert(itemID, at: 0)
        defaults.set(Array(ids.prefix(limit)), forKey: key)
    }
}

protocol ParentalRepository {
    func settings(accountID: UUID) -> ParentalSettings
    func save(_ settings: ParentalSettings, accountID: UUID)
    func clear(accountID: UUID)
}

final class UserDefaultsParentalRepository: ParentalRepository {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func settings(accountID: UUID) -> ParentalSettings {
        guard let data = defaults.data(forKey: key(accountID)) else { return .empty }
        return (try? JSONDecoder.app.decode(ParentalSettings.self, from: data)) ?? .empty
    }

    func save(_ settings: ParentalSettings, accountID: UUID) {
        defaults.set(try? JSONEncoder.app.encode(settings), forKey: key(accountID))
    }

    func clear(accountID: UUID) {
        defaults.removeObject(forKey: key(accountID))
    }

    private func key(_ accountID: UUID) -> String {
        "swiftPlus.\(accountID.uuidString).parental"
    }
}

protocol AppPreferences {
    func loadLanguage() -> AppLanguage
    func saveLanguage(_ language: AppLanguage)
    func loadStoreActivation() -> StoreActivation?
    func saveStoreActivation(_ activation: StoreActivation)
    func clearStoreActivation()
    func loadLastAccountID() -> UUID?
    func saveLastAccountID(_ id: UUID)
    func clearLastAccount()
    func clear()
}

final class UserDefaultsAppPreferences: AppPreferences {
    private let languageKey = "swiftPlus.language"
    private let storeActivationKey = "swiftPlus.storeActivation"
    private let lastAccountKey = "swiftPlus.lastAccount"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadLanguage() -> AppLanguage {
        guard let raw = defaults.string(forKey: languageKey) else { return .preferred }
        return AppLanguage(rawValue: raw) ?? .preferred
    }

    func saveLanguage(_ language: AppLanguage) {
        defaults.set(language.rawValue, forKey: languageKey)
    }

    func loadStoreActivation() -> StoreActivation? {
        guard let data = defaults.data(forKey: storeActivationKey) else { return nil }
        return try? JSONDecoder.app.decode(StoreActivation.self, from: data)
    }

    func saveStoreActivation(_ activation: StoreActivation) {
        defaults.set(try? JSONEncoder.app.encode(activation), forKey: storeActivationKey)
    }

    func clearStoreActivation() {
        defaults.removeObject(forKey: storeActivationKey)
    }

    func loadLastAccountID() -> UUID? {
        defaults.string(forKey: lastAccountKey).flatMap(UUID.init(uuidString:))
    }

    func saveLastAccountID(_ id: UUID) {
        defaults.set(id.uuidString, forKey: lastAccountKey)
    }

    func clearLastAccount() {
        defaults.removeObject(forKey: lastAccountKey)
    }

    func clear() {
        defaults.removeObject(forKey: languageKey)
        defaults.removeObject(forKey: storeActivationKey)
        defaults.removeObject(forKey: lastAccountKey)
    }
}

extension JSONEncoder {
    static var app: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var app: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            if let date = DateFormatters.iso8601WithFractionalSeconds.date(from: value)
                ?? DateFormatters.iso8601.date(from: value)
                ?? DateFormatters.backendFractional.date(from: value)
                ?? DateFormatters.backend.date(from: value) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO8601 date.")
        }
        return decoder
    }
}

private enum DateFormatters {
    static let iso8601WithFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let iso8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static let backendFractional: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX"
        return formatter
    }()

    static let backend: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
        return formatter
    }()
}
