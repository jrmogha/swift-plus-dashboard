import Foundation

protocol SupabaseServicing {
    func validateStoreCode(_ storeCode: String) async throws -> StoreRuntimeContext
    func getStoreRuntimeConfig(storeID: UUID, activationToken: String) async throws -> StorePublicConfig
}

enum StoreValidationError: LocalizedError, Equatable {
    case invalidCode
    case backendUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidCode: String(localized: "store_code.error.invalid")
        case .backendUnavailable: String(localized: "store_code.error.network")
        }
    }
}

enum SupabaseServiceError: LocalizedError, Equatable {
    case httpStatus(Int, String?)

    var errorDescription: String? {
        switch self {
        case .httpStatus(let status, let reason):
            if let reason, !reason.isEmpty {
                return "backend_http_\(status)_\(reason)"
            }
            return "backend_http_\(status)"
        }
    }
}

private struct StoreValidationEnvelope: Decodable {
    var access: StoreAccessState
    var reason: StoreBlockReason?
    var store: StorePublicConfig?
    var announcements: [Announcement]?
    var activationToken: String?

    enum CodingKeys: String, CodingKey {
        case access
        case reason
        case store
        case announcements
        case activationToken
    }
}

private struct SupabaseErrorEnvelope: Decodable {
    var error: String?
    var reason: String?
}

struct SupabaseConfig {
    var url: URL
    var anonKey: String

    static var fromRuntime: SupabaseConfig? {
        fromEnvironment ?? fromBundle
    }

    static var fromEnvironment: SupabaseConfig? {
        guard
            let urlString = ProcessInfo.processInfo.environment["SUPABASE_URL"],
            let url = URL(string: urlString),
            let anonKey = ProcessInfo.processInfo.environment["SUPABASE_ANON_KEY"],
            isUsable(urlString),
            isUsable(anonKey)
        else {
            return nil
        }
        return SupabaseConfig(url: url, anonKey: anonKey)
    }

    static var fromBundle: SupabaseConfig? {
        guard
            let urlString = bundleString("SwiftPlusSupabaseURL") ?? bundleString("SUPABASE_URL"),
            let url = URL(string: urlString),
            let anonKey = bundleString("SwiftPlusSupabaseAnonKey") ?? bundleString("SUPABASE_ANON_KEY"),
            isUsable(urlString),
            isUsable(anonKey)
        else {
            return nil
        }
        return SupabaseConfig(url: url, anonKey: anonKey)
    }

    private static func bundleString(_ key: String) -> String? {
        Bundle.main.object(forInfoDictionaryKey: key) as? String
    }

    private static func isUsable(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && !trimmed.contains("$(") && !trimmed.contains("YOUR_")
    }
}

struct SupabaseHTTPService: SupabaseServicing {
    let config: SupabaseConfig
    let session: URLSession = .shared

    func validateStoreCode(_ storeCode: String) async throws -> StoreRuntimeContext {
        var request = URLRequest(url: config.url.appending(path: "functions/v1/validate_store_code"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["store_code": storeCode.normalizedStoreCode])

        let (data, response) = try await session.data(for: request)
        try Self.validate(response: response, data: data)
        let envelope = try JSONDecoder.backend.decode(StoreValidationEnvelope.self, from: data)
        guard let store = envelope.store else {
            throw StoreValidationError.invalidCode
        }
        return StoreRuntimeContext(
            store: store,
            access: envelope.access,
            reason: envelope.reason,
            announcements: envelope.announcements ?? [],
            activationToken: envelope.activationToken
        )
    }

    func getStoreRuntimeConfig(storeID: UUID, activationToken: String) async throws -> StorePublicConfig {
        var request = URLRequest(url: config.url.appending(path: "functions/v1/get_store_runtime_config"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload = [
            "store_id": storeID.uuidString.lowercased(),
            "activation_token": activationToken
        ]
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)
        try Self.validate(response: response, data: data)
        return try JSONDecoder.backend.decode(StorePublicConfig.self, from: data)
    }

    private static func validate(response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard 200..<300 ~= http.statusCode else {
            let envelope = try? JSONDecoder.backend.decode(SupabaseErrorEnvelope.self, from: data)
            throw SupabaseServiceError.httpStatus(http.statusCode, envelope?.reason ?? envelope?.error)
        }
    }
}

struct MockSupabaseService: SupabaseServicing {
    func validateStoreCode(_ storeCode: String) async throws -> StoreRuntimeContext {
        let normalized = storeCode.normalizedStoreCode
        let now = Date()
        let expired = Calendar.current.date(byAdding: .hour, value: -24, to: now) ?? now
        let activeExpiry = Calendar.current.date(byAdding: .day, value: 21, to: now) ?? now
        let blockedExpiry = Calendar.current.date(byAdding: .hour, value: -72, to: now) ?? now
        let isGrace = normalized == "GRACE"
        let isBlocked = normalized == "EXPIRED" || normalized == "DISABLED" || normalized == "MAINTENANCE"
        if normalized == "INVALID" {
            throw StoreValidationError.invalidCode
        }

        let store = StorePublicConfig(
            id: UUID(uuidString: "5F84C82D-AB4B-4068-9540-0877B1F4F1AD") ?? UUID(),
            name: isGrace ? "Grace Media" : "Swift+ Demo Store",
            storeCode: normalized,
            status: normalized == "DISABLED" ? .disabled : (normalized == "MAINTENANCE" ? .active : (isBlocked ? .expired : .active)),
            startsAt: Calendar.current.date(byAdding: .day, value: -10, to: now) ?? now,
            expiresAt: isBlocked ? blockedExpiry : (isGrace ? expired : activeExpiry),
            gracePeriodEnabled: !isBlocked,
            gracePeriodHours: 48,
            primaryColorHex: isGrace ? "#FFB84D" : "#F0BE47",
            secondaryColorHex: "#9E7A28",
            backgroundColorHex: "#070708",
            logoURL: nil,
            splashURL: nil,
            heroBannerURL: nil,
            supportURL: URL(string: "https://example.com/support"),
            supportWhatsApp: "+0000000000",
            supportMessage: isBlocked ? "Your store subscription is expired. Contact store support." : "Your store is in the grace period. Please contact support.",
            features: StoreFeatures(
                liveEnabled: true,
                moviesEnabled: true,
                seriesEnabled: true,
                favoritesEnabled: true,
                continueWatchingEnabled: true,
                parentalControlsEnabled: true,
                airplayEnabled: true,
                pictureInPictureEnabled: true
            ),
            xtreamBaseURL: normalized == "DEMO_HOSTED" ? URL(string: "https://service.example.test") : nil
        )

        return StoreRuntimeContext(
            store: store,
            access: isBlocked ? .blocked : (isGrace ? .grace : .allowed),
            reason: normalized == "DISABLED" ? .disabled : (normalized == "MAINTENANCE" ? .maintenance : (isBlocked ? .expired : nil)),
            announcements: [
                Announcement(
                    id: UUID(),
                    type: .popup,
                    title: "Welcome to Swift+",
                    body: "Mock mode is active. Connect Supabase credentials later for real store validation.",
                    imageURL: nil,
                    destinationURL: URL(string: "https://example.com"),
                    isActive: true,
                    tickerDurationSeconds: 6
                ),
                Announcement(
                    id: UUID(),
                    type: .ticker,
                    title: "Swift+",
                    body: "Use lawful and licensed streaming sources only.",
                    imageURL: nil,
                    destinationURL: nil,
                    isActive: true,
                    tickerDurationSeconds: 6
                )
            ],
            activationToken: "mock-activation-token"
        )
    }

    func getStoreRuntimeConfig(storeID: UUID, activationToken: String) async throws -> StorePublicConfig {
        try await validateStoreCode("DEMO").store
    }
}

extension JSONDecoder {
    static var backend: JSONDecoder {
        let decoder = JSONDecoder.app
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}
