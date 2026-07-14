import XCTest
@testable import NativeArabicApp

final class NativeArabicAppTests: XCTestCase {
    func testBackendRuntimeConfigDecodesHTTPServiceHost() throws {
        let json = """
        {
          "id": "f89170cc-56a2-470b-87f1-751c38038079",
          "name": "Test Store",
          "store_code": "SWIFTTEST",
          "status": "active",
          "starts_at": "2026-01-01T00:00:00Z",
          "expires_at": "2027-01-01T00:00:00Z",
          "grace_period_enabled": true,
          "grace_period_hours": 48,
          "primary_color_hex": "#F0BE47",
          "secondary_color_hex": "#9E7A28",
          "background_color_hex": "#070708",
          "logo_url": "https://assets.example.test/logo.png",
          "splash_url": null,
          "hero_banner_url": null,
          "support_url": null,
          "support_whats_app": null,
          "support_message": "Contact support.",
          "features": {
            "live_enabled": true,
            "movies_enabled": true,
            "series_enabled": true,
            "favorites_enabled": true,
            "continue_watching_enabled": true,
            "parental_controls_enabled": true,
            "airplay_enabled": true,
            "picture_in_picture_enabled": true,
            "catchup_enabled": false,
            "multi_dns_enabled": true,
            "announcements_enabled": true
          },
          "xtream_base_url": "http://service.example.test",
          "dns_records": [
            {
              "id": "d0d8ae66-882f-4c22-92b6-101fe016b09e",
              "internal_name": "Primary",
              "base_url": "http://service.example.test",
              "priority": 1,
              "health_status": "unknown"
            }
          ]
        }
        """.data(using: .utf8)!

        let store = try JSONDecoder.backend.decode(StorePublicConfig.self, from: json)

        XCTAssertEqual(store.xtreamBaseURL?.scheme, "http")
        XCTAssertEqual(store.logoURL?.host, "assets.example.test")
        XCTAssertEqual(store.dnsRecords?.first?.baseURL.scheme, "http")
    }

    @MainActor
    func testRealSwiftTestActivationRoutesToAddAccountWhenConfigured() async throws {
        guard let config = SupabaseConfig.fromRuntime else {
            throw XCTSkip("Supabase runtime config is not available.")
        }
        let supabase = SupabaseHTTPService(config: config)
        do {
            let validation = try await supabase.validateStoreCode("SWIFTTEST")
            _ = try await supabase.getStoreRuntimeConfig(storeID: validation.store.id, activationToken: validation.activationToken ?? "")
        } catch {
            XCTFail("Direct Supabase store activation failed: \(error)")
            return
        }
        let defaults = UserDefaults(suiteName: "SwiftPlusActivationTests-\(UUID().uuidString)")!
        defaults.removePersistentDomain(forName: "SwiftPlusActivationTests")
        let appState = AppState(services: AppServices(
            supabase: supabase,
            xtream: MockXtreamService(),
            credentialStore: InMemoryCredentialStore(),
            accountRepository: UserDefaultsAccountRepository(defaults: defaults),
            libraryRepository: UserDefaultsLibraryRepository(defaults: defaults),
            parentalRepository: UserDefaultsParentalRepository(defaults: defaults),
            titleRepository: UserDefaultsTitleResolutionRepository(defaults: defaults),
            preferences: UserDefaultsAppPreferences(defaults: defaults)
        ))

        appState.chooseLanguage(.arabic)
        XCTAssertEqual(appState.route, .storeActivation)

        await appState.activateStore(code: "SWIFTTEST")

        XCTAssertEqual(appState.language, .arabic)
        XCTAssertEqual(appState.route, .addAccount, appState.errorMessage ?? "No activation error message.")
        XCTAssertEqual(appState.storeActivation?.storeCode, "SWIFTTEST")
        XCTAssertNotNil(appState.storeActivation?.storeID)
        XCTAssertNotNil(appState.storeContext)
        XCTAssertEqual(appState.storeContext?.store.xtreamBaseURL?.scheme, "http")
    }

    func testRedactorRemovesCredentialsFromURLs() {
        let url = URL(string: "https://example.com/player?username=alice&password=secret&token=abc")!

        let redacted = Redactor.redactedURL(url)

        XCTAssertFalse(redacted.contains("alice"))
        XCTAssertFalse(redacted.contains("secret"))
        XCTAssertFalse(redacted.contains("abc"))
        XCTAssertTrue(redacted.contains("REDACTED"))
    }

    func testMockSupabaseAllowsDemoStore() async throws {
        let context = try await MockSupabaseService().validateStoreCode(" demo ")

        XCTAssertEqual(context.access, .allowed)
        XCTAssertEqual(context.store.storeCode, "DEMO")
        XCTAssertTrue(context.store.features.liveEnabled)
    }

    func testMockSupabaseBlocksExpiredStore() async throws {
        let context = try await MockSupabaseService().validateStoreCode("EXPIRED")

        XCTAssertEqual(context.access, .blocked)
    }

    func testMockSupabaseRejectsInvalidStoreCode() async throws {
        do {
            _ = try await MockSupabaseService().validateStoreCode("INVALID")
            XCTFail("Invalid store code should not validate.")
        } catch StoreValidationError.invalidCode {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testMockSupabaseBlocksDisabledStore() async throws {
        let context = try await MockSupabaseService().validateStoreCode("DISABLED")

        XCTAssertEqual(context.access, .blocked)
        XCTAssertEqual(context.reason, .disabled)
        XCTAssertEqual(context.store.status, .disabled)
    }

    func testMockSupabaseBlocksMaintenanceStore() async throws {
        let context = try await MockSupabaseService().validateStoreCode("MAINTENANCE")

        XCTAssertEqual(context.access, .blocked)
        XCTAssertEqual(context.reason, .maintenance)
    }

    func testMockXtreamProvidesCatalogWithoutRealHost() async throws {
        let store = try await MockSupabaseService().validateStoreCode("DEMO").store
        let catalog = try await MockXtreamService().loadCatalog(
            credentials: IPTVCredentials(username: "user", password: "pass"),
            store: store
        )

        XCTAssertFalse(catalog.live.isEmpty)
        XCTAssertFalse(catalog.movies.isEmpty)
        XCTAssertFalse(catalog.series.isEmpty)
    }

    func testRealXtreamRequiresRuntimeHost() async throws {
        let store = try await MockSupabaseService().validateStoreCode("DEMO").store

        do {
            _ = try await XtreamHTTPService().authenticate(
                credentials: IPTVCredentials(username: "user", password: "pass"),
                store: store
            )
            XCTFail("Real Xtream service should require a backend-provided runtime host.")
        } catch XtreamError.missingRuntimeHost {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testRealXtreamBuildsStreamURLsWithoutHardcodedHost() async throws {
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "https://service.example.test")!
        let credentials = IPTVCredentials(username: "user", password: "pass")
        let item = MediaItem(
            id: "42",
            title: "Channel",
            subtitle: "News",
            kind: .live,
            categoryID: "news",
            category: "News",
            playbackURL: URL(string: "https://placeholder.invalid/live.ts")!
        )

        let url = try await XtreamHTTPService().streamURL(for: item, credentials: credentials, store: store)

        XCTAssertEqual(url.absoluteString, "https://service.example.test/live/user/pass/42.ts")
    }

    func testPlaceholderServiceHostIsTreatedAsMissingConfiguration() async throws {
        let service = XtreamHTTPService(session: .stub(statusCode: 200, body: Data()))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "https://example.com")!

        do {
            _ = try await service.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)
            XCTFail("Placeholder service hosts should fail as missing configuration.")
        } catch XtreamError.missingRuntimeHost {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testXtreamAuthenticationAcceptsFlexibleUserInfoTypes() async throws {
        let body = Data("""
        {
          "user_info": {
            "auth": "1",
            "status": "Active",
            "exp_date": 0,
            "active_cons": 0,
            "max_connections": 2,
            "allowed_output_formats": "m3u8,ts"
          },
          "server_info": {
            "url": "redacted"
          }
        }
        """.utf8)
        let service = XtreamHTTPService(session: .stub(statusCode: 200, body: body, headers: ["Content-Type": "application/json"]))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        let account = try await service.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)

        XCTAssertEqual(account.status, "Active")
        XCTAssertEqual(account.activeConnections, 0)
        XCTAssertEqual(account.maxConnections, 2)
        XCTAssertEqual(account.allowedOutputFormats, ["m3u8", "ts"])
    }

    func testXtreamAuthenticationMapsInactiveStatuses() async throws {
        let service = XtreamHTTPService(session: .stub(
            statusCode: 200,
            body: Data(#"{"user_info":{"auth":1,"status":"Expired"}}"#.utf8),
            headers: ["Content-Type": "application/json"]
        ))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        do {
            _ = try await service.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)
            XCTFail("Expired accounts should be mapped explicitly.")
        } catch XtreamError.accountExpired {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testXtreamAuthenticationMapsExplicitAuthZeroAsCredentialRejection() async throws {
        let service = XtreamHTTPService(session: .stub(
            statusCode: 200,
            body: Data(#"{"user_info":{"auth":0}}"#.utf8),
            headers: ["Content-Type": "application/json"]
        ))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        do {
            _ = try await service.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)
            XCTFail("Auth zero is an explicit service authentication rejection.")
        } catch XtreamError.authenticationFailed {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testXtreamAuthenticationDoesNotTreatMissingAuthAsCredentialRejection() async throws {
        let service = XtreamHTTPService(session: .stub(
            statusCode: 200,
            body: Data(#"{"user_info":{}}"#.utf8),
            headers: ["Content-Type": "application/json"]
        ))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        do {
            _ = try await service.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)
            XCTFail("Missing auth should be treated as malformed protocol response.")
        } catch XtreamError.invalidResponse {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testXtreamAuthenticationMapsHTMLAndEmptyResponses() async throws {
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        let htmlService = XtreamHTTPService(session: .stub(
            statusCode: 200,
            body: Data("<html></html>".utf8),
            headers: ["Content-Type": "text/html"]
        ))
        do {
            _ = try await htmlService.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)
            XCTFail("HTML response should not be treated as JSON.")
        } catch XtreamError.htmlResponse {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        let emptyService = XtreamHTTPService(session: .stub(statusCode: 200, body: Data(), headers: ["Content-Type": "application/json"]))
        do {
            _ = try await emptyService.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)
            XCTFail("Empty response should be explicit.")
        } catch XtreamError.emptyResponse {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testXtreamCatalogNormalizationUsesProviderCategoryIDsAndDropsInvalidLiveRows() async throws {
        let service = XtreamHTTPService(session: .stubByAction([
            "get_live_categories": Data("""
            [
              {"category_id":"bein","category_name":" BEIN SPORTS "},
              {"category_id":"bein","category_name":"BEIN SPORTS Duplicate"},
              {"category_id":"bein-alt","category_name":"BEIN   SPORTS"},
              {"category_id":88,"category_name":"THAMANYAH"}
            ]
            """.utf8),
            "get_live_streams": Data("""
            [
              {"stream_id":100,"name":"BEIN SPORTS 1 FHD","category_id":"bein","stream_type":"live","container_extension":"ts"},
              {"stream_id":"100","name":"BEIN SPORTS 1 FHD","category_id":"bein","stream_type":"live","container_extension":"ts"},
              {"stream_id":"101","name":"BEIN SPORTS 1 FHD","category_id":"bein","stream_type":"live","container_extension":"m3u8"},
              {"stream_id":"102","name":"THAMANYAH HD","category_id":"88","stream_type":"live"},
              {"name":"Missing ID","category_id":"bein","stream_type":"live"},
              {"stream_id":"103","name":"Missing Category","stream_type":"live"}
            ]
            """.utf8),
            "get_vod_categories": Data(#"[{"category_id":"movies","category_name":"Movies"}]"#.utf8),
            "get_vod_streams": Data(#"[{"stream_id":200,"name":"Movie One","category_id":"movies","container_extension":"mp4"}]"#.utf8),
            "get_series_categories": Data(#"[{"category_id":"series","category_name":"Series"}]"#.utf8),
            "get_series": Data(#"[{"series_id":"300","name":"Series One","category_id":"series"}]"#.utf8),
            "get_short_epg": Data(#"{"epg_listings":[]}"#.utf8)
        ]))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        let catalog = try await service.loadCatalog(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)

        XCTAssertEqual(catalog.liveCategories.map(\.id), ["bein", "bein-alt", "88"])
        XCTAssertEqual(catalog.liveCategories.map(\.name), ["BEIN SPORTS", "BEIN SPORTS", "THAMANYAH"])
        XCTAssertFalse(catalog.liveCategories.contains { $0.id == "all" })
        XCTAssertEqual(catalog.live.map(\.id), ["100", "101", "102"])
        XCTAssertEqual(catalog.live.filter { $0.categoryID == "bein" }.map(\.id), ["100", "101"])
        XCTAssertEqual(catalog.live.filter { $0.categoryID == "88" }.map(\.title), ["THAMANYAH HD"])
        XCTAssertEqual(catalog.live.first?.containerExtension, "ts")
        XCTAssertEqual(catalog.live[1].containerExtension, "m3u8")
    }

    func testXtreamCatalogUsesItemTitleAliasesInsteadOfCategoryNamesAndMapsArtwork() async throws {
        let service = XtreamHTTPService(session: .stubByAction([
            "get_live_categories": Data(#"[{"category_id":"live-cat","category_name":"BEIN SPORTS"}]"#.utf8),
            "get_live_streams": Data("""
            [
              {
                "stream_id":"501",
                "name":"BEIN SPORTS",
                "stream_name":"BEIN SPORTS 1 FHD",
                "stream_icon":"//images.example.test/channel logo.png",
                "category_id":"live-cat"
              }
            ]
            """.utf8),
            "get_vod_categories": Data(#"[{"category_id":"movie-cat","category_name":"MOVIES - PLATINUM VIP [مترجم]"}]"#.utf8),
            "get_vod_streams": Data("""
            [
              {
                "stream_id":"601",
                "name":"MOVIES - PLATINUM VIP [مترجم]",
                "title":"Real Movie Title",
                "stream_icon":"http://images.example.test/movie poster.jpg",
                "category_id":"movie-cat",
                "container_extension":"mkv"
              }
            ]
            """.utf8),
            "get_series_categories": Data(#"[{"category_id":"series-cat","category_name":"يعرض حاليا تركي"}]"#.utf8),
            "get_series": Data("""
            [
              {
                "series_id":"701",
                "name":"يعرض حاليا تركي",
                "title":"Real Series Title",
                "cover":"https://images.example.test/series.jpg",
                "category_id":"series-cat"
              }
            ]
            """.utf8),
            "get_short_epg": Data(#"{"epg_listings":[]}"#.utf8)
        ]))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        let catalog = try await service.loadCatalog(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)

        XCTAssertEqual(catalog.live.first?.title, "BEIN SPORTS 1 FHD")
        XCTAssertEqual(catalog.live.first?.category, "BEIN SPORTS")
        XCTAssertEqual(catalog.live.first?.artworkURL?.scheme, "https")
        XCTAssertEqual(catalog.live.first?.artworkURL?.lastPathComponent, "channel logo.png")

        XCTAssertEqual(catalog.movies.first?.title, "Real Movie Title")
        XCTAssertEqual(catalog.movies.first?.category, "MOVIES - PLATINUM VIP [مترجم]")
        XCTAssertEqual(catalog.movies.first?.artworkURL?.scheme, "http")
        XCTAssertEqual(catalog.movies.first?.containerExtension, "mkv")

        XCTAssertEqual(catalog.series.first?.title, "Real Series Title")
        XCTAssertEqual(catalog.series.first?.category, "يعرض حاليا تركي")
        XCTAssertEqual(catalog.series.first?.artworkURL?.scheme, "https")
    }

    func testXtreamCatalogUsesProviderSpecificNameFieldsWhenNameEqualsCategory() async throws {
        let service = XtreamHTTPService(session: .stubByAction([
            "get_live_categories": Data(#"[{"category_id":"live-cat","category_name":"Sports Section"}]"#.utf8),
            "get_live_streams": Data(#"[{"stream_id":"510","name":"Sports Section","stream_name":"Actual Channel","category_id":"live-cat"}]"#.utf8),
            "get_vod_categories": Data(#"[{"category_id":"movie-cat","category_name":"MOVIES - 2025-2026 [مترجم]"}]"#.utf8),
            "get_vod_streams": Data(#"[{"stream_id":"610","name":"MOVIES - 2025-2026 [مترجم]","stream_name":"Actual Movie","category_id":"movie-cat","stream_icon":"https://images.example.test/movie.jpg"}]"#.utf8),
            "get_series_categories": Data(#"[{"category_id":"series-cat","category_name":"يعرض حاليا تركي"}]"#.utf8),
            "get_series": Data(#"[{"series_id":"710","name":"يعرض حاليا تركي","series_name":"Actual Series","category_id":"series-cat","cover":"https://images.example.test/series.jpg"}]"#.utf8),
            "get_short_epg": Data(#"{"epg_listings":[]}"#.utf8)
        ]))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        let catalog = try await service.loadCatalog(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)

        XCTAssertEqual(catalog.live.first?.title, "Actual Channel")
        XCTAssertEqual(catalog.movies.first?.title, "Actual Movie")
        XCTAssertEqual(catalog.series.first?.title, "Actual Series")
        XCTAssertNotEqual(catalog.movies.first?.title, catalog.movies.first?.category)
        XCTAssertNotEqual(catalog.series.first?.title, catalog.series.first?.category)
        XCTAssertEqual(catalog.hero.title, "Actual Movie")
        XCTAssertNotNil(catalog.hero.artworkURL)
    }

    func testXtreamCatalogPrefersSpecificAliasesBeforeGenericProviderName() async throws {
        let service = XtreamHTTPService(session: .stubByAction([
            "get_live_categories": Data(#"[{"category_id":"live-cat","category_name":"Premium Live"}]"#.utf8),
            "get_live_streams": Data(#"[{"stream_id":"512","name":"PLATINUM VIP","stream_name":"Actual Live Channel","category_id":"live-cat"}]"#.utf8),
            "get_vod_categories": Data(#"[{"category_id":"movie-cat","category_name":"Premium Movies"}]"#.utf8),
            "get_vod_streams": Data(#"[{"stream_id":"612","name":"PLATINUM VIP","title":"Actual Movie Title","category_id":"movie-cat","container_extension":"mp4"}]"#.utf8),
            "get_series_categories": Data(#"[{"category_id":"series-cat","category_name":"Premium Series"}]"#.utf8),
            "get_series": Data(#"[{"series_id":"712","name":"PLATINUM VIP","series_name":"Actual Series Title","category_id":"series-cat"}]"#.utf8),
            "get_short_epg": Data(#"{"epg_listings":[]}"#.utf8)
        ]))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        let catalog = try await service.loadCatalog(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)

        XCTAssertEqual(catalog.live.first?.title, "Actual Live Channel")
        XCTAssertEqual(catalog.movies.first?.title, "Actual Movie Title")
        XCTAssertEqual(catalog.series.first?.title, "Actual Series Title")
        XCTAssertFalse(catalog.all.contains { $0.title == "PLATINUM VIP" })
    }

    func testXtreamCatalogNeverUsesAnyCategoryNameAsMovieTitle() async throws {
        let service = XtreamHTTPService(session: .stubByAction([
            "get_live_categories": Data(#"[]"#.utf8),
            "get_live_streams": Data(#"[]"#.utf8),
            "get_vod_categories": Data("""
            [
              {"category_id":"movie-cat","category_name":"MOVIES - 2025-2026 [مترجم]"},
              {"category_id":"arabic-cat","category_name":"أفلام عربية [FHD]"}
            ]
            """.utf8),
            "get_vod_streams": Data("""
            [
              {"stream_id":"613","name":"أفلام عربية [FHD]","category_id":"movie-cat","stream_icon":"https://images.example.test/one.jpg","container_extension":"mp4"},
              {"stream_id":"614","name":"Real Distinct Movie","category_id":"movie-cat","stream_icon":"https://images.example.test/two.jpg","container_extension":"mp4"}
            ]
            """.utf8),
            "get_series_categories": Data(#"[]"#.utf8),
            "get_series": Data(#"[]"#.utf8),
            "get_short_epg": Data(#"{"epg_listings":[]}"#.utf8)
        ]))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        let catalog = try await service.loadCatalog(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)

        XCTAssertEqual(catalog.movies.map(\.id), ["613", "614"])
        XCTAssertEqual(catalog.movies.first?.title, String(localized: "media.untitled"))
        XCTAssertEqual(catalog.movies.last?.title, "Real Distinct Movie")
        XCTAssertFalse(catalog.movies.contains { $0.title == "MOVIES - 2025-2026 [مترجم]" })
        XCTAssertFalse(catalog.movies.contains { $0.title == "أفلام عربية [FHD]" })
        XCTAssertEqual(catalog.movieCategories.map(\.name), ["MOVIES - 2025-2026 [مترجم]", "أفلام عربية [FHD]"])
    }

    func testXtreamCatalogNeverFallsBackToCategoryNameAsItemTitle() async throws {
        let service = XtreamHTTPService(session: .stubByAction([
            "get_live_categories": Data(#"[{"category_id":"live-cat","category_name":"PLATINUM VIP"}]"#.utf8),
            "get_live_streams": Data(#"[{"stream_id":"511","name":"PLATINUM VIP","category_id":"live-cat"}]"#.utf8),
            "get_vod_categories": Data(#"[{"category_id":"movie-cat","category_name":"MOVIES - 2025-2026 [مترجم]"}]"#.utf8),
            "get_vod_streams": Data(#"[{"stream_id":"611","name":"MOVIES - 2025-2026 [مترجم]","category_id":"movie-cat","stream_icon":"https://images.example.test/movie.jpg"}]"#.utf8),
            "get_series_categories": Data(#"[{"category_id":"series-cat","category_name":"يعرض حاليا عربي"}]"#.utf8),
            "get_series": Data(#"[{"series_id":"711","name":"يعرض حاليا عربي","category_id":"series-cat","cover":"https://images.example.test/series.jpg"}]"#.utf8),
            "get_short_epg": Data(#"{"epg_listings":[]}"#.utf8)
        ]))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "http://service.example.test")!

        let catalog = try await service.loadCatalog(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)

        XCTAssertEqual(catalog.live.first?.title, String(localized: "media.untitled"))
        XCTAssertEqual(catalog.movies.first?.title, String(localized: "media.untitled"))
        XCTAssertEqual(catalog.series.first?.title, String(localized: "media.untitled"))
        XCTAssertNotEqual(catalog.live.first?.title, catalog.live.first?.category)
        XCTAssertNotEqual(catalog.movies.first?.title, catalog.movies.first?.category)
        XCTAssertNotEqual(catalog.series.first?.title, catalog.series.first?.category)
    }

    @MainActor
    func testRealCatalogReplacesMockCatalogWithoutMixingDemoContent() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusRealCatalogReplace-\(UUID().uuidString)")!
        let service = XtreamHTTPService(session: .stubByAction([
            "get_live_categories": Data(#"[{"category_id":"live-real","category_name":"Live Real"}]"#.utf8),
            "get_live_streams": Data(#"[{"stream_id":"901","name":"Real Live","category_id":"live-real"}]"#.utf8),
            "get_vod_categories": Data(#"[{"category_id":"movie-real","category_name":"Movie Real"}]"#.utf8),
            "get_vod_streams": Data(#"[{"stream_id":"902","name":"Real Movie","category_id":"movie-real","container_extension":"mp4"}]"#.utf8),
            "get_series_categories": Data(#"[{"category_id":"series-real","category_name":"Series Real"}]"#.utf8),
            "get_series": Data(#"[{"series_id":"903","name":"Real Series","category_id":"series-real"}]"#.utf8),
            "get_short_epg": Data(#"{"epg_listings":[]}"#.utf8)
        ]))
        let appState = AppState(services: testServices(
            defaults: defaults,
            supabase: HostedMockSupabaseService(),
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Real Catalog", username: "user", password: "pass")

        XCTAssertEqual(appState.route, .home, appState.errorMessage ?? "No error message.")
        XCTAssertEqual(appState.catalog.live.map(\.title), ["Real Live"])
        XCTAssertEqual(appState.catalog.movies.map(\.title), ["Real Movie"])
        XCTAssertEqual(appState.catalog.series.map(\.title), ["Real Series"])
        XCTAssertFalse(appState.catalog.all.contains { $0.title.hasPrefix("Swift") || $0.title == "Gold Premiere" })
    }

    @MainActor
    func testCredentialsAreNotSavedBeforeSuccessfulAuthentication() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusNoCredentialSave-\(UUID().uuidString)")!
        let credentialStore = SpyCredentialStore()
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: ThrowingXtreamService(error: XtreamError.authenticationFailed),
            credentialStore: credentialStore
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Test", username: "user", password: "pass")

        XCTAssertFalse(credentialStore.didSave)
        XCTAssertTrue(appState.accounts.isEmpty)
        XCTAssertEqual(appState.errorMessage, String(localized: "error.account_authentication"))
    }

    @MainActor
    func testMissingServiceHostMapsToSafeErrorAndDoesNotSaveCredentials() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusMissingHost-\(UUID().uuidString)")!
        let credentialStore = SpyCredentialStore()
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: XtreamHTTPService(),
            credentialStore: credentialStore
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Test", username: "user", password: "pass")

        XCTAssertFalse(credentialStore.didSave)
        XCTAssertEqual(appState.errorMessage, String(localized: "error.service_host_missing"))
    }

    func testKeychainCredentialLifecycleAndDuplicateUpdate() throws {
        let store = KeychainCredentialStore()
        let accountID = UUID()
        store.deleteCredentials(accountID: accountID)
        defer { store.deleteCredentials(accountID: accountID) }

        try store.saveCredentials(username: "user-one", password: "pass-one", accountID: accountID)
        XCTAssertEqual(try store.credentials(for: accountID), IPTVCredentials(username: "user-one", password: "pass-one"))

        try store.saveCredentials(username: "user-two", password: "pass-two", accountID: accountID)
        XCTAssertEqual(try store.credentials(for: accountID), IPTVCredentials(username: "user-two", password: "pass-two"))

        store.deleteCredentials(accountID: accountID)
        XCTAssertThrowsError(try store.credentials(for: accountID)) { error in
            XCTAssertEqual(error as? CredentialStoreError, .missing)
        }
    }

    func testXtreamMalformedResponseMapsToInvalidResponse() async throws {
        let service = XtreamHTTPService(session: .stub(statusCode: 200, body: Data("not-json".utf8)))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "https://service.example.test")!

        do {
            _ = try await service.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)
            XCTFail("Malformed response should fail.")
        } catch XtreamError.invalidResponse {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testXtreamNetworkFailureMapsToNetworkFailure() async throws {
        let service = XtreamHTTPService(session: .stub(error: URLError(.notConnectedToInternet)))
        var store = try await MockSupabaseService().validateStoreCode("DEMO").store
        store.xtreamBaseURL = URL(string: "https://service.example.test")!

        do {
            _ = try await service.authenticate(credentials: IPTVCredentials(username: "user", password: "pass"), store: store)
            XCTFail("Network failure should fail.")
        } catch XtreamError.networkFailure {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    @MainActor
    func testCatalogDuplicateProviderIDsDoNotCrashAndUseCompositeLibraryKeys() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusDuplicateCatalog-\(UUID().uuidString)")!
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: DuplicateCatalogXtreamService(),
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Duplicate Test", username: "user", password: "pass")

        XCTAssertEqual(appState.route, .home, appState.errorMessage ?? "No error message.")
        XCTAssertEqual(appState.catalog.live.map(\.id), ["46976"])
        XCTAssertEqual(appState.catalog.movies.map(\.id), ["46976", "46976"])
        XCTAssertEqual(appState.catalog.series.map(\.id), ["46976", "46976", "46976"])

        let live = try XCTUnwrap(appState.catalog.live.first)
        let movie = try XCTUnwrap(appState.catalog.movies.first)
        let series = try XCTUnwrap(appState.catalog.series.first)
        XCTAssertEqual(live.libraryKey, "live:live:46976:0")
        XCTAssertEqual(movie.libraryKey, "movie:movies:46976:0")
        XCTAssertEqual(series.libraryKey, "series:series:46976:0")
        XCTAssertEqual(appState.catalog.movies.map(\.renderKey), ["movie:movies:46976:0", "movie:movies:46976:1"])
        XCTAssertEqual(appState.catalog.series.map(\.renderKey), ["series:series:46976:0", "series:series:46976:1", "series:series-alt:46976:0"])
        XCTAssertEqual(Set(appState.catalog.series.map(\.renderKey)).count, appState.catalog.series.count)

        appState.toggleFavorite(movie)
        XCTAssertEqual(appState.catalog.favorites.map(\.title), ["Movie 46976 A"])

        appState.recordPlaybackStart(live)
        XCTAssertEqual(appState.catalog.recentlyWatchedLive.map(\.title), ["Live 46976"])
        XCTAssertEqual(appState.catalog.watchHistory.first?.title, "Live 46976")

        appState.savePlaybackProgress(item: series, position: 50, duration: 100)
        XCTAssertEqual(appState.catalog.series.first?.progress, 0.5)
        XCTAssertEqual(appState.catalog.live.first?.progress, 0)
        XCTAssertEqual(appState.catalog.movies.first?.progress, 0)
    }

    @MainActor
    func testLegacyRawLibraryIDsAreMigratedDeterministicallyWithoutCrashing() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusLegacyDuplicateCatalog-\(UUID().uuidString)")!
        let library = UserDefaultsLibraryRepository(defaults: defaults)
        let credentials = InMemoryCredentialStore()
        let appState = AppState(services: AppServices(
            supabase: MockSupabaseService(),
            xtream: DuplicateCatalogXtreamService(),
            credentialStore: credentials,
            accountRepository: UserDefaultsAccountRepository(defaults: defaults),
            libraryRepository: library,
            parentalRepository: UserDefaultsParentalRepository(defaults: defaults),
            titleRepository: UserDefaultsTitleResolutionRepository(defaults: defaults),
            preferences: UserDefaultsAppPreferences(defaults: defaults)
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Legacy Duplicate Test", username: "user", password: "pass")
        let account = try XCTUnwrap(appState.selectedAccount)

        library.toggleFavorite(itemID: "46976", accountID: account.id)
        library.recordWatch(itemID: "46976", accountID: account.id)
        library.savePlaybackProgress(
            PlaybackProgress(itemID: "46976", positionSeconds: 25, durationSeconds: 100, updatedAt: Date()),
            accountID: account.id
        )

        await appState.selectAccount(account)

        XCTAssertEqual(appState.route, .home, appState.errorMessage ?? "No error message.")
        XCTAssertEqual(appState.catalog.favorites.map(\.title), ["Live 46976"])
        XCTAssertEqual(appState.catalog.watchHistory.map(\.title), ["Live 46976"])
        XCTAssertEqual(appState.catalog.live.first?.progress, 0.25)
        XCTAssertEqual(appState.catalog.movies.first?.progress, 0)
        XCTAssertEqual(appState.catalog.series.first?.progress, 0)
    }

    @MainActor
    func testCatalogLoadIsNotRepeatedByLocalStateApplication() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusLoadLoop-\(UUID().uuidString)")!
        let service = DuplicateCatalogXtreamService()
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Load Loop Test", username: "user", password: "pass")

        XCTAssertEqual(service.loadCatalogCount, 1)
        let movie = try XCTUnwrap(appState.catalog.movies.first)
        appState.toggleFavorite(movie)
        appState.savePlaybackProgress(item: movie, position: 10, duration: 100)
        XCTAssertEqual(service.loadCatalogCount, 1)
    }

    @MainActor
    func testBottomNavigationRouteChangesDoNotReloadCatalog() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusTabNavigation-\(UUID().uuidString)")!
        let service = PlaybackRecordingXtreamService()
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Tabs", username: "user", password: "pass")

        XCTAssertEqual(service.loadCatalogCount, 1)
        appState.selectTab(.live)
        XCTAssertEqual(appState.route, .live)
        appState.selectTab(.movies)
        XCTAssertEqual(appState.route, .movies)
        appState.selectTab(.series)
        XCTAssertEqual(appState.route, .series)
        appState.selectTab(.settings)
        XCTAssertEqual(appState.route, .settings)
        XCTAssertEqual(service.loadCatalogCount, 1)
    }

    @MainActor
    func testLiveMovieAndEpisodeSelectionOpenDedicatedPlayerWithReturnRoute() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusPlayerRouting-\(UUID().uuidString)")!
        let service = PlaybackRecordingXtreamService()
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Playback", username: "user", password: "pass")

        let live = try XCTUnwrap(appState.catalog.live.first)
        await appState.openPlayer(for: live, returnRoute: .live)
        guard case .player(let livePlayerItem) = appState.route else {
            XCTFail("Live selection should open player.")
            return
        }
        XCTAssertEqual(livePlayerItem.kind, .live)
        XCTAssertEqual(livePlayerItem.title, live.title)
        XCTAssertEqual(livePlayerItem.playbackURL.pathExtension, "ts")
        XCTAssertEqual(service.streamURLRequests.last?.kind, .live)
        appState.closePlayer()
        XCTAssertEqual(appState.route, .live)

        let movie = try XCTUnwrap(appState.catalog.movies.first)
        await appState.openPlayer(for: movie, returnRoute: .movies)
        guard case .player(let moviePlayerItem) = appState.route else {
            XCTFail("Movie selection should open player.")
            return
        }
        XCTAssertEqual(moviePlayerItem.kind, .movie)
        XCTAssertEqual(moviePlayerItem.playbackURL.pathExtension, "mp4")
        XCTAssertEqual(service.streamURLRequests.last?.kind, .movie)
        appState.closePlayer()
        XCTAssertEqual(appState.route, .movies)

        let details = try await appState.detailsForSeries(try XCTUnwrap(appState.catalog.series.first))
        let episode = try XCTUnwrap(details.seasons.first?.episodes.first)
        let episodeItem = appState.mediaItem(for: episode, series: details)
        await appState.openPlayer(for: episodeItem, returnRoute: .series)
        guard case .player(let episodePlayerItem) = appState.route else {
            XCTFail("Episode selection should open player.")
            return
        }
        XCTAssertEqual(episodePlayerItem.kind, .episode)
        XCTAssertEqual(episodePlayerItem.id, episode.id)
        XCTAssertEqual(episodePlayerItem.playbackURL.pathExtension, "mkv")
        XCTAssertEqual(service.streamURLRequests.last?.kind, .episode)
        appState.closePlayer()
        XCTAssertEqual(appState.route, .series)
    }

    @MainActor
    func testPlayerFullscreenStateEntersAndExits() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusFullscreen-\(UUID().uuidString)")!
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: PlaybackRecordingXtreamService(),
            credentialStore: InMemoryCredentialStore()
        ))

        XCTAssertFalse(appState.isPlayerFullscreen)
        appState.setPlayerFullscreen(true)
        XCTAssertTrue(appState.isPlayerFullscreen)
        appState.closePlayer()
        XCTAssertFalse(appState.isPlayerFullscreen)
    }

    @MainActor
    func testInvalidPlaybackURLReturnsSafeErrorWithoutChangingRoute() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusPlaybackFailure-\(UUID().uuidString)")!
        let service = PlaybackRecordingXtreamService()
        service.streamError = XtreamError.invalidResponse
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Playback Failure", username: "user", password: "pass")
        appState.selectTab(.live)
        await appState.openPlayer(for: try XCTUnwrap(appState.catalog.live.first), returnRoute: .live)

        XCTAssertEqual(appState.route, .live)
        XCTAssertEqual(appState.errorMessage, String(localized: "error.playback_malformed"))
    }

    func testPlayerControlsAutoHideOnlyWhilePlayingWithoutFailure() {
        var state = PlayerControlsState()

        state.playbackStarted()
        XCTAssertTrue(state.isVisible)
        XCTAssertTrue(state.canAutoHide)

        state.autoHideIfAllowed()
        XCTAssertFalse(state.isVisible)
    }

    func testPlayerControlsRemainVisibleWhilePausedOrFailedAndTapToggles() {
        var state = PlayerControlsState()

        state.playbackStarted()
        state.playbackPaused()
        state.autoHideIfAllowed()
        XCTAssertTrue(state.isVisible)
        XCTAssertFalse(state.canAutoHide)

        state.toggleVisibility()
        XCTAssertFalse(state.isVisible)
        state.toggleVisibility()
        XCTAssertTrue(state.isVisible)

        state.playbackFailed()
        state.autoHideIfAllowed()
        XCTAssertTrue(state.isVisible)
        XCTAssertFalse(state.canAutoHide)
    }

    @MainActor
    func testDedicatedCardRoutesUseNonNestedMediaCardLabels() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusCardRoutes-\(UUID().uuidString)")!
        let service = PlaybackRecordingXtreamService()
        let appState = AppState(services: testServices(
            defaults: defaults,
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Cards", username: "user", password: "pass")

        let live = try XCTUnwrap(appState.catalog.live.first)
        await appState.openPlayer(for: live, returnRoute: .live)
        XCTAssertTrue(appState.route.isPlayer)

        let movie = try XCTUnwrap(appState.catalog.movies.first)
        appState.debugLogTap(page: "movies", item: movie, action: "details_opened")
        XCTAssertEqual(movie.kind, .movie)

        let series = try XCTUnwrap(appState.catalog.series.first)
        appState.debugLogTap(page: "series", item: series, action: "details_opened")
        XCTAssertEqual(series.kind, .series)
        XCTAssertEqual(service.loadCatalogCount, 1)
    }

    @MainActor
    func testTitleEnrichmentResolvesGenericMovieAndSeriesTitlesFromDetails() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusTitleEnrichment-\(UUID().uuidString)")!
        let service = TitleEnrichmentXtreamService()
        let appState = AppState(services: testServices(
            defaults: defaults,
            supabase: HostedMockSupabaseService(),
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Titles", username: "user", password: "pass")

        try await waitFor {
            appState.catalog.movies.first(where: { $0.id == "movie-generic-1" })?.title == "Last Shift (2014)"
            && appState.catalog.series.first(where: { $0.id == "series-generic-1" })?.title == "Real Series Name"
        }

        let movie = try XCTUnwrap(appState.catalog.movies.first(where: { $0.id == "movie-generic-1" }))
        XCTAssertEqual(movie.category, "MOVIES - 2025-2026 [مترجم]")
        XCTAssertEqual(movie.containerExtension, "mp4")
        XCTAssertEqual(movie.artworkURL?.lastPathComponent, "movie.jpg")
        XCTAssertEqual(service.movieDetailRequests, ["movie-generic-1"])

        let series = try XCTUnwrap(appState.catalog.series.first(where: { $0.id == "series-generic-1" }))
        XCTAssertEqual(series.category, "يعرض حاليا تركي")
        XCTAssertEqual(series.artworkURL?.lastPathComponent, "series.jpg")
        XCTAssertEqual(service.seriesDetailRequests, ["series-generic-1"])
    }

    @MainActor
    func testTitleEnrichmentCachePreventsRepeatedDetailRequests() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusTitleCache-\(UUID().uuidString)")!
        let credentialStore = InMemoryCredentialStore()
        let service = TitleEnrichmentXtreamService()
        let appState = AppState(services: testServices(
            defaults: defaults,
            supabase: HostedMockSupabaseService(),
            xtream: service,
            credentialStore: credentialStore
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Titles", username: "user", password: "pass")
        try await waitFor { service.movieDetailRequests.count == 1 && service.seriesDetailRequests.count == 1 }
        let account = try XCTUnwrap(appState.selectedAccount)

        await appState.selectAccount(account)
        try await waitFor {
            appState.catalog.movies.first(where: { $0.id == "movie-generic-1" })?.title == "Last Shift (2014)"
        }

        XCTAssertEqual(service.loadCatalogCount, 2)
        XCTAssertEqual(service.movieDetailRequests, ["movie-generic-1"])
        XCTAssertEqual(service.seriesDetailRequests, ["series-generic-1"])
    }

    @MainActor
    func testTitleEnrichmentContinuesBeyondFirstBatchOfSuspiciousItems() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusTitleBatching-\(UUID().uuidString)")!
        let service = TitleEnrichmentXtreamService(extraGenericMovieCount: 30, extraGenericSeriesCount: 30)
        let appState = AppState(services: testServices(
            defaults: defaults,
            supabase: HostedMockSupabaseService(),
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Titles", username: "user", password: "pass")

        try await waitFor(timeout: 6) {
            appState.catalog.movies.first(where: { $0.id == "movie-generic-30" })?.title == "Resolved Movie 30"
            && appState.catalog.series.first(where: { $0.id == "series-generic-30" })?.title == "Resolved Series 30"
        }

        XCTAssertTrue(service.movieDetailRequests.contains("movie-generic-30"))
        XCTAssertTrue(service.seriesDetailRequests.contains("series-generic-30"))
    }

    @MainActor
    func testTitleEnrichmentPreservesLegitimateDuplicateTitlesAndMapsUnknownLive() async throws {
        let defaults = UserDefaults(suiteName: "SwiftPlusTitleDuplicates-\(UUID().uuidString)")!
        let service = TitleEnrichmentXtreamService(includeLegitimateDuplicates: true)
        let appState = AppState(services: testServices(
            defaults: defaults,
            supabase: HostedMockSupabaseService(),
            xtream: service,
            credentialStore: InMemoryCredentialStore()
        ))

        appState.chooseLanguage(.english)
        await appState.activateStore(code: "DEMO")
        await appState.addAccount(displayName: "Titles", username: "user", password: "pass")
        try await waitFor { appState.catalog.live.filter { $0.title == String(localized: "media.unknown_channel") }.count == 3 }

        XCTAssertEqual(appState.catalog.movies.filter { $0.title == "Shared Real Title" }.count, 2)
        XCTAssertTrue(appState.catalog.movies.contains { $0.id == "movie-duplicate-1" && $0.title == "Shared Real Title" })
        XCTAssertTrue(appState.catalog.movies.contains { $0.id == "movie-duplicate-2" && $0.title == "Shared Real Title" })
    }
}

private func waitFor(
    timeout: TimeInterval = 3,
    condition: @escaping @MainActor () -> Bool
) async throws {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if await condition() { return }
        try await Task.sleep(nanoseconds: 50_000_000)
    }
    XCTFail("Timed out waiting for condition.")
}

private func testServices(
    defaults: UserDefaults,
    supabase: SupabaseServicing = MockSupabaseService(),
    xtream: XtreamServicing,
    credentialStore: CredentialStore
) -> AppServices {
    AppServices(
        supabase: supabase,
        xtream: xtream,
        credentialStore: credentialStore,
        accountRepository: UserDefaultsAccountRepository(defaults: defaults),
        libraryRepository: UserDefaultsLibraryRepository(defaults: defaults),
        parentalRepository: UserDefaultsParentalRepository(defaults: defaults),
        titleRepository: UserDefaultsTitleResolutionRepository(defaults: defaults),
        preferences: UserDefaultsAppPreferences(defaults: defaults)
    )
}

private struct HostedMockSupabaseService: SupabaseServicing {
    func validateStoreCode(_ storeCode: String) async throws -> StoreRuntimeContext {
        var context = try await MockSupabaseService().validateStoreCode("DEMO")
        context.store.xtreamBaseURL = URL(string: "http://service.example.test")!
        return context
    }

    func getStoreRuntimeConfig(storeID: UUID, activationToken: String) async throws -> StorePublicConfig {
        var store = try await MockSupabaseService().getStoreRuntimeConfig(storeID: storeID, activationToken: activationToken)
        store.xtreamBaseURL = URL(string: "http://service.example.test")!
        return store
    }
}

private final class SpyCredentialStore: CredentialStore {
    private var storage: [UUID: IPTVCredentials] = [:]
    private(set) var didSave = false

    func saveCredentials(username: String, password: String, accountID: UUID) throws {
        didSave = true
        storage[accountID] = IPTVCredentials(username: username, password: password)
    }

    func credentials(for accountID: UUID) throws -> IPTVCredentials {
        guard let credentials = storage[accountID] else { throw CredentialStoreError.missing }
        return credentials
    }

    func deleteCredentials(accountID: UUID) {
        storage.removeValue(forKey: accountID)
    }
}

private struct ThrowingXtreamService: XtreamServicing {
    var error: Error

    func authenticate(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> XtreamAccountInfo { throw error }
    func liveCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] { throw error }
    func liveStreams(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] { throw error }
    func vodCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] { throw error }
    func movies(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] { throw error }
    func movieDetails(movieID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> MediaItem { throw error }
    func seriesCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] { throw error }
    func series(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] { throw error }
    func seriesDetails(seriesID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> SeriesDetails { throw error }
    func epg(streamID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [EPGProgram] { throw error }
    func loadCatalog(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> CatalogSnapshot { throw error }
    func streamURL(for item: MediaItem, credentials: IPTVCredentials, store: StorePublicConfig) throws -> URL { throw error }
}

private final class DuplicateCatalogXtreamService: XtreamServicing {
    private(set) var loadCatalogCount = 0

    func authenticate(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> XtreamAccountInfo {
        XtreamAccountInfo(
            username: credentials.username,
            status: "Active",
            expiresAt: store.expiresAt,
            activeConnections: 1,
            maxConnections: 2,
            allowedOutputFormats: ["ts"],
            timezone: "UTC"
        )
    }

    func liveCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        duplicateSnapshot.liveCategories
    }

    func liveStreams(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        duplicateSnapshot.live
    }

    func vodCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        duplicateSnapshot.movieCategories
    }

    func movies(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        duplicateSnapshot.movies
    }

    func movieDetails(movieID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> MediaItem {
        duplicateSnapshot.movies.first ?? duplicateSnapshot.hero
    }

    func seriesCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        duplicateSnapshot.seriesCategories
    }

    func series(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        duplicateSnapshot.series
    }

    func seriesDetails(seriesID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> SeriesDetails {
        SeriesDetails(id: seriesID, title: "Series 46976", plot: nil, artworkURL: nil, seasons: [])
    }

    func epg(streamID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [EPGProgram] {
        []
    }

    func loadCatalog(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> CatalogSnapshot {
        loadCatalogCount += 1
        return duplicateSnapshot
    }

    func streamURL(for item: MediaItem, credentials: IPTVCredentials, store: StorePublicConfig) throws -> URL {
        item.playbackURL
    }

    private var duplicateSnapshot: CatalogSnapshot {
        let demoURL = URL(string: "https://media.example.test/stream.m3u8")!
        let live = MediaItem(id: "46976", title: "Live 46976", subtitle: "Live", kind: .live, categoryID: "live", category: "Live", playbackURL: demoURL)
        let movieA = MediaItem(id: "46976", title: "Movie 46976 A", subtitle: "Movie", kind: .movie, categoryID: "movies", category: "Movies", playbackURL: demoURL)
        let movieB = MediaItem(id: "46976", title: "Movie 46976 B", subtitle: "Movie", kind: .movie, categoryID: "movies", category: "Movies", playbackURL: demoURL)
        let seriesA = MediaItem(id: "46976", title: "Series 46976 A", subtitle: "Series", kind: .series, categoryID: "series", category: "Series", playbackURL: demoURL)
        let seriesB = MediaItem(id: "46976", title: "Series 46976 B", subtitle: "Series", kind: .series, categoryID: "series", category: "Series", playbackURL: demoURL)
        let seriesC = MediaItem(id: "46976", title: "Series 46976 C", subtitle: "Series", kind: .series, categoryID: "series-alt", category: "Series Alt", playbackURL: demoURL)
        return CatalogSnapshot(
            hero: movieA,
            liveCategories: [MediaCategory(id: "live", name: "Live", kind: .live, isAdult: false)],
            movieCategories: [MediaCategory(id: "movies", name: "Movies", kind: .movie, isAdult: false)],
            seriesCategories: [
                MediaCategory(id: "series", name: "Series", kind: .series, isAdult: false),
                MediaCategory(id: "series-alt", name: "Series Alt", kind: .series, isAdult: false)
            ],
            live: [live],
            movies: [movieA, movieB],
            series: [seriesA, seriesB, seriesC],
            favorites: [],
            recentlyWatchedLive: [],
            watchHistory: [],
            continueWatching: []
        )
    }
}

private final class TitleEnrichmentXtreamService: XtreamServicing {
    private let lock = NSLock()
    private var storedLoadCatalogCount = 0
    private var storedMovieDetailRequests: [String] = []
    private var storedSeriesDetailRequests: [String] = []
    var includeLegitimateDuplicates: Bool
    var extraGenericMovieCount: Int
    var extraGenericSeriesCount: Int

    var loadCatalogCount: Int {
        lock.withLock { storedLoadCatalogCount }
    }

    var movieDetailRequests: [String] {
        lock.withLock { storedMovieDetailRequests }
    }

    var seriesDetailRequests: [String] {
        lock.withLock { storedSeriesDetailRequests }
    }

    init(
        includeLegitimateDuplicates: Bool = false,
        extraGenericMovieCount: Int = 0,
        extraGenericSeriesCount: Int = 0
    ) {
        self.includeLegitimateDuplicates = includeLegitimateDuplicates
        self.extraGenericMovieCount = extraGenericMovieCount
        self.extraGenericSeriesCount = extraGenericSeriesCount
    }

    func authenticate(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> XtreamAccountInfo {
        XtreamAccountInfo(
            username: credentials.username,
            status: "Active",
            expiresAt: store.expiresAt,
            activeConnections: 1,
            maxConnections: 2,
            allowedOutputFormats: ["ts", "mp4"],
            timezone: "UTC"
        )
    }

    func liveCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        catalog.liveCategories
    }

    func liveStreams(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        catalog.live
    }

    func vodCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        catalog.movieCategories
    }

    func movies(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        catalog.movies
    }

    func movieDetails(movieID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> MediaItem {
        lock.withLock { storedMovieDetailRequests.append(movieID) }
        let base = catalog.movies.first(where: { $0.id == movieID }) ?? catalog.hero
        var item = base
        if movieID == "movie-generic-1" {
            item.title = "Last Shift (2014)"
        } else if movieID.hasPrefix("movie-generic-") {
            item.title = "Resolved Movie \(movieID.replacingOccurrences(of: "movie-generic-", with: ""))"
        }
        return item
    }

    func seriesCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        catalog.seriesCategories
    }

    func series(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        catalog.series
    }

    func seriesDetails(seriesID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> SeriesDetails {
        lock.withLock { storedSeriesDetailRequests.append(seriesID) }
        return SeriesDetails(
            id: seriesID,
            title: resolvedSeriesTitle(for: seriesID),
            plot: nil,
            artworkURL: catalog.series.first(where: { $0.id == seriesID })?.artworkURL,
            seasons: []
        )
    }

    private func resolvedSeriesTitle(for seriesID: String) -> String {
        if seriesID == "series-generic-1" { return "Real Series Name" }
        if seriesID.hasPrefix("series-generic-") {
            return "Resolved Series \(seriesID.replacingOccurrences(of: "series-generic-", with: ""))"
        }
        return "Series"
    }

    func epg(streamID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [EPGProgram] {
        []
    }

    func loadCatalog(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> CatalogSnapshot {
        lock.withLock { storedLoadCatalogCount += 1 }
        return catalog
    }

    func streamURL(for item: MediaItem, credentials: IPTVCredentials, store: StorePublicConfig) throws -> URL {
        item.playbackURL
    }

    private var catalog: CatalogSnapshot {
        let demoURL = URL(string: "https://media.example.test/stream")!
        let lives = [
            MediaItem(id: "live-1", title: "PLATINUM VIP", subtitle: "Premium", kind: .live, categoryID: "premium", category: "Premium", playbackURL: demoURL),
            MediaItem(id: "live-2", title: "PLATINUM VIP", subtitle: "Premium", kind: .live, categoryID: "premium", category: "Premium", playbackURL: demoURL),
            MediaItem(id: "live-3", title: "PLATINUM VIP", subtitle: "Premium", kind: .live, categoryID: "premium", category: "Premium", playbackURL: demoURL)
        ]
        var movies = [
            MediaItem(
                id: "movie-generic-1",
                title: "MOVIES - 2025-2026 [مترجم]",
                subtitle: "MOVIES - 2025-2026 [مترجم]",
                kind: .movie,
                categoryID: "movie-cat",
                category: "MOVIES - 2025-2026 [مترجم]",
                artworkURL: URL(string: "https://images.example.test/movie.jpg"),
                playbackURL: demoURL,
                containerExtension: "mp4"
            )
        ]
        if includeLegitimateDuplicates {
            movies.append(contentsOf: [
                MediaItem(id: "movie-duplicate-1", title: "Shared Real Title", subtitle: "Movies", kind: .movie, categoryID: "movie-cat", category: "Movies", playbackURL: demoURL, containerExtension: "mp4"),
                MediaItem(id: "movie-duplicate-2", title: "Shared Real Title", subtitle: "Movies", kind: .movie, categoryID: "movie-cat", category: "Movies", playbackURL: demoURL, containerExtension: "mp4")
            ])
        }
        if extraGenericMovieCount > 0 {
            movies.append(contentsOf: (2...extraGenericMovieCount).map { index in
                MediaItem(
                    id: "movie-generic-\(index)",
                    title: "MOVIES - 2025-2026 [مترجم]",
                    subtitle: "MOVIES - 2025-2026 [مترجم]",
                    kind: .movie,
                    categoryID: "movie-cat",
                    category: "MOVIES - 2025-2026 [مترجم]",
                    artworkURL: nil,
                    playbackURL: demoURL,
                    containerExtension: "mp4"
                )
            })
        }
        var series = [
            MediaItem(
                id: "series-generic-1",
                title: "يعرض حاليا تركي",
                subtitle: "يعرض حاليا تركي",
                kind: .series,
                categoryID: "series-cat",
                category: "يعرض حاليا تركي",
                artworkURL: URL(string: "https://images.example.test/series.jpg"),
                playbackURL: demoURL
            )
        ]
        if extraGenericSeriesCount > 0 {
            series.append(contentsOf: (2...extraGenericSeriesCount).map { index in
                MediaItem(
                    id: "series-generic-\(index)",
                    title: "يعرض حاليا تركي",
                    subtitle: "يعرض حاليا تركي",
                    kind: .series,
                    categoryID: "series-cat",
                    category: "يعرض حاليا تركي",
                    artworkURL: nil,
                    playbackURL: demoURL
                )
            })
        }
        return CatalogSnapshot(
            hero: movies[0],
            liveCategories: [MediaCategory(id: "premium", name: "Premium", kind: .live, isAdult: false)],
            movieCategories: [MediaCategory(id: "movie-cat", name: "MOVIES - 2025-2026 [مترجم]", kind: .movie, isAdult: false)],
            seriesCategories: [MediaCategory(id: "series-cat", name: "يعرض حاليا تركي", kind: .series, isAdult: false)],
            live: lives,
            movies: movies,
            series: series,
            favorites: [],
            recentlyWatchedLive: [],
            watchHistory: [],
            continueWatching: []
        )
    }
}

private final class PlaybackRecordingXtreamService: XtreamServicing {
    private(set) var loadCatalogCount = 0
    private(set) var streamURLRequests: [MediaItem] = []
    var streamError: Error?

    func authenticate(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> XtreamAccountInfo {
        XtreamAccountInfo(
            username: credentials.username,
            status: "Active",
            expiresAt: store.expiresAt,
            activeConnections: 1,
            maxConnections: 2,
            allowedOutputFormats: ["ts", "mp4", "mkv"],
            timezone: "UTC"
        )
    }

    func liveCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        catalog.liveCategories
    }

    func liveStreams(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        catalog.live
    }

    func vodCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        catalog.movieCategories
    }

    func movies(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        catalog.movies
    }

    func movieDetails(movieID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> MediaItem {
        catalog.movies.first(where: { $0.id == movieID }) ?? catalog.hero
    }

    func seriesCategories(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaCategory] {
        catalog.seriesCategories
    }

    func series(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [MediaItem] {
        catalog.series
    }

    func seriesDetails(seriesID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> SeriesDetails {
        SeriesDetails(
            id: seriesID,
            title: "Test Series",
            plot: nil,
            artworkURL: nil,
            seasons: [
                Season(
                    id: "1",
                    number: 1,
                    title: "Season 1",
                    episodes: [
                        Episode(
                            id: "episode-42",
                            title: "Episode 42",
                            episodeNumber: 1,
                            seasonNumber: 1,
                            plot: nil,
                            durationSeconds: 1800,
                            playbackURL: URL(string: "https://placeholder.invalid/episode.mkv")!,
                            containerExtension: "mkv"
                        )
                    ]
                )
            ]
        )
    }

    func epg(streamID: String, credentials: IPTVCredentials, store: StorePublicConfig) async throws -> [EPGProgram] {
        []
    }

    func loadCatalog(credentials: IPTVCredentials, store: StorePublicConfig) async throws -> CatalogSnapshot {
        loadCatalogCount += 1
        return catalog
    }

    func streamURL(for item: MediaItem, credentials: IPTVCredentials, store: StorePublicConfig) throws -> URL {
        if let streamError { throw streamError }
        streamURLRequests.append(item)
        let ext: String
        let prefix: String
        switch item.kind {
        case .live:
            prefix = "live"
            ext = "ts"
        case .movie:
            prefix = "movie"
            ext = item.containerExtension ?? "mp4"
        case .series, .episode:
            prefix = "series"
            ext = item.containerExtension ?? "mp4"
        }
        return URL(string: "https://service.example.test/\(prefix)/redacted/redacted/\(item.id).\(ext)")!
    }

    private var catalog: CatalogSnapshot {
        let live = MediaItem(id: "live-1", title: "Live One", subtitle: "News", kind: .live, categoryID: "news", category: "News", playbackURL: URL(string: "https://placeholder.invalid/live")!)
        let movie = MediaItem(id: "movie-1", title: "Movie One", subtitle: "Movies", kind: .movie, categoryID: "movies", category: "Movies", playbackURL: URL(string: "https://placeholder.invalid/movie")!, durationSeconds: 5400, containerExtension: "mp4")
        let series = MediaItem(id: "series-1", title: "Series One", subtitle: "Series", kind: .series, categoryID: "series", category: "Series", playbackURL: URL(string: "https://placeholder.invalid/series")!)
        return CatalogSnapshot(
            hero: movie,
            liveCategories: [MediaCategory(id: "news", name: "News", kind: .live, isAdult: false, renderOccurrence: 0)],
            movieCategories: [MediaCategory(id: "movies", name: "Movies", kind: .movie, isAdult: false, renderOccurrence: 0)],
            seriesCategories: [MediaCategory(id: "series", name: "Series", kind: .series, isAdult: false, renderOccurrence: 0)],
            live: [live],
            movies: [movie],
            series: [series],
            favorites: [],
            recentlyWatchedLive: [],
            watchHistory: [],
            continueWatching: []
        )
    }
}

private final class StubURLProtocol: URLProtocol {
    static var statusCode = 200
    static var body = Data()
    static var headers: [String: String]?
    static var error: Error?
    static var bodiesByAction: [String: Data]?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        if let error = Self.error {
            client?.urlProtocol(self, didFailWithError: error)
            return
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.statusCode, httpVersion: nil, headerFields: Self.headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.body(for: request))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func body(for request: URLRequest) -> Data {
        guard
            let bodiesByAction,
            let url = request.url,
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
            let action = components.queryItems?.first(where: { $0.name == "action" })?.value
        else {
            return body
        }
        return bodiesByAction[action] ?? body
    }
}

private extension URLSession {
    static func stub(statusCode: Int = 200, body: Data = Data(), headers: [String: String]? = nil, error: Error? = nil) -> URLSession {
        StubURLProtocol.statusCode = statusCode
        StubURLProtocol.body = body
        StubURLProtocol.headers = headers
        StubURLProtocol.error = error
        StubURLProtocol.bodiesByAction = nil
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    static func stubByAction(_ bodiesByAction: [String: Data], statusCode: Int = 200, headers: [String: String]? = ["Content-Type": "application/json"]) -> URLSession {
        StubURLProtocol.statusCode = statusCode
        StubURLProtocol.body = Data(#"{"user_info":{"auth":1,"status":"Active"}}"#.utf8)
        StubURLProtocol.headers = headers
        StubURLProtocol.error = nil
        StubURLProtocol.bodiesByAction = bodiesByAction
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }
}
