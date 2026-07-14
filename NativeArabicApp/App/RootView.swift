import AVKit
import SwiftUI
#if os(iOS) || os(tvOS)
import UIKit
#endif

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ZStack {
            AppBackground(theme: appState.storeContext?.store.theme ?? .swiftPlus)

            content
                .animation(.easeInOut(duration: 0.22), value: appState.route)

            if appState.isLoading {
                LoadingOverlay()
            }
        }
        .task {
            if appState.route == .splash {
                await appState.bootstrap()
            }
        }
        .sheet(item: $appState.activeAnnouncement) { announcement in
            AnnouncementSheet(announcement: announcement)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch appState.route {
        case .splash:
            SplashView()
        case .language:
            LanguageSelectionView()
        case .storeActivation:
            StoreCodeActivationView()
        case .accounts:
            AccountsView()
        case .addAccount:
            AddAccountView()
        case .credentials(let account):
            ReenterCredentialsView(account: account)
        case .home:
            ShellView(selectedTab: .home)
        case .live:
            ShellView(selectedTab: .live)
        case .movies:
            ShellView(selectedTab: .movies)
        case .series:
            ShellView(selectedTab: .series)
        case .search:
            ShellView(selectedTab: .home)
        case .favorites:
            ShellView(selectedTab: .home)
        case .continueWatching:
            ContinueWatchingView()
        case .settings:
            ShellView(selectedTab: .settings)
        case .accountInfo:
            AccountInfoView()
        case .parentalControls:
            ParentalControlsView()
        case .support:
            SupportView()
        case .player(let item):
            PlayerScreen(item: item)
        case .expired:
            StoreExpiredView()
        }
    }
}

struct SplashView: View {
    var body: some View {
        VStack(spacing: 18) {
            BrandMark(size: 92, theme: .swiftPlus)
            Text("app.name")
                .font(.system(size: 42, weight: .black, design: .rounded))
            Text("app.pronunciation")
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(.white)
    }
}

struct LanguageSelectionView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 22) {
            BrandMark(size: 76, theme: .swiftPlus)
            Text("language.title")
                .font(.largeTitle.bold())
            Text("language.subtitle")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 12) {
                PrimaryButton(title: "English") {
                    appState.chooseLanguage(.english)
                }
                PrimaryButton(title: "العربية") {
                    appState.chooseLanguage(.arabic)
                }
            }
            .frame(maxWidth: 420)
        }
        .padding()
    }
}

struct AccountsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(appState.accounts) { account in
                        Button {
                            Task { await appState.selectAccount(account) }
                        } label: {
                            AccountRow(account: account)
                        }
                        #if !os(tvOS)
                        .swipeActions {
                            Button(role: .destructive) {
                                appState.deleteAccount(account)
                            } label: {
                                Label("account.delete", systemImage: "trash")
                            }
                        }
                        #endif
                    }
                } header: {
                    Text("accounts.saved")
                }

                Section {
                    Button {
                        appState.route = appState.storeActivation == nil ? .storeActivation : .addAccount
                    } label: {
                        Label("account.add", systemImage: "plus.circle.fill")
                    }
                }
            }
            .platformHiddenScrollBackground()
            .navigationTitle(Text("accounts.title"))
            .toolbar {
                ToolbarItem(placement: settingsToolbarPlacement) {
                    Button("settings.title") {
                        appState.route = .settings
                    }
                }
            }
        }
    }
}

struct AddAccountView: View {
    @EnvironmentObject private var appState: AppState
    @State private var displayName = ""
    @State private var username = ""
    @State private var password = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("account.details") {
                    if let activation = appState.storeActivation {
                        LabeledContent("store.name", value: activation.storeName)
                    }
                    TextField("account.display_name", text: $displayName)
                    TextField("account.username", text: $username)
                        .textContentType(.username)
                    SecureField("account.password", text: $password)
                        .textContentType(.password)
                }

                Section {
                    PrimaryButton(localizedTitle: "account.validate_and_login") {
                        Task {
                            await appState.addAccount(
                                displayName: displayName,
                                username: username,
                                password: password
                            )
                        }
                    }
                    if let error = appState.errorMessage {
                        Text(error)
                            .foregroundStyle(.red)
                    }
                } footer: {
                    Text("account.security_note")
                }
            }
            .navigationTitle(Text("account.add"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") {
                        appState.route = appState.accounts.isEmpty ? .storeActivation : .accounts
                    }
                }
            }
        }
    }
}

struct StoreCodeActivationView: View {
    @EnvironmentObject private var appState: AppState
    @State private var storeCode = ""

    var body: some View {
        VStack(spacing: 22) {
            BrandMark(size: 76, theme: .swiftPlus)
            Text("store_code.title")
                .font(.largeTitle.bold())
            Text("store_code.subtitle")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 12) {
                storeCodeField
                PrimaryButton(localizedTitle: "store_code.activate") {
                    Task { await appState.activateStore(code: storeCode) }
                }
                if let error = appState.errorMessage {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.callout)
                }
            }
            .frame(maxWidth: 430)
        }
        .padding()
    }

    private var storeCodeField: some View {
        #if os(iOS) || os(tvOS)
        TextField("account.store_code", text: $storeCode)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .textFieldStyle(.roundedBorder)
        #else
        TextField("account.store_code", text: $storeCode)
            .textFieldStyle(.roundedBorder)
        #endif
    }
}

private var settingsToolbarPlacement: ToolbarItemPlacement {
    #if os(macOS)
    return .automatic
    #else
    return .topBarTrailing
    #endif
}

private extension View {
    @ViewBuilder
    func platformHiddenScrollBackground() -> some View {
        #if os(tvOS)
        self
        #else
        self.scrollContentBackground(.hidden)
        #endif
    }
}

struct ReenterCredentialsView: View {
    @EnvironmentObject private var appState: AppState
    let account: SavedAccount
    @State private var username = ""
    @State private var password = ""

    var body: some View {
        Form {
            Section("account.reenter") {
                TextField("account.username", text: $username)
                SecureField("account.password", text: $password)
            }
            PrimaryButton(localizedTitle: "account.save_credentials") {
                Task {
                    await appState.authenticate(account: account, username: username, password: password)
                }
            }
        }
    }
}

struct ShellView: View {
    @EnvironmentObject private var appState: AppState
    let selectedTab: AppTab

    var body: some View {
        TabView(selection: selection) {
            NavigationStack { HomeView() }
                .tabItem { Label(LocalizedStringKey(AppTab.home.titleKey), systemImage: AppTab.home.systemImage) }
                .tag(AppTab.home)

            NavigationStack { LivePage() }
                .tabItem { Label(LocalizedStringKey(AppTab.live.titleKey), systemImage: AppTab.live.systemImage) }
                .tag(AppTab.live)

            NavigationStack { MoviesPage() }
                .tabItem { Label(LocalizedStringKey(AppTab.movies.titleKey), systemImage: AppTab.movies.systemImage) }
                .tag(AppTab.movies)

            NavigationStack { SeriesPage() }
                .tabItem { Label(LocalizedStringKey(AppTab.series.titleKey), systemImage: AppTab.series.systemImage) }
                .tag(AppTab.series)

            NavigationStack { SettingsView() }
                .tabItem { Label(LocalizedStringKey(AppTab.settings.titleKey), systemImage: AppTab.settings.systemImage) }
                .tag(AppTab.settings)
        }
        .onAppear {
            if selectedTab.route != appState.route.primaryTabRoute {
                appState.selectTab(selectedTab)
            }
        }
    }

    private var selection: Binding<AppTab> {
        Binding(
            get: { appState.route.currentTab ?? selectedTab },
            set: { appState.selectTab($0) }
        )
    }
}

struct HomeView: View {
    @EnvironmentObject private var appState: AppState
    private let railLimit = 16

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let warning = appState.graceWarning {
                    WarningBanner(text: warning)
                }
                if let ticker = appState.storeContext?.announcements.first(where: { $0.type == .ticker && $0.isActive }) {
                    TickerView(announcement: ticker)
                }
                HeroBanner(item: appState.catalog.hero)
                if !appState.catalog.continueWatching.isEmpty {
                    RailView(titleKey: "home.continue", items: limited(appState.catalog.continueWatching))
                }
                if !appState.catalog.recentlyWatchedLive.isEmpty {
                    RailView(titleKey: "home.recently_watched", items: limited(appState.catalog.recentlyWatchedLive), viewAllRoute: .live)
                }
                RailView(titleKey: "home.new_movies", items: limited(appState.catalog.movies), viewAllRoute: .movies)
                RailView(titleKey: "home.new_series", items: limited(appState.catalog.series), viewAllRoute: .series)
            }
            .padding()
        }
        .navigationTitle("")
        .toolbar {
            StoreHeaderLogo()
            Button {
                appState.route = .settings
            } label: {
                Image(systemName: "gearshape.fill")
            }
            .accessibilityLabel(Text("settings.title"))
        }
    }

    private func limited(_ items: [MediaItem]) -> [MediaItem] {
        Array(items.prefix(railLimit))
    }
}

struct StoreHeaderLogo: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        if let store = appState.storeContext?.store {
            StoreLogoMark(
                logoURL: store.logoURL,
                fallbackName: store.name,
                theme: store.theme,
                size: 38
            )
        }
    }
}

struct HeroBanner: View {
    @EnvironmentObject private var appState: AppState
    let item: MediaItem
    private var imageURL: URL? { item.backdropURL ?? item.artworkURL }
    private var selectedImageSource: String {
        if item.backdropURL != nil { return "backdrop" }
        if item.artworkURL != nil { return "artwork" }
        return "fallback"
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let imageURL {
                CachedAsyncImage(url: imageURL) {
                    LinearGradient(colors: [.gray.opacity(0.35), .black], startPoint: .top, endPoint: .bottom)
                }
            } else {
                LinearGradient(colors: [.gray.opacity(0.35), .black], startPoint: .top, endPoint: .bottom)
            }
            LinearGradient(colors: [.black.opacity(0.2), .black.opacity(0.88)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 12) {
                Text(item.title)
                    .font(.system(size: 42, weight: .black))
                    .minimumScaleFactor(0.6)
                Text(item.subtitle)
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.78))
                Button {
                    Task { await appState.openPlayer(for: item, returnRoute: .home) }
                } label: {
                    Label("player.play", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)

                if let program = item.currentProgram {
                    Text("\(String(localized: "epg.now")): \(program.title)")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white.opacity(0.82))
                }
            }
            .padding(26)
        }
        .frame(minHeight: 280)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(alignment: .topTrailing) {
            Text("app.lawful_sources")
                .font(.caption)
                .padding(8)
                .background(.black.opacity(0.55), in: Capsule())
                .padding()
        }
        .onAppear {
            debugLogHomeFeature()
        }
    }

    private func debugLogHomeFeature() {
        #if DEBUG
        let source = item.playbackURL.host == "placeholder.invalid" ? "mock" : "real"
        print("HOME_FEATURE_DIAGNOSTIC source=\(source) kind=\(item.kind.rawValue) artworkPresent=\(item.artworkURL != nil) backdropPresent=\(item.backdropURL != nil) selectedImageSource=\(selectedImageSource) titleLength=\(item.title.count)")
        #endif
    }
}

struct RailView: View {
    @EnvironmentObject private var appState: AppState
    let titleKey: String
    let items: [MediaItem]
    var viewAllRoute: AppRoute?

    @ViewBuilder
    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(LocalizedStringKey(titleKey))
                        .font(.title2.bold())
                    Spacer()
                    if let viewAllRoute {
                        Button("common.view_all") {
                            appState.route = viewAllRoute
                        }
                        .font(.subheadline.bold())
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 14) {
                        ForEach(items, id: \.renderKey) { item in
                            MediaCard(item: item) {
                                appState.debugLogTap(page: "home", item: item, action: "card_tapped")
                                Task { await appState.openPlayer(for: item, returnRoute: appState.route) }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

struct LivePage: View {
    @EnvironmentObject private var appState: AppState
    @State private var query = ""
    @State private var selectedCategoryID = "all"

    private var filtered: [MediaItem] {
        appState.catalog.live.filtered(categoryID: selectedCategoryID, query: query)
    }

    var body: some View {
        ContentCollectionView(
            titleKey: "live.title",
            categories: appState.catalog.liveCategories,
            selectedCategoryID: $selectedCategoryID,
            searchText: $query,
            items: filtered,
            emptyKey: "empty.live"
        ) { item in
            Button {
                appState.debugLogTap(page: "live", item: item, action: "card_tapped")
                Task { await appState.openPlayer(for: item, returnRoute: .live) }
            } label: {
                MediaCard(item: item)
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
        }
    }
}

struct MoviesPage: View {
    @EnvironmentObject private var appState: AppState
    @State private var query = ""
    @State private var selectedCategoryID = "all"

    private var filtered: [MediaItem] {
        appState.catalog.movies.filtered(categoryID: selectedCategoryID, query: query)
    }

    var body: some View {
        ContentCollectionView(
            titleKey: "movies.title",
            categories: appState.catalog.movieCategories,
            selectedCategoryID: $selectedCategoryID,
            searchText: $query,
            items: filtered,
            emptyKey: "empty.movies"
        ) { item in
            NavigationLink {
                MovieDetailView(item: item)
            } label: {
                MediaCard(item: item)
            }
            .simultaneousGesture(TapGesture().onEnded {
                appState.debugLogTap(page: "movies", item: item, action: "details_opened")
            })
            .buttonStyle(.plain)
            .contentShape(Rectangle())
        }
    }
}

struct SeriesPage: View {
    @EnvironmentObject private var appState: AppState
    @State private var query = ""
    @State private var selectedCategoryID = "all"

    private var filtered: [MediaItem] {
        appState.catalog.series.filtered(categoryID: selectedCategoryID, query: query)
    }

    var body: some View {
        ContentCollectionView(
            titleKey: "series.title",
            categories: appState.catalog.seriesCategories,
            selectedCategoryID: $selectedCategoryID,
            searchText: $query,
            items: filtered,
            emptyKey: "empty.series"
        ) { item in
            NavigationLink {
                SeriesDetailView(item: item)
            } label: {
                MediaCard(item: item)
            }
            .simultaneousGesture(TapGesture().onEnded {
                appState.debugLogTap(page: "series", item: item, action: "details_opened")
            })
            .buttonStyle(.plain)
            .contentShape(Rectangle())
        }
    }
}

struct ContentCollectionView<Card: View>: View {
    let titleKey: String
    let categories: [MediaCategory]
    @Binding var selectedCategoryID: String
    @Binding var searchText: String
    let items: [MediaItem]
    let emptyKey: String
    @ViewBuilder var card: (MediaItem) -> Card

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        VStack(spacing: 0) {
            CategoryPicker(categories: categories, selectedCategoryID: $selectedCategoryID)
            ScrollView {
                if items.isEmpty {
                    EmptyStateView(titleKey: emptyKey)
                        .padding(.top, 48)
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(items, id: \.renderKey) { item in
                            card(item)
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle(Text(LocalizedStringKey(titleKey)))
        .toolbar { StoreHeaderLogo() }
        .searchable(text: $searchText, prompt: Text("search.prompt"))
    }
}

struct CategoryPicker: View {
    let categories: [MediaCategory]
    @Binding var selectedCategoryID: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryButton(titleKey: "common.all", id: "all")
                ForEach(categories, id: \.renderKey) { category in
                    categoryButton(title: category.name, id: category.id)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
    }

    private func categoryButton(titleKey: String, id: String) -> some View {
        Button(LocalizedStringKey(titleKey)) {
            selectedCategoryID = id
        }
        .buttonStyle(.borderedProminent)
        .tint(selectedCategoryID == id ? .yellow : .gray.opacity(0.35))
    }

    private func categoryButton(title: String, id: String) -> some View {
        Button(title) {
            selectedCategoryID = id
        }
        .buttonStyle(.borderedProminent)
        .tint(selectedCategoryID == id ? .yellow : .gray.opacity(0.35))
    }
}

struct EmptyStateView: View {
    let titleKey: String

    var body: some View {
        ContentUnavailableView(
            LocalizedStringKey(titleKey),
            systemImage: "tray",
            description: Text("empty.try_other_filter")
        )
    }
}

struct SearchView: View {
    @EnvironmentObject private var appState: AppState
    @State private var query = ""

    private var results: [MediaItem] {
        appState.catalog.all.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        ContentCollectionView(
            titleKey: "search.title",
            categories: [],
            selectedCategoryID: .constant("all"),
            searchText: $query,
            items: results,
            emptyKey: "empty.no_content"
        ) { item in
            MediaCard(item: item) {
                Task { await appState.openPlayer(for: item, returnRoute: .home) }
            }
        }
    }
}

struct ContinueWatchingView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ContentCollectionView(
            titleKey: "home.continue",
            categories: [],
            selectedCategoryID: .constant("all"),
            searchText: .constant(""),
            items: appState.catalog.continueWatching,
            emptyKey: "empty.no_content"
        ) { item in
            MediaCard(item: item) {
                Task { await appState.openPlayer(for: item, returnRoute: .home) }
            }
        }
    }
}

struct MovieDetailView: View {
    @EnvironmentObject private var appState: AppState
    let item: MediaItem
    @State private var detail: MediaItem?
    @State private var isLoading = false

    private var currentItem: MediaItem { detail ?? item }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(currentItem.title)
                    .font(.largeTitle.bold())
                Text(currentItem.subtitle)
                    .foregroundStyle(.secondary)
                if let plot = currentItem.plot {
                    Text(plot)
                }
                if let duration = currentItem.durationSeconds, duration > 0 {
                    Label("\(duration / 60) \(String(localized: "player.minutes"))", systemImage: "clock")
                }
                PrimaryButton(localizedTitle: "player.play") {
                    appState.debugLogTap(page: "movies", item: currentItem, action: "player_requested")
                    Task { await appState.openPlayer(for: currentItem, returnRoute: .movies) }
                }
                if isLoading {
                    ProgressView()
                }
                if let error = appState.errorMessage {
                    Text(error)
                        .foregroundStyle(.red)
                }
            }
            .padding()
        }
        .navigationTitle(Text("movies.details"))
        .task {
            guard detail == nil else { return }
            isLoading = true
            detail = await appState.detailsForMovie(item)
            isLoading = false
        }
    }
}

struct SeriesDetailView: View {
    @EnvironmentObject private var appState: AppState
    let item: MediaItem
    @State private var details: SeriesDetails?
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(details?.title ?? item.title)
                    .font(.largeTitle.bold())
                if let plot = details?.plot ?? item.plot {
                    Text(plot)
                        .foregroundStyle(.secondary)
                }
                if isLoading {
                    ProgressView()
                } else if let details {
                    if details.seasons.isEmpty {
                        EmptyStateView(titleKey: "empty.episodes")
                    } else {
                        ForEach(details.seasons) { season in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(season.title)
                                    .font(.title2.bold())
                                ForEach(season.episodes, id: \.renderKey) { episode in
                                    Button {
                                        let media = appState.mediaItem(for: episode, series: details)
                                        appState.debugLogTap(page: "series", item: media, action: "player_requested")
                                        Task { await appState.openPlayer(for: media, returnRoute: .series) }
                                    } label: {
                                        EpisodeRow(episode: episode)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                } else if let errorMessage {
                    WarningBanner(text: errorMessage)
                }
            }
            .padding()
        }
        .navigationTitle(Text("series.details"))
        .task {
            guard details == nil, !isLoading else { return }
            isLoading = true
            do {
                details = try await appState.detailsForSeries(item)
            } catch {
                errorMessage = String(localized: "error.service_unavailable")
            }
            isLoading = false
        }
    }
}

struct EpisodeRow: View {
    let episode: Episode

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "play.rectangle.fill")
                .font(.title2)
                .foregroundStyle(.yellow)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(String(localized: "series.episode")) \(episode.episodeNumber)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(episode.title)
                    .font(.headline)
                if let duration = episode.durationSeconds, duration > 0 {
                    Text("\(duration / 60) \(String(localized: "player.minutes"))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding()
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct PlayerScreen: View {
    @EnvironmentObject private var appState: AppState
    let item: MediaItem
    @State private var playbackError: String?
    @State private var retryID = UUID()
    @State private var controlsState = PlayerControlsState()
    @State private var autoHideTask: Task<Void, Never>?

    private var isLive: Bool { item.kind == .live }
    private var controlsVisible: Binding<Bool> {
        Binding(
            get: { controlsState.isVisible },
            set: { controlsState.isVisible = $0 }
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(alignment: .leading, spacing: appState.isPlayerFullscreen ? 0 : 16) {
                PlayerContainer(
                    url: item.playbackURL,
                    isLive: isLive,
                    retryID: retryID,
                    mediaKind: item.kind,
                    controlsVisible: controlsVisible,
                    onInteraction: resetAutoHideTimer,
                    onPlaybackStateChanged: { playing in
                        if playing {
                            controlsState.playbackStarted()
                            resetAutoHideTimer()
                        } else {
                            controlsState.playbackPaused()
                            showControls()
                        }
                    },
                    onFailure: { error in
                        playbackError = error
                        controlsState.playbackFailed()
                        showControls()
                    }
                )
                .frame(maxWidth: .infinity)
                .frame(maxHeight: appState.isPlayerFullscreen ? .infinity : nil)
                .frame(minHeight: appState.isPlayerFullscreen ? nil : 280)
                .background(.black)

                if controlsState.isVisible && !appState.isPlayerFullscreen {
                    Text(item.title)
                        .font(.title.bold())
                    Label(mediaKindTitle, systemImage: isLive ? "dot.radiowaves.left.and.right" : "play.rectangle.fill")
                        .foregroundStyle(isLive ? .red : .secondary)
                    Text(item.subtitle)
                        .foregroundStyle(.secondary)
                    if let playbackError {
                        WarningBanner(text: playbackError)
                    }
                    HStack {
                        Button("player.retry") {
                            resetAutoHideTimer()
                            playbackError = nil
                            retryID = UUID()
                        }
                        .buttonStyle(.borderedProminent)
                        Button {
                            resetAutoHideTimer()
                            appState.toggleFavorite(item)
                        } label: {
                            Label("favorites.toggle", systemImage: "star")
                        }
                        .buttonStyle(.bordered)
                    }
                    if isLive {
                        Text("player.live_no_seek")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if let duration = item.durationSeconds, duration > 0 {
                        Text("\(String(localized: "player.duration")): \(duration / 60) \(String(localized: "player.minutes"))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(appState.isPlayerFullscreen ? 0 : 16)

            if controlsState.isVisible {
                HStack {
                    Button {
                        resetAutoHideTimer()
                        appState.closePlayer()
                    } label: {
                        Label("common.close", systemImage: "chevron.backward")
                            .labelStyle(.titleAndIcon)
                    }
                    .buttonStyle(.borderedProminent)

                    Spacer()

                    Button {
                        resetAutoHideTimer()
                        appState.setPlayerFullscreen(!appState.isPlayerFullscreen)
                    } label: {
                        Image(systemName: appState.isPlayerFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding()
            }
        }
        .background(.black)
        .foregroundStyle(.white)
        .onAppear {
            showControls()
            resetAutoHideTimer()
            appState.recordPlaybackStart(item)
            setIdleTimerDisabled(true)
        }
        .onDisappear {
            autoHideTask?.cancel()
            setIdleTimerDisabled(false)
            if item.kind != .live {
                let duration = Double(item.durationSeconds ?? 0)
                if duration > 0 {
                    let position = max(duration * max(item.progress, 0.12), 30)
                    appState.savePlaybackProgress(item: item, position: position, duration: duration)
                }
            }
        }
    }

    private var mediaKindTitle: LocalizedStringKey {
        switch item.kind {
        case .live:
            return "player.kind.live"
        case .movie:
            return "player.kind.movie"
        case .series, .episode:
            return "player.kind.episode"
        }
    }

    private func setIdleTimerDisabled(_ disabled: Bool) {
        #if os(iOS) || os(tvOS)
        UIApplication.shared.isIdleTimerDisabled = disabled
        #endif
    }

    private func showControls() {
        controlsState.isVisible = true
    }

    private func resetAutoHideTimer() {
        controlsState.isVisible = true
        autoHideTask?.cancel()
        guard controlsState.canAutoHide, playbackError == nil else { return }
        autoHideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled, controlsState.canAutoHide, playbackError == nil else { return }
            controlsState.autoHideIfAllowed()
        }
    }
}

private extension Array where Element == MediaItem {
    func filtered(categoryID: String, query: String) -> [MediaItem] {
        let filteredItems = filter { item in
            (categoryID == "all" || item.categoryID == categoryID)
            && (query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || item.title.localizedCaseInsensitiveContains(query))
        }
        debugLogFilteredNameDiagnostics(filteredItems)
        return filteredItems
    }
}

#if DEBUG
private var loggedFilteredNameDiagnostics = Set<String>()

private func debugLogFilteredNameDiagnostics(_ items: [MediaItem]) {
    for kind in [MediaKind.live, .movie, .series] {
        guard let item = items.first(where: { $0.kind == kind }) else { continue }
        let key = "filteredPage:\(kind.rawValue)"
        guard loggedFilteredNameDiagnostics.insert(key).inserted else { continue }
        print("FILTERED_NAME_DIAGNOSTIC stage=filteredPage kind=\(kind.rawValue) selectedTitleSource=item.title mappedTitleLength=\(item.title.count) mappedCategoryLength=\(item.category.count) mappedTitleEqualsCategory=\(rootComparisonKey(item.title) == rootComparisonKey(item.category))")
    }
}

private func rootComparisonKey(_ value: String) -> String {
    value
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .precomposedStringWithCanonicalMapping
        .components(separatedBy: .whitespacesAndNewlines)
        .filter { !$0.isEmpty }
        .joined(separator: " ")
        .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
}
#else
private func debugLogFilteredNameDiagnostics(_ items: [MediaItem]) {}
#endif

private extension AppRoute {
    var currentTab: AppTab? {
        switch primaryTabRoute {
        case .home:
            return .home
        case .live:
            return .live
        case .movies:
            return .movies
        case .series:
            return .series
        case .settings:
            return .settings
        default:
            return nil
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            List {
                Section("settings.account") {
                    Button("accounts.title") { appState.route = .accounts }
                    Button("account.info") { appState.route = .accountInfo }
                    Button("support.title") { appState.route = .support }
                    Button("parental.title") { appState.route = .parentalControls }
                }
                Section("language.title") {
                    Button("English") { appState.chooseLanguage(.english) }
                    Button("العربية") { appState.chooseLanguage(.arabic) }
                }
                Section {
                    Button("account.logout") { appState.logout() }
                    Button(role: .destructive) {
                        appState.clearAllLocalData()
                    } label: {
                        Text("settings.clear_all")
                    }
                }
            }
            .platformHiddenScrollBackground()
            .navigationTitle(Text("settings.title"))
        }
    }
}

struct AccountInfoView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            if let account = appState.selectedAccount {
                LabeledContent("account.display_name", value: account.displayName)
                LabeledContent("account.store_code", value: account.storeCode)
                LabeledContent("store.name", value: account.storeName)
                if let accountInfo = appState.accountInfo {
                    LabeledContent("account.status", value: accountInfo.status)
                    if let maxConnections = accountInfo.maxConnections {
                        LabeledContent("account.max_connections", value: "\(maxConnections)")
                    }
                }
                if let expires = account.subscriptionExpiresAt {
                    LabeledContent("store.expires", value: expires.formatted(date: .abbreviated, time: .omitted))
                }
            }
        }
        .navigationTitle(Text("account.info"))
    }
}

struct ParentalControlsView: View {
    @EnvironmentObject private var appState: AppState
    @State private var pin = ""
    @State private var hideSensitive = true

    private var allCategories: [MediaCategory] {
        appState.catalog.liveCategories + appState.catalog.movieCategories + appState.catalog.seriesCategories
    }

    var body: some View {
        Form {
            Section("parental.local_only") {
                SecureField("parental.pin", text: $pin)
                Toggle("parental.hide_sensitive", isOn: $hideSensitive)
                Button("parental.save") {
                    var settings = appState.parentalSettings
                    settings.pinHash = pin.isEmpty ? settings.pinHash : Redactor.localHash(pin)
                    settings.hideAdultCategories = hideSensitive
                    appState.updateParentalSettings(settings)
                }
            }
            Section("parental.hidden_categories") {
                ForEach(allCategories, id: \.renderKey) { category in
                    Toggle(category.name, isOn: Binding(
                        get: {
                            appState.parentalSettings.hiddenCategoryIDs.contains(category.libraryKey)
                            || appState.parentalSettings.hiddenCategoryIDs.contains(category.id)
                        },
                        set: { enabled in
                            var settings = appState.parentalSettings
                            if enabled {
                                settings.hiddenCategoryIDs.insert(category.libraryKey)
                            } else {
                                settings.hiddenCategoryIDs.remove(category.libraryKey)
                                settings.hiddenCategoryIDs.remove(category.id)
                            }
                            appState.updateParentalSettings(settings)
                        }
                    ))
                }
            }
            Section {
                Button(role: .destructive) {
                    appState.updateParentalSettings(.empty)
                    pin = ""
                    hideSensitive = true
                } label: {
                    Text("parental.reset")
                }
            } footer: {
                Text("parental.reset_warning")
            }
        }
        .navigationTitle(Text("parental.title"))
        .onAppear {
            hideSensitive = appState.parentalSettings.hideAdultCategories
        }
    }
}

struct SupportView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("support.title")
                .font(.largeTitle.bold())
            Text(appState.storeContext?.store.supportMessage ?? String(localized: "support.default"))
            if let whatsapp = appState.storeContext?.store.supportWhatsApp {
                Text("WhatsApp: \(whatsapp)")
            }
            if let supportURL = appState.storeContext?.store.supportURL {
                Link("support.open", destination: supportURL)
            }
        }
        .padding()
    }
}

struct StoreExpiredView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 72))
                .foregroundStyle(.yellow)
            Text("expired.title")
                .font(.largeTitle.bold())
            Text(message)
                .multilineTextAlignment(.center)
            if let whatsapp = appState.storeContext?.store.supportWhatsApp {
                Text("WhatsApp: \(whatsapp)")
                    .font(.headline)
            }
            if let url = appState.storeContext?.store.supportURL {
                Link("support.open", destination: url)
            }
            Button("accounts.title") {
                appState.route = appState.accounts.isEmpty ? .storeActivation : .accounts
            }
        }
        .padding()
    }

    private var message: String {
        switch appState.storeContext?.reason {
        case .disabled:
            String(localized: "store_code.blocked.disabled")
        case .maintenance:
            String(localized: "store_code.blocked.maintenance")
        case .expired:
            appState.storeContext?.store.supportMessage ?? String(localized: "store_code.blocked.expired")
        default:
            appState.storeContext?.store.supportMessage ?? String(localized: "expired.message")
        }
    }
}
