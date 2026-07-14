import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct AppTheme: Equatable {
    var name: String
    var primary: Color
    var secondary: Color
    var background: Color

    static let swiftPlus = AppTheme(
        name: "Swift+",
        primary: Color(red: 0.94, green: 0.74, blue: 0.28),
        secondary: Color(red: 0.72, green: 0.56, blue: 0.20),
        background: Color(red: 0.03, green: 0.03, blue: 0.04)
    )
}

extension Color {
    init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&value)
        let red: Double
        let green: Double
        let blue: Double

        switch clean.count {
        case 6:
            red = Double((value & 0xFF0000) >> 16) / 255
            green = Double((value & 0x00FF00) >> 8) / 255
            blue = Double(value & 0x0000FF) / 255
        default:
            red = 0.94
            green = 0.74
            blue = 0.28
        }

        self.init(red: red, green: green, blue: blue)
    }
}

struct AppBackground: View {
    let theme: AppTheme

    var body: some View {
        LinearGradient(
            colors: [theme.background, .black, theme.primary.opacity(0.18)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

struct BrandMark: View {
    let size: CGFloat
    let theme: AppTheme

    var body: some View {
        ZStack {
            Circle()
                .fill(theme.primary.gradient)
            Text("+")
                .font(.system(size: size * 0.5, weight: .black, design: .rounded))
                .foregroundStyle(.black)
        }
        .frame(width: size, height: size)
        .shadow(color: theme.primary.opacity(0.45), radius: 18)
        .accessibilityHidden(true)
    }
}

struct StoreLogoMark: View {
    var logoURL: URL?
    var fallbackName: String
    var theme: AppTheme
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let logoURL {
                AsyncImage(url: logoURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                    default:
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityLabel(Text(fallbackName))
    }

    private var fallback: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(theme.primary.gradient)
            Text(String(fallbackName.prefix(1)).uppercased())
                .font(.system(size: size * 0.42, weight: .black, design: .rounded))
                .foregroundStyle(.black)
        }
    }
}

struct PrimaryButton: View {
    var title: String?
    var localizedTitle: String?
    var action: () -> Void

    init(title: String, action: @escaping () -> Void) {
        self.title = title
        self.localizedTitle = nil
        self.action = action
    }

    init(localizedTitle: String, action: @escaping () -> Void) {
        self.title = nil
        self.localizedTitle = localizedTitle
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if let title {
                    Text(title)
                } else if let localizedTitle {
                    Text(LocalizedStringKey(localizedTitle))
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }
}

struct LoadingOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.42).ignoresSafeArea()
            ProgressView("common.loading")
                .padding(24)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}

struct AccountRow: View {
    let account: SavedAccount

    var body: some View {
        HStack(spacing: 14) {
            StoreLogoMark(
                logoURL: account.logoURL,
                fallbackName: account.storeName,
                theme: .swiftPlus,
                size: 42
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(account.displayName)
                    .font(.headline)
                Text(account.storeName)
                    .foregroundStyle(.secondary)
                if let lastUsedAt = account.lastUsedAt {
                    Text(lastUsedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 6)
    }
}

struct MediaCard: View {
    let item: MediaItem
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) {
                content
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
            .focusEffectDisabled(false)
        } else {
            content
                .contentShape(Rectangle())
                .focusEffectDisabled(false)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [.gray.opacity(0.35), .black], startPoint: .top, endPoint: .bottom)
                if let artworkURL = item.artworkURL {
                    CachedAsyncImage(url: artworkURL) {
                        placeholderIcon
                    }
                } else {
                    placeholderIcon
                }
                if item.progress > 0 {
                    ProgressView(value: item.progress)
                        .tint(.yellow)
                        .padding(8)
                }
            }
            .frame(width: 170, height: 104)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Text(item.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
            Text(item.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if let currentProgram = item.currentProgram {
                Text(currentProgram.title)
                    .font(.caption2)
                    .foregroundStyle(.yellow)
                    .lineLimit(1)
            }
        }
        .frame(width: 170, alignment: .leading)
        .onAppear {
            debugLogMediaCardNameDiagnostic(item)
        }
    }

    private var placeholderIcon: some View {
        Image(systemName: item.kind == .live ? "tv.fill" : "play.rectangle.fill")
            .font(.largeTitle)
            .foregroundStyle(.white.opacity(0.85))
    }
}

#if DEBUG
private var loggedMediaCardNameDiagnostics = Set<String>()

private func debugLogMediaCardNameDiagnostic(_ item: MediaItem) {
    let key = "mediaCard:\(item.kind.rawValue)"
    guard loggedMediaCardNameDiagnostics.insert(key).inserted else { return }
    print("CARD_NAME_DIAGNOSTIC stage=mediaCard kind=\(item.kind.rawValue) selectedTitleSource=item.title mappedTitleLength=\(item.title.count) mappedCategoryLength=\(item.category.count) cardTitleLength=\(item.title.count) mappedTitleEqualsCategory=\(cardComparisonKey(item.title) == cardComparisonKey(item.category)) cardTitleEqualsMappedTitle=true")
}

private func cardComparisonKey(_ value: String) -> String {
    value
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .precomposedStringWithCanonicalMapping
        .components(separatedBy: .whitespacesAndNewlines)
        .filter { !$0.isEmpty }
        .joined(separator: " ")
        .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
}
#else
private func debugLogMediaCardNameDiagnostic(_ item: MediaItem) {}
#endif

struct CachedAsyncImage<Placeholder: View>: View {
    let url: URL
    @ViewBuilder var placeholder: () -> Placeholder
    @State private var image: Image?
    @State private var isLoading = false

    var body: some View {
        ZStack {
            if let image {
                image
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            } else {
                placeholder()
                    .overlay {
                        if isLoading {
                            ProgressView()
                                .tint(.white.opacity(0.8))
                        }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.22), value: image != nil)
        .task(id: url) {
            await load()
        }
    }

    private func load() async {
        if let cached = ImageMemoryCache.shared.image(for: url) {
            image = cached
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard !Task.isCancelled, let loaded = ImageMemoryCache.shared.store(data: data, for: url) else { return }
            image = loaded
        } catch {
            image = nil
        }
    }
}

final class ImageMemoryCache {
    static let shared = ImageMemoryCache()
    private let cache = NSCache<NSURL, PlatformImage>()

    private init() {
        cache.countLimit = 240
        cache.totalCostLimit = 48 * 1024 * 1024
    }

    func image(for url: URL) -> Image? {
        guard let image = cache.object(forKey: url as NSURL) else { return nil }
        return Image(platformImage: image)
    }

    func store(data: Data, for url: URL) -> Image? {
        guard let image = PlatformImage(data: data) else { return nil }
        cache.setObject(image, forKey: url as NSURL, cost: data.count)
        return Image(platformImage: image)
    }
}

#if canImport(UIKit)
typealias PlatformImage = UIImage

private extension Image {
    init(platformImage: PlatformImage) {
        self.init(uiImage: platformImage)
    }
}
#endif

struct WarningBanner: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.yellow.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
            .foregroundStyle(.yellow)
    }
}

struct TickerView: View {
    let announcement: Announcement

    var body: some View {
        HStack {
            Image(systemName: "megaphone.fill")
            Text("\(announcement.title): \(announcement.body)")
                .lineLimit(1)
            Spacer()
        }
        .font(.subheadline.bold())
        .padding(10)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct AnnouncementSheet: View {
    let announcement: Announcement
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(announcement.title)
                .font(.title.bold())
            Text(announcement.body)
            if let url = announcement.destinationURL {
                Link("announcement.open", destination: url)
            }
            Button("common.close") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .presentationDetents([.medium])
    }
}
