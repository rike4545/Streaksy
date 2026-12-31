//
//  GridFlowApp.swift
//  GridFlow
//

import FirebaseCore
import SwiftUI

@main
struct GridFlowApp: App {

    init() {
        // Configure Firebase first, before anything that may rely on it.
        // Reads GridFlow/GoogleService-Info.plist (project carrollapps-70207).
        // Analytics honors the consent choice from Google's consent form, which
        // UMP stores as an IAB TCF string that Firebase reads on its own.
        FirebaseApp.configure()
    }

    @State private var store = GFStore()
    @State private var monetization = GFMonetizationManager.shared
    @State private var adsManager = GFAdsManager.shared
    @Environment(\.scenePhase) private var scenePhase

    // Optional override (defaults to System)
    @AppStorage("gfAppearanceMode") private var appearanceModeRaw: String = GFAppearanceMode.system.rawValue
    @AppStorage("gfAccentHex") private var accentHex: String = "#5B8CFF"

    private var preferredScheme: ColorScheme? {
        GFAppearanceMode(rawValue: appearanceModeRaw)?.colorSchemeOverride
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // Inside the environment it reads (GFMonetizationManager).
                .streaksyAdSupportPrompts()
                .environment(store)
                .environment(monetization)
                .environment(adsManager)
                .preferredColorScheme(preferredScheme) // enables dark mode support + optional override
                .tint(Color(hex: accentHex))
                .task { await startAds() }
                .onChange(of: scenePhase) { _, phase in
                    // Retries ad setup if an earlier attempt could not finish,
                    // such as a first launch while offline.
                    guard phase == .active else { return }
                    Task { await startAds() }
                }
        }
    }

    /// Checks for a Remove Ads purchase first, so buyers never see ad consent.
    private func startAds() async {
        await monetization.refreshEntitlements()
        await adsManager.startSDKIfNeeded(adsRemoved: monetization.isAdsRemoved)
    }
}
