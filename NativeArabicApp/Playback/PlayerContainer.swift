import AVKit
import SwiftUI

struct PlayerContainer: View {
    let url: URL
    let isLive: Bool
    let retryID: UUID
    let mediaKind: MediaKind
    @Binding var controlsVisible: Bool
    var onInteraction: () -> Void
    var onPlaybackStateChanged: (Bool) -> Void
    var onFailure: (String) -> Void
    @State private var player: AVPlayer?
    @State private var playerItem: AVPlayerItem?
    @State private var isLoading = true
    @State private var isPlaying = true

    var body: some View {
        ZStack {
            VideoPlayer(player: player)
                .contentShape(Rectangle())
                .onTapGesture {
                    controlsVisible.toggle()
                    if controlsVisible {
                        onInteraction()
                    }
                }
            if isLoading {
                ProgressView()
                    .tint(.white)
                    .controlSize(.large)
            }
            if controlsVisible {
                VStack {
                    Spacer()
                    HStack(spacing: 12) {
                        Button {
                            onInteraction()
                            togglePlayPause()
                        } label: {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        }
                        .buttonStyle(.borderedProminent)

                        if !isLive {
                            Button {
                                onInteraction()
                                seek(by: -10)
                            } label: {
                                Image(systemName: "gobackward.10")
                            }
                            .buttonStyle(.bordered)
                            Button {
                                onInteraction()
                                seek(by: 10)
                            } label: {
                                Image(systemName: "goforward.10")
                            }
                            .buttonStyle(.bordered)
                        }
                        Spacer()
                    }
                    .padding()
                }
            }
        }
            .onAppear {
                startPlayback()
            }
            .onChange(of: retryID) {
                startPlayback()
            }
            .onDisappear {
                player?.pause()
                player = nil
                playerItem = nil
            }
            .overlay(alignment: .topLeading) {
                if controlsVisible {
                    Label("player.system_controls", systemImage: "airplayvideo")
                        .font(.caption)
                        .padding(8)
                        .background(.black.opacity(0.55), in: Capsule())
                        .padding(8)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)) { notification in
                guard let failedItem = notification.object as? AVPlayerItem, failedItem == playerItem else { return }
                isLoading = false
                controlsVisible = true
                onPlaybackStateChanged(false)
                onFailure(Self.safeErrorMessage(for: failedItem.error))
                Self.debugLogStatus(category: "failed_to_end", item: failedItem, mediaKind: mediaKind, url: url)
            }
    }

    private func startPlayback() {
        player?.pause()
        let item = AVPlayerItem(url: url)
        playerItem = item
        let player = AVPlayer(playerItem: item)
        self.player = player
        isLoading = true
        isPlaying = true
        onPlaybackStateChanged(true)
        Self.debugLogURL(url: url, mediaKind: mediaKind)
        player.play()

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            isLoading = false
            switch item.status {
            case .failed:
                onFailure(Self.safeErrorMessage(for: item.error))
                controlsVisible = true
                onPlaybackStateChanged(false)
                Self.debugLogStatus(category: "failed", item: item, mediaKind: mediaKind, url: url)
            case .readyToPlay:
                Self.debugLogStatus(category: "ready", item: item, mediaKind: mediaKind, url: url)
            case .unknown:
                Self.debugLogStatus(category: "unknown", item: item, mediaKind: mediaKind, url: url)
            @unknown default:
                Self.debugLogStatus(category: "unknown_default", item: item, mediaKind: mediaKind, url: url)
            }
        }
    }

    private func togglePlayPause() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            onPlaybackStateChanged(false)
        } else {
            player.play()
            onPlaybackStateChanged(true)
        }
        isPlaying.toggle()
    }

    private func seek(by seconds: Double) {
        guard !isLive, let player else { return }
        let current = player.currentTime().seconds
        guard current.isFinite else { return }
        player.seek(to: CMTime(seconds: max(current + seconds, 0), preferredTimescale: 600))
    }

    private static func safeErrorMessage(for error: Error?) -> String {
        guard let error = error as NSError? else {
            return String(localized: "error.playback_unavailable")
        }
        switch error.domain {
        case NSURLErrorDomain:
            return String(localized: "error.network_failure")
        case AVFoundationErrorDomain:
            if error.code == AVError.fileFormatNotRecognized.rawValue || error.code == AVError.decoderNotFound.rawValue {
                return String(localized: "error.playback_unsupported")
            }
            if error.code == AVError.serverIncorrectlyConfigured.rawValue {
                return String(localized: "error.playback_malformed")
            }
            return String(localized: "error.playback_unavailable")
        default:
            return String(localized: "error.playback_unavailable")
        }
    }

    #if DEBUG
    private static func debugLogURL(url: URL, mediaKind: MediaKind) {
        print("PLAYBACK_DIAGNOSTIC category=player_start kind=\(mediaKind.rawValue) scheme=\(url.scheme ?? "none") fileExtension=\(url.pathExtension.isEmpty ? "none" : url.pathExtension)")
    }

    private static func debugLogStatus(category: String, item: AVPlayerItem, mediaKind: MediaKind, url: URL) {
        let status: String
        switch item.status {
        case .unknown: status = "unknown"
        case .readyToPlay: status = "ready"
        case .failed: status = "failed"
        @unknown default: status = "unknown_default"
        }
        let error = item.error as NSError?
        let domain = error?.domain ?? "none"
        let code = error?.code ?? 0
        let reason = failureReasonCategory(error)
        let mime = "unknown"
        print("PLAYBACK_DIAGNOSTIC category=\(category) kind=\(mediaKind.rawValue) playerItemStatus=\(status) errorDomain=\(domain) errorCode=\(code) reasonCategory=\(reason) scheme=\(url.scheme ?? "none") fileExtension=\(url.pathExtension.isEmpty ? "none" : url.pathExtension) mimeCategory=\(mime)")
    }

    private static func failureReasonCategory(_ error: NSError?) -> String {
        guard let error else { return "none" }
        if error.domain == NSURLErrorDomain { return "network" }
        if error.domain == AVFoundationErrorDomain {
            switch error.code {
            case AVError.fileFormatNotRecognized.rawValue, AVError.decoderNotFound.rawValue:
                return "unsupported_format"
            case AVError.serverIncorrectlyConfigured.rawValue:
                return "malformed_stream"
            case AVError.contentIsNotAuthorized.rawValue:
                return "access_rejected"
            default:
                return "avfoundation"
            }
        }
        return "unknown"
    }
    #else
    private static func debugLogURL(url: URL, mediaKind: MediaKind) {}
    private static func debugLogStatus(category: String, item: AVPlayerItem, mediaKind: MediaKind, url: URL) {}
    #endif
}
