import SwiftUI

@main
struct NativeArabicAppApp: App {
    @StateObject private var appState = AppState(services: AppServices.makeRuntime())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environment(\.locale, appState.language.locale)
                .environment(\.layoutDirection, appState.language.layoutDirection)
                #if DEBUG
                .task {
                    await runATSProbeIfRequested()
                }
                #endif
        }
    }

    #if DEBUG
    private func runATSProbeIfRequested() async {
        let environment = ProcessInfo.processInfo.environment
        guard
            environment["SWIFTPLUS_ATS_PROBE"] == "1",
            let urlString = environment["SWIFTPLUS_ATS_PROBE_URL"],
            let url = URL(string: urlString),
            url.scheme == "http"
        else {
            return
        }

        do {
            let (_, response) = try await URLSession.shared.data(from: url)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            print("SWIFTPLUS_ATS_PROBE_OK status=\(statusCode)")
        } catch let error as URLError {
            print("SWIFTPLUS_ATS_PROBE_ERROR code=\(error.errorCode)")
        } catch {
            print("SWIFTPLUS_ATS_PROBE_ERROR code=unknown")
        }
    }
    #endif
}
