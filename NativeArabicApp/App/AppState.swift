import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var language: AppLanguage = .preferred
    @Published var route: AppRoute = .splash
    @Published var accounts: [SavedAccount] = []
    @Published var selectedAccount: SavedAccount?
    @Published var storeActivation: StoreActivation?
    @Published var storeContext: StoreRuntimeContext?
    @Published var catalog = MockCatalog.sample
    @Published var accountInfo: XtreamAccountInfo?
    @Published var parentalSettings = ParentalSettings.empty
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var graceWarning: String?
    @Published var activeAnnouncement: Announcement?
    @Published var playerReturnRoute: AppRoute = .home
    @Published var isPlayerFullscreen = false

    let services: AppServices

    init(services: AppServices) {
        self.services = services
    }

    func bootstrap() async {
        isLoading = true
        defer { isLoading = false }
        language = services.preferences.loadLanguage()
        accounts = services.accountRepository.loadAccounts()
        storeActivation = services.preferences.loadStoreActivation()

        guard language != .preferred else {
            route = .language
            return
        }

        if let activation = storeActivation {
            await revalidateStoreActivation(activation)
            if route == .expired || route == .storeActivation { return }
        } else {
            route = .storeActivation
            return
        }

        if let lastID = services.preferences.loadLastAccountID(),
           let account = accounts.first(where: { $0.id == lastID }) {
            await selectAccount(account)
        } else {
            route = accounts.isEmpty ? .addAccount : .accounts
        }
    }

    func chooseLanguage(_ newLanguage: AppLanguage) {
        language = newLanguage
        services.preferences.saveLanguage(newLanguage)
        route = storeActivation == nil ? .storeActivation : (accounts.isEmpty ? .addAccount : .accounts)
    }

    func activateStore(code: String) async {
        isLoading = true
        errorMessage = nil
        graceWarning = nil
        defer { isLoading = false }

        do {
            let validation = try await services.supabase.validateStoreCode(code)
            if validation.access == .blocked {
                storeContext = StoreRuntimeContext(
                    store: validation.store,
                    access: validation.access,
                    reason: validation.reason ?? blockReason(for: validation.store),
                    announcements: validation.announcements
                )
                route = .expired
                return
            }

            guard let token = validation.activationToken else {
                throw StoreValidationError.backendUnavailable
            }
            let runtimeStore = try await services.supabase.getStoreRuntimeConfig(
                storeID: validation.store.id,
                activationToken: token
            )
            let runtimeContext = StoreRuntimeContext(
                store: runtimeStore,
                access: validation.access,
                reason: validation.reason,
                announcements: validation.announcements,
                activationToken: token
            )
            let activation = StoreActivation(store: runtimeStore)
            services.preferences.saveStoreActivation(activation)
            storeActivation = activation
            storeContext = runtimeContext
            graceWarning = validation.access == .grace ? runtimeStore.supportMessage : nil
            activeAnnouncement = validation.announcements.first(where: \.isActive)
            route = accounts.isEmpty ? .addAccount : .accounts
        } catch StoreValidationError.invalidCode {
            errorMessage = localized("store_code.error.invalid")
        } catch {
            errorMessage = localized("store_code.error.network")
        }
    }

    func addAccount(displayName: String, username: String, password: String) async {
        guard let activation = storeActivation else {
            route = .storeActivation
            return
        }

        await authenticate(
            account: SavedAccount(
                displayName: displayName,
                storeID: activation.storeID,
                storeCode: activation.storeCode,
                storeName: activation.storeName,
                logoURL: activation.logoURL,
                subscriptionExpiresAt: activation.expiresAt
            ),
            username: username,
            password: password
        )
    }

    func authenticate(account: SavedAccount, username: String, password: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let runtimeContext = try await runtimeContextForAccount(account)
            guard runtimeContext.access != .blocked else {
                storeContext = runtimeContext
                route = .expired
                return
            }
            let runtimeStore = runtimeContext.store

            var saved = account
            saved.storeID = runtimeStore.id
            saved.storeCode = runtimeStore.storeCode
            saved.storeName = runtimeStore.name
            saved.logoURL = runtimeStore.logoURL
            saved.subscriptionExpiresAt = runtimeStore.expiresAt
            saved.lastUsedAt = Date()

            let credentials = IPTVCredentials(username: username, password: password)
            accountInfo = try await services.xtream.authenticate(credentials: credentials, store: runtimeStore)

            try services.credentialStore.saveCredentials(
                username: username,
                password: password,
                accountID: saved.id
            )

            services.accountRepository.upsert(saved)
            services.preferences.saveLastAccountID(saved.id)
            accounts = services.accountRepository.loadAccounts()
            selectedAccount = saved
            storeContext = runtimeContext
            persistActivation(runtimeStore)
            graceWarning = runtimeContext.access == .grace ? runtimeStore.supportMessage : nil
            activeAnnouncement = runtimeContext.announcements.first(where: \.isActive)
            if let expiry = accountInfo?.expiresAt {
                saved.subscriptionExpiresAt = expiry
                services.accountRepository.upsert(saved)
                accounts = services.accountRepository.loadAccounts()
                selectedAccount = saved
            }
            parentalSettings = services.parentalRepository.settings(accountID: saved.id)
            catalog = try await preparedCatalog(credentials: credentials, store: runtimeStore, accountID: saved.id)
            route = .home
            startTitleEnrichment(credentials: credentials, store: runtimeStore, accountID: saved.id)
        } catch {
            errorMessage = userFacingError(for: error)
        }
    }

    func selectAccount(_ account: SavedAccount) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let runtimeContext = try await runtimeContextForAccount(account)
            guard runtimeContext.access != .blocked else {
                selectedAccount = account
                storeContext = runtimeContext
                route = .expired
                return
            }
            let runtimeStore = runtimeContext.store

            let credentials = try services.credentialStore.credentials(for: account.id)
            var updated = account
            updated.storeID = runtimeStore.id
            updated.storeCode = runtimeStore.storeCode
            updated.storeName = runtimeStore.name
            updated.logoURL = runtimeStore.logoURL
            updated.subscriptionExpiresAt = runtimeStore.expiresAt
            updated.lastUsedAt = Date()
            services.accountRepository.upsert(updated)
            services.preferences.saveLastAccountID(updated.id)
            accounts = services.accountRepository.loadAccounts()
            selectedAccount = updated
            storeContext = runtimeContext
            persistActivation(runtimeStore)
            graceWarning = runtimeContext.access == .grace ? runtimeStore.supportMessage : nil
            activeAnnouncement = runtimeContext.announcements.first(where: \.isActive)
            accountInfo = try await services.xtream.authenticate(credentials: credentials, store: runtimeStore)
            if let expiry = accountInfo?.expiresAt {
                updated.subscriptionExpiresAt = expiry
                services.accountRepository.upsert(updated)
                accounts = services.accountRepository.loadAccounts()
                selectedAccount = updated
            }
            parentalSettings = services.parentalRepository.settings(accountID: updated.id)
            catalog = try await preparedCatalog(credentials: credentials, store: runtimeStore, accountID: updated.id)
            route = .home
            startTitleEnrichment(credentials: credentials, store: runtimeStore, accountID: updated.id)
        } catch {
            errorMessage = userFacingError(for: error)
            route = .credentials(account)
        }
    }

    func updateDisplayName(_ account: SavedAccount, name: String) {
        var edited = account
        edited.displayName = name
        services.accountRepository.upsert(edited)
        accounts = services.accountRepository.loadAccounts()
        if selectedAccount?.id == account.id {
            selectedAccount = edited
        }
    }

    func deleteAccount(_ account: SavedAccount) {
        services.credentialStore.deleteCredentials(accountID: account.id)
        services.accountRepository.delete(account.id)
        services.libraryRepository.clear(accountID: account.id)
        services.parentalRepository.clear(accountID: account.id)
        services.titleRepository.clear(accountID: account.id)
        accounts = services.accountRepository.loadAccounts()
        if selectedAccount?.id == account.id {
            selectedAccount = nil
            route = accounts.isEmpty ? .addAccount : .accounts
        }
    }

    func logout() {
        selectedAccount = nil
        storeContext = nil
        isPlayerFullscreen = false
        services.preferences.clearLastAccount()
        route = .accounts
    }

    func clearAllLocalData() {
        accounts.forEach { services.credentialStore.deleteCredentials(accountID: $0.id) }
        accounts.forEach { services.libraryRepository.clear(accountID: $0.id) }
        accounts.forEach { services.parentalRepository.clear(accountID: $0.id) }
        accounts.forEach { services.titleRepository.clear(accountID: $0.id) }
        services.accountRepository.clear()
        services.preferences.clear()
        accounts = []
        selectedAccount = nil
        storeContext = nil
        storeActivation = nil
        isPlayerFullscreen = false
        route = .language
    }

    func selectTab(_ tab: AppTab) {
        isPlayerFullscreen = false
        route = tab.route
    }

    func openPlayer(for item: MediaItem, returnRoute: AppRoute) async {
        errorMessage = nil
        do {
            let playable = try resolvedPlayableItem(item)
            debugLogPlaybackAttempt(item: playable, urlConstructed: true)
            playerReturnRoute = returnRoute.primaryTabRoute
            route = .player(playable)
        } catch {
            debugLogPlaybackAttempt(item: item, urlConstructed: false)
            errorMessage = userFacingPlaybackError(for: error)
        }
    }

    func closePlayer() {
        isPlayerFullscreen = false
        route = playerReturnRoute.primaryTabRoute
    }

    func setPlayerFullscreen(_ enabled: Bool) {
        isPlayerFullscreen = enabled
    }

    func debugLogTap(page: String, item: MediaItem, action: String) {
        #if DEBUG
        print("TAP_DIAGNOSTIC page=\(page) kind=\(item.kind.rawValue) sourceID=\(item.id) action=\(action)")
        #endif
    }

    func detailsForMovie(_ item: MediaItem) async -> MediaItem {
        guard let selectedAccount else { return item }
        do {
            let credentials = try services.credentialStore.credentials(for: selectedAccount.id)
            let runtimeContext = try await runtimeContextForAccount(selectedAccount)
            var detailed = try await services.xtream.movieDetails(movieID: item.id, credentials: credentials, store: runtimeContext.store)
            if detailed.title == String(localized: "movies.title") || detailed.title.isEmpty {
                detailed.title = item.title
            }
            detailed.categoryID = item.categoryID
            detailed.category = item.category
            if detailed.subtitle == String(localized: "movies.title") || detailed.subtitle.isEmpty {
                detailed.subtitle = item.subtitle
            }
            if detailed.artworkURL == nil {
                detailed.artworkURL = item.artworkURL
            }
            if detailed.backdropURL == nil {
                detailed.backdropURL = item.backdropURL
            }
            if detailed.containerExtension == nil {
                detailed.containerExtension = item.containerExtension
            }
            detailed.renderOccurrence = item.renderOccurrence
            return detailed
        } catch {
            return item
        }
    }

    func detailsForSeries(_ item: MediaItem) async throws -> SeriesDetails {
        guard let selectedAccount else { throw CredentialStoreError.missing }
        let credentials = try services.credentialStore.credentials(for: selectedAccount.id)
        let runtimeContext = try await runtimeContextForAccount(selectedAccount)
        return try await services.xtream.seriesDetails(seriesID: item.id, credentials: credentials, store: runtimeContext.store)
    }

    func mediaItem(for episode: Episode, series: SeriesDetails) -> MediaItem {
        MediaItem(
            id: episode.id,
            title: episode.title,
            subtitle: "\(series.title) • \(localized("series.season")) \(episode.seasonNumber) • \(localized("series.episode")) \(episode.episodeNumber)",
            kind: .episode,
            categoryID: series.id,
            category: series.title,
            artworkURL: episode.artworkURL ?? series.artworkURL,
            backdropURL: series.artworkURL,
            playbackURL: episode.playbackURL,
            progress: 0,
            plot: episode.plot,
            durationSeconds: episode.durationSeconds,
            containerExtension: episode.containerExtension,
            renderOccurrence: episode.renderOccurrence
        )
    }

    private func revalidateStoreActivation(_ activation: StoreActivation) async {
        do {
            let validation = try await services.supabase.validateStoreCode(activation.storeCode)
            if validation.access == .blocked {
                storeContext = validation
                route = .expired
                return
            }
            guard let token = validation.activationToken else {
                throw StoreValidationError.backendUnavailable
            }
            let runtimeStore = try await services.supabase.getStoreRuntimeConfig(
                storeID: validation.store.id,
                activationToken: token
            )
            let context = StoreRuntimeContext(
                store: runtimeStore,
                access: validation.access,
                reason: validation.reason,
                announcements: validation.announcements,
                activationToken: token
            )
            storeContext = context
            persistActivation(runtimeStore)
        } catch {
            storeContext = nil
            errorMessage = localized("store_code.error.network")
            route = .storeActivation
        }
    }

    private func runtimeContextForAccount(_ account: SavedAccount) async throws -> StoreRuntimeContext {
        let validation = try await services.supabase.validateStoreCode(account.storeCode)
        if validation.access == .blocked {
            return validation
        }
        guard let token = validation.activationToken else {
            throw StoreValidationError.backendUnavailable
        }
        let runtimeStore = try await services.supabase.getStoreRuntimeConfig(
            storeID: validation.store.id,
            activationToken: token
        )
        return StoreRuntimeContext(
            store: runtimeStore,
            access: validation.access,
            reason: validation.reason,
            announcements: validation.announcements,
            activationToken: token
        )
    }

    private func persistActivation(_ runtimeStore: StorePublicConfig) {
        let activation = StoreActivation(store: runtimeStore)
        services.preferences.saveStoreActivation(activation)
        storeActivation = activation
    }

    private func resolvedPlayableItem(_ item: MediaItem) throws -> MediaItem {
        guard let selectedAccount else { throw CredentialStoreError.missing }
        let credentials = try services.credentialStore.credentials(for: selectedAccount.id)
        guard let runtimeStore = storeContext?.store else { throw XtreamError.missingRuntimeHost }
        var playable = item
        playable.playbackURL = try services.xtream.streamURL(for: item, credentials: credentials, store: runtimeStore)
        return playable
    }

    private func accessState(for store: StorePublicConfig, now: Date = Date()) -> StoreAccessState {
        guard store.status == .active else { return .blocked }
        if now <= store.expiresAt { return .allowed }
        let graceEnd = Calendar.current.date(byAdding: .hour, value: store.gracePeriodHours, to: store.expiresAt) ?? store.expiresAt
        if store.gracePeriodEnabled && now <= graceEnd { return .grace }
        return .blocked
    }

    private func blockReason(for store: StorePublicConfig, now: Date = Date()) -> StoreBlockReason? {
        if store.status == .disabled { return .disabled }
        if store.status == .expired { return .expired }
        return accessState(for: store, now: now) == .blocked ? .expired : nil
    }

    private func userFacingError(for error: Error) -> String {
        if let credentialError = error as? CredentialStoreError {
            switch credentialError {
            case .missing:
                return localized("error.credentials_required")
            case .invalidData, .keychain:
                return localized("error.credential_storage")
            }
        }

        if let xtreamError = error as? XtreamError {
            switch xtreamError {
            case .missingRuntimeHost:
                return localized("error.service_host_missing")
            case .authenticationFailed:
                return localized("error.account_authentication")
            case .accountExpired:
                return localized("error.account_expired")
            case .accountDisabled:
                return localized("error.account_disabled")
            case .emptyResponse:
                return localized("error.service_empty_response")
            case .htmlResponse:
                return localized("error.service_html_response")
            case .invalidResponse:
                return localized("error.service_malformed_response")
            case .timeout:
                return localized("error.service_timeout")
            case .networkFailure:
                return localized("error.network_failure")
            case .server:
                return localized("error.service_unavailable")
            }
        }

        if let supabaseError = error as? SupabaseServiceError {
            switch supabaseError {
            case .httpStatus(_, let reason) where reason == "service_not_configured":
                return localized("error.service_host_missing")
            default:
                return localized("error.service_backend")
            }
        }

        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .appTransportSecurityRequiresSecureConnection:
                return localized("error.network_failure")
            default:
                return localized("error.service_unavailable")
            }
        }

        return localized("error.service_unavailable")
    }

    private func userFacingPlaybackError(for error: Error) -> String {
        if let xtreamError = error as? XtreamError {
            switch xtreamError {
            case .missingRuntimeHost, .invalidResponse:
                return localized("error.playback_malformed")
            case .authenticationFailed, .accountExpired, .accountDisabled:
                return localized("error.playback_rejected")
            case .emptyResponse, .htmlResponse, .server:
                return localized("error.playback_unavailable")
            case .timeout, .networkFailure:
                return localized("error.network_failure")
            }
        }
        if error is CredentialStoreError {
            return localized("error.credentials_required")
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .appTransportSecurityRequiresSecureConnection:
                return localized("error.network_failure")
            default:
                return localized("error.playback_unavailable")
            }
        }
        return localized("error.playback_unavailable")
    }

    private func localized(_ key: String) -> String {
        let localeCode = language == .arabic ? "ar" : "en"
        guard
            let path = Bundle.main.path(forResource: localeCode, ofType: "lproj"),
            let bundle = Bundle(path: path)
        else {
            return String(localized: String.LocalizationValue(key))
        }
        return NSLocalizedString(key, bundle: bundle, comment: "")
    }

    func toggleFavorite(_ item: MediaItem) {
        guard let accountID = selectedAccount?.id else { return }
        services.libraryRepository.toggleFavorite(itemID: item.libraryKey, accountID: accountID)
        applyLocalLibraryState(accountID: accountID)
    }

    func recordPlaybackStart(_ item: MediaItem) {
        guard let accountID = selectedAccount?.id else { return }
        if item.kind == .live {
            services.libraryRepository.recordLiveWatch(itemID: item.libraryKey, accountID: accountID)
        }
        services.libraryRepository.recordWatch(itemID: item.libraryKey, accountID: accountID)
        applyLocalLibraryState(accountID: accountID)
    }

    func savePlaybackProgress(item: MediaItem, position: Double, duration: Double) {
        guard let accountID = selectedAccount?.id else { return }
        services.libraryRepository.savePlaybackProgress(
            PlaybackProgress(itemID: item.libraryKey, positionSeconds: position, durationSeconds: duration, updatedAt: Date()),
            accountID: accountID
        )
        applyLocalLibraryState(accountID: accountID)
    }

    func updateParentalSettings(_ settings: ParentalSettings) {
        guard let accountID = selectedAccount?.id else { return }
        parentalSettings = settings
        services.parentalRepository.save(settings, accountID: accountID)
        applyLocalLibraryState(accountID: accountID)
    }

    private func preparedCatalog(credentials: IPTVCredentials, store: StorePublicConfig, accountID: UUID) async throws -> CatalogSnapshot {
        var snapshot = try await services.xtream.loadCatalog(credentials: credentials, store: store)
        snapshot = applyCachedResolvedTitles(to: snapshot, accountID: accountID)
        snapshot = normalizedRenderIdentities(snapshot)
        Self.debugLogCatalogLoaded(snapshot)
        snapshot = applyParentalFiltering(snapshot)
        return applyLocalLibraryState(to: snapshot, accountID: accountID)
    }

    private func startTitleEnrichment(credentials: IPTVCredentials, store: StorePublicConfig, accountID: UUID) {
        let baseSnapshot = catalog
        let categoryTitleKeys = Self.categoryTitleKeys(in: baseSnapshot)
        let suspicious = suspiciousTitleItems(in: baseSnapshot, categoryTitleKeys: categoryTitleKeys)
        Self.debugLogTitleEnrichmentPlan(suspicious)
        guard !suspicious.movies.isEmpty || !suspicious.series.isEmpty || !suspicious.live.isEmpty else { return }

        let liveUpdates = suspicious.live.compactMap { item -> TitleResolutionUpdate? in
            let title = localized("media.unknown_channel")
            guard item.title != title else { return nil }
            return TitleResolutionUpdate(item: item, title: title, source: "unknown", persist: false)
        }
        if !liveUpdates.isEmpty {
            applyTitleResolutionUpdates(liveUpdates, accountID: accountID)
        }

        Task { @MainActor in
            await fetchMovieTitleUpdates(
                suspicious.movies,
                credentials: credentials,
                store: store,
                accountID: accountID,
                categoryTitleKeys: categoryTitleKeys
            )
            await fetchSeriesTitleUpdates(
                suspicious.series,
                credentials: credentials,
                store: store,
                accountID: accountID,
                categoryTitleKeys: categoryTitleKeys
            )
        }
    }

    private func applyCachedResolvedTitles(to snapshot: CatalogSnapshot, accountID: UUID) -> CatalogSnapshot {
        var snapshot = snapshot
        let categoryTitleKeys = Self.categoryTitleKeys(in: snapshot)
        func resolve(_ item: MediaItem) -> MediaItem {
            guard let cached = services.titleRepository.resolvedTitle(accountID: accountID, kind: item.kind, itemID: item.id),
                  !cached.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  item.title != cached,
                  !categoryTitleKeys.contains(Self.titleComparisonKey(cached))
            else { return item }
            var item = item
            item.title = cached
            return item
        }
        snapshot.movies = snapshot.movies.map(resolve)
        snapshot.series = snapshot.series.map(resolve)
        return snapshot
    }

    private struct SuspiciousTitleItems {
        var live: [MediaItem] = []
        var movies: [MediaItem] = []
        var series: [MediaItem] = []
    }

    private struct TitleResolutionUpdate {
        var item: MediaItem
        var title: String
        var source: String
        var persist: Bool
    }

    private func suspiciousTitleItems(in snapshot: CatalogSnapshot, categoryTitleKeys: Set<String>) -> SuspiciousTitleItems {
        func isSuspicious(_ item: MediaItem) -> Bool {
            let titleKey = Self.titleComparisonKey(item.title)
            guard !titleKey.isEmpty else { return true }
            if titleKey == Self.titleComparisonKey(localized("media.untitled")) { return true }
            if categoryTitleKeys.contains(titleKey) { return true }
            return false
        }

        return SuspiciousTitleItems(
            live: snapshot.live.filter(isSuspicious),
            movies: snapshot.movies.filter(isSuspicious),
            series: snapshot.series.filter(isSuspicious)
        )
    }

    private func fetchMovieTitleUpdates(_ items: [MediaItem], credentials: IPTVCredentials, store: StorePublicConfig, accountID: UUID, categoryTitleKeys: Set<String>) async {
        await fetchTitleUpdates(items, limit: 8, batchSize: 24) { item in
            if let cached = self.services.titleRepository.resolvedTitle(accountID: accountID, kind: .movie, itemID: item.id),
               !categoryTitleKeys.contains(Self.titleComparisonKey(cached)) {
                return TitleResolutionUpdate(item: item, title: cached, source: "cache", persist: false)
            }
            let detailed = try await self.services.xtream.movieDetails(movieID: item.id, credentials: credentials, store: store)
            return self.resolvedUpdate(from: detailed.title, source: "get_vod_info.info.name", item: item, categoryTitleKeys: categoryTitleKeys)
        } apply: { updates in
            self.applyTitleResolutionUpdates(updates, accountID: accountID)
        }
    }

    private func fetchSeriesTitleUpdates(_ items: [MediaItem], credentials: IPTVCredentials, store: StorePublicConfig, accountID: UUID, categoryTitleKeys: Set<String>) async {
        await fetchTitleUpdates(items, limit: 8, batchSize: 24) { item in
            if let cached = self.services.titleRepository.resolvedTitle(accountID: accountID, kind: .series, itemID: item.id),
               !categoryTitleKeys.contains(Self.titleComparisonKey(cached)) {
                return TitleResolutionUpdate(item: item, title: cached, source: "cache", persist: false)
            }
            let details = try await self.services.xtream.seriesDetails(seriesID: item.id, credentials: credentials, store: store)
            return self.resolvedUpdate(from: details.title, source: "get_series_info.info.name", item: item, categoryTitleKeys: categoryTitleKeys)
        } apply: { updates in
            self.applyTitleResolutionUpdates(updates, accountID: accountID)
        }
    }

    private func fetchTitleUpdates(
        _ items: [MediaItem],
        limit: Int,
        batchSize: Int,
        resolver: @escaping (MediaItem) async throws -> TitleResolutionUpdate?,
        apply: @escaping ([TitleResolutionUpdate]) -> Void
    ) async {
        guard limit > 0, batchSize > 0 else { return }
        var iterator = items.makeIterator()
        var pendingItems: [MediaItem] = []
        pendingItems.reserveCapacity(batchSize)

        func drainBatch(_ batch: [MediaItem]) async -> [TitleResolutionUpdate] {
            var results: [TitleResolutionUpdate] = []
            var iterator = batch.makeIterator()

            await withTaskGroup(of: TitleResolutionUpdate?.self) { group in
                var active = 0
                while active < limit, let item = iterator.next() {
                    active += 1
                    group.addTask { try? await resolver(item) }
                }
                while let update = await group.next() {
                    active -= 1
                    if let update { results.append(update) }
                    if let item = iterator.next() {
                        active += 1
                        group.addTask { try? await resolver(item) }
                    }
                }
            }
            return results
        }

        while let item = iterator.next() {
            pendingItems.append(item)
            if pendingItems.count == batchSize {
                let updates = await drainBatch(pendingItems)
                if !updates.isEmpty { apply(updates) }
                pendingItems.removeAll(keepingCapacity: true)
            }
        }
        if !pendingItems.isEmpty {
            let updates = await drainBatch(pendingItems)
            if !updates.isEmpty { apply(updates) }
        }
    }

    private func resolvedUpdate(from title: String, source: String, item: MediaItem, categoryTitleKeys: Set<String>) -> TitleResolutionUpdate? {
        let resolved = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !resolved.isEmpty else { return nil }
        guard Self.titleComparisonKey(resolved) != Self.titleComparisonKey(item.title) else { return nil }
        guard !categoryTitleKeys.contains(Self.titleComparisonKey(resolved)) else {
            Self.debugLogRejectedCategoryTitleUpdate(kind: item.kind, itemID: item.id, source: source)
            return nil
        }
        return TitleResolutionUpdate(item: item, title: resolved, source: source, persist: true)
    }

    private func applyTitleResolutionUpdates(_ updates: [TitleResolutionUpdate], accountID: UUID) {
        guard !updates.isEmpty else { return }
        for update in updates where update.persist {
            services.titleRepository.saveResolvedTitle(update.title, accountID: accountID, kind: update.item.kind, itemID: update.item.id)
        }
        var snapshot = catalog
        snapshot.hero = updatedItem(snapshot.hero, updates: updates)
        snapshot.live = snapshot.live.map { updatedItem($0, updates: updates) }
        snapshot.movies = snapshot.movies.map { updatedItem($0, updates: updates) }
        snapshot.series = snapshot.series.map { updatedItem($0, updates: updates) }
        snapshot.favorites = snapshot.favorites.map { updatedItem($0, updates: updates) }
        snapshot.recentlyWatchedLive = snapshot.recentlyWatchedLive.map { updatedItem($0, updates: updates) }
        snapshot.watchHistory = snapshot.watchHistory.map { updatedItem($0, updates: updates) }
        snapshot.continueWatching = snapshot.continueWatching.map { updatedItem($0, updates: updates) }
        catalog = applyLocalLibraryState(to: applyParentalFiltering(snapshot), accountID: accountID)
        Self.debugLogTitleEnrichmentApplied(updates)
    }

    private func updatedItem(_ item: MediaItem, updates: [TitleResolutionUpdate]) -> MediaItem {
        guard let update = updates.first(where: { $0.item.kind == item.kind && $0.item.id == item.id && $0.item.categoryID == item.categoryID }) else {
            return item
        }
        var item = item
        item.title = update.title
        return item
    }

    private static func titleComparisonKey(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func categoryTitleKeys(in snapshot: CatalogSnapshot) -> Set<String> {
        Set((snapshot.liveCategories + snapshot.movieCategories + snapshot.seriesCategories)
            .map(\.name)
            .map(titleComparisonKey)
            .filter { !$0.isEmpty })
    }

    private static func debugLogTitleEnrichmentPlan(_ items: SuspiciousTitleItems) {
        #if DEBUG
        print("TITLE_RESOLUTION_DIAGNOSTIC stage=plan liveSuspicious=\(items.live.count) movieSuspicious=\(items.movies.count) seriesSuspicious=\(items.series.count)")
        #endif
    }

    private static func debugLogTitleEnrichmentApplied(_ updates: [TitleResolutionUpdate]) {
        #if DEBUG
        let movieCount = updates.filter { $0.item.kind == .movie }.count
        let seriesCount = updates.filter { $0.item.kind == .series }.count
        let liveCount = updates.filter { $0.item.kind == .live }.count
        let sources = Set(updates.map(\.source)).sorted().joined(separator: ",")
        print("TITLE_RESOLUTION_DIAGNOSTIC stage=applied liveUpdates=\(liveCount) movieUpdates=\(movieCount) seriesUpdates=\(seriesCount) sources=[\(sources)]")
        #endif
    }

    private static func debugLogRejectedCategoryTitleUpdate(kind: MediaKind, itemID: String, source: String) {
        #if DEBUG
        print("TITLE_RESOLUTION_DIAGNOSTIC stage=rejected_category_title kind=\(kind.rawValue) itemID=\(itemID) source=\(source)")
        #endif
    }

    private func applyLocalLibraryState(accountID: UUID) {
        Self.debugLogApplyLocalLibraryState(catalog)
        catalog = applyLocalLibraryState(to: applyParentalFiltering(catalog), accountID: accountID)
    }

    private func applyParentalFiltering(_ snapshot: CatalogSnapshot) -> CatalogSnapshot {
        var snapshot = snapshot
        let hidden = parentalSettings.hiddenCategoryIDs
        let adultIDs = Set((snapshot.liveCategories + snapshot.movieCategories + snapshot.seriesCategories).filter(\.isAdult).map(\.id))
        let blockedIDs = parentalSettings.hideAdultCategories ? hidden.union(adultIDs) : hidden
        snapshot.live = snapshot.live.filter { !blockedIDs.contains($0.categoryLibraryKey) && !blockedIDs.contains($0.categoryID) }
        snapshot.movies = snapshot.movies.filter { !blockedIDs.contains($0.categoryLibraryKey) && !blockedIDs.contains($0.categoryID) }
        snapshot.series = snapshot.series.filter { !blockedIDs.contains($0.categoryLibraryKey) && !blockedIDs.contains($0.categoryID) }
        return snapshot
    }

    private func applyLocalLibraryState(to snapshot: CatalogSnapshot, accountID: UUID) -> CatalogSnapshot {
        var snapshot = snapshot
        let allItems = snapshot.all
        let byLibraryKey = collisionSafeItemMap(allItems)
        let legacyByTypedID = legacyTypedItemMap(allItems)
        let legacyByID = legacyItemMap(allItems)
        let favoriteIDs = services.libraryRepository.favoriteIDs(accountID: accountID)
        let recentLiveIDs = services.libraryRepository.recentlyWatchedLive(accountID: accountID)
        let historyIDs = services.libraryRepository.watchHistory(accountID: accountID)
        let progress = services.libraryRepository.playbackProgress(accountID: accountID)
        let progressByID = collisionSafeProgressMap(progress)

        func withProgress(_ item: MediaItem) -> MediaItem {
            var item = item
            let directProgress = progressByID[item.libraryKey]
            let legacyTypedProgress = legacyByTypedID[item.legacyTypedLibraryKey]?.libraryKey == item.libraryKey ? progressByID[item.legacyTypedLibraryKey] : nil
            let legacyProgress = legacyByID[item.legacyLibraryKey]?.libraryKey == item.libraryKey ? progressByID[item.legacyLibraryKey] : nil
            if let progress = directProgress ?? legacyTypedProgress ?? legacyProgress {
                item.progress = progress.fraction
            }
            return item
        }

        func item(for key: String) -> MediaItem? {
            byLibraryKey[key] ?? legacyByTypedID[key] ?? legacyByID[key]
        }

        snapshot.live = snapshot.live.map(withProgress)
        snapshot.movies = snapshot.movies.map(withProgress)
        snapshot.series = snapshot.series.map(withProgress)
        snapshot.favorites = favoriteIDs.compactMap { item(for: $0).map(withProgress) }
        snapshot.recentlyWatchedLive = recentLiveIDs.compactMap { item(for: $0).map(withProgress) }.filter { $0.kind == .live }
        snapshot.watchHistory = historyIDs.compactMap { item(for: $0).map(withProgress) }
        snapshot.continueWatching = allItems.map(withProgress).filter { $0.progress > 0.01 && $0.progress < 0.95 }
        return snapshot
    }

    private func normalizedRenderIdentities(_ snapshot: CatalogSnapshot) -> CatalogSnapshot {
        var snapshot = snapshot
        snapshot.liveCategories = normalizedCategoryRenderIdentities(snapshot.liveCategories)
        snapshot.movieCategories = normalizedCategoryRenderIdentities(snapshot.movieCategories)
        snapshot.seriesCategories = normalizedCategoryRenderIdentities(snapshot.seriesCategories)
        snapshot.live = normalizedItemRenderIdentities(snapshot.live)
        snapshot.movies = normalizedItemRenderIdentities(snapshot.movies)
        snapshot.series = normalizedItemRenderIdentities(snapshot.series)
        snapshot.favorites = normalizedItemRenderIdentities(snapshot.favorites)
        snapshot.recentlyWatchedLive = normalizedItemRenderIdentities(snapshot.recentlyWatchedLive)
        snapshot.watchHistory = normalizedItemRenderIdentities(snapshot.watchHistory)
        snapshot.continueWatching = normalizedItemRenderIdentities(snapshot.continueWatching)
        return snapshot
    }

    private func normalizedItemRenderIdentities(_ items: [MediaItem]) -> [MediaItem] {
        var counts: [String: Int] = [:]
        return items.map { item in
            var item = item
            let baseKey = "\(item.kind.rawValue):\(item.categoryID):\(item.id)"
            let occurrence = counts[baseKey] ?? 0
            item.renderOccurrence = occurrence
            counts[baseKey] = occurrence + 1
            return item
        }
    }

    private func normalizedCategoryRenderIdentities(_ categories: [MediaCategory]) -> [MediaCategory] {
        var counts: [String: Int] = [:]
        return categories.map { category in
            var category = category
            let baseKey = category.libraryKey
            let occurrence = counts[baseKey] ?? 0
            category.renderOccurrence = occurrence
            counts[baseKey] = occurrence + 1
            return category
        }
    }

    private func collisionSafeItemMap(_ items: [MediaItem]) -> [String: MediaItem] {
        var values: [String: MediaItem] = [:]
        for item in items {
            if values[item.libraryKey] != nil {
                Self.debugLogDuplicateLibraryKey(item.libraryKey)
                continue
            }
            values[item.libraryKey] = item
        }
        return values
    }

    private func legacyItemMap(_ items: [MediaItem]) -> [String: MediaItem] {
        var values: [String: MediaItem] = [:]
        for item in items {
            if values[item.legacyLibraryKey] != nil {
                Self.debugLogDuplicateLegacyID(item.legacyLibraryKey)
                continue
            }
            values[item.legacyLibraryKey] = item
        }
        return values
    }

    private func legacyTypedItemMap(_ items: [MediaItem]) -> [String: MediaItem] {
        var values: [String: MediaItem] = [:]
        for item in items {
            if values[item.legacyTypedLibraryKey] != nil {
                Self.debugLogDuplicateLegacyTypedID(item.legacyTypedLibraryKey)
                continue
            }
            values[item.legacyTypedLibraryKey] = item
        }
        return values
    }

    private func collisionSafeProgressMap(_ progress: [PlaybackProgress]) -> [String: PlaybackProgress] {
        var values: [String: PlaybackProgress] = [:]
        for entry in progress {
            values[entry.itemID] = entry
        }
        return values
    }

    #if DEBUG
    private static var playbackDiagnosticCount = 0
    private static var duplicateLibraryKeyLogCount = 0
    private static var duplicateLegacyIDLogCount = 0
    private static var duplicateLegacyTypedIDLogCount = 0
    private static let duplicateLogLimit = 20

    private func debugLogPlaybackAttempt(item: MediaItem, urlConstructed: Bool) {
        Self.playbackDiagnosticCount += 1
        let scheme = urlConstructed ? (item.playbackURL.scheme ?? "none") : "none"
        let ext = urlConstructed ? item.playbackURL.pathExtension : (item.containerExtension ?? "none")
        print("PLAYBACK_DIAGNOSTIC category=url_attempt count=\(Self.playbackDiagnosticCount) kind=\(item.kind.rawValue) sourceID=\(item.id) titleLength=\(item.title.count) urlConstructed=\(urlConstructed) scheme=\(scheme) fileExtension=\(ext.isEmpty ? "none" : ext)")
    }

    private static func debugLogDuplicateLibraryKey(_ key: String) {
        guard duplicateLibraryKeyLogCount < duplicateLogLimit else { return }
        duplicateLibraryKeyLogCount += 1
        print("LIBRARY_DIAGNOSTIC category=duplicate_library_key key=\(key)")
    }

    private static func debugLogDuplicateLegacyID(_ id: String) {
        guard duplicateLegacyIDLogCount < duplicateLogLimit else { return }
        duplicateLegacyIDLogCount += 1
        print("LIBRARY_DIAGNOSTIC category=duplicate_legacy_id id=\(id)")
    }

    private static func debugLogDuplicateLegacyTypedID(_ key: String) {
        guard duplicateLegacyTypedIDLogCount < duplicateLogLimit else { return }
        duplicateLegacyTypedIDLogCount += 1
        print("LIBRARY_DIAGNOSTIC category=duplicate_legacy_typed_id key=\(key)")
    }

    private static func debugLogCatalogLoaded(_ snapshot: CatalogSnapshot) {
        print("CATALOG_DIAGNOSTIC category=loaded live=\(snapshot.live.count) movies=\(snapshot.movies.count) series=\(snapshot.series.count) renderDuplicates=\(duplicateCount(snapshot.all.map(\.renderKey))) persistentDuplicates=\(duplicateCount(snapshot.all.map(\.libraryKey)))")
    }

    private static func debugLogApplyLocalLibraryState(_ snapshot: CatalogSnapshot) {
        print("CATALOG_DIAGNOSTIC category=apply_local live=\(snapshot.live.count) movies=\(snapshot.movies.count) series=\(snapshot.series.count)")
    }

    private static func duplicateCount(_ keys: [String]) -> Int {
        var seen: Set<String> = []
        var duplicates = 0
        for key in keys where !seen.insert(key).inserted {
            duplicates += 1
        }
        return duplicates
    }
    #else
    private func debugLogPlaybackAttempt(item: MediaItem, urlConstructed: Bool) {}
    private static func debugLogDuplicateLibraryKey(_ key: String) {}
    private static func debugLogDuplicateLegacyID(_ id: String) {}
    private static func debugLogDuplicateLegacyTypedID(_ key: String) {}
    private static func debugLogCatalogLoaded(_ snapshot: CatalogSnapshot) {}
    private static func debugLogApplyLocalLibraryState(_ snapshot: CatalogSnapshot) {}
    #endif
}

enum AppRoute: Equatable {
    case splash
    case language
    case storeActivation
    case accounts
    case addAccount
    case credentials(SavedAccount)
    case home
    case live
    case movies
    case series
    case search
    case favorites
    case continueWatching
    case settings
    case accountInfo
    case parentalControls
    case support
    case player(MediaItem)
    case expired
}

extension AppRoute {
    var isPlayer: Bool {
        if case .player = self { return true }
        return false
    }

    var primaryTabRoute: AppRoute {
        switch self {
        case .live:
            return .live
        case .movies:
            return .movies
        case .series:
            return .series
        case .settings, .accountInfo, .parentalControls, .support, .accounts:
            return .settings
        default:
            return .home
        }
    }
}
