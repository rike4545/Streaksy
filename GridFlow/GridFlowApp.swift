//
//  GridFlowApp.swift
//  GridFlow
//

import SwiftUI

@main
struct GridFlowApp: App {

    @State private var store = GFStore()
    @State private var monetization = GFMonetizationManager()
    @State private var adsManager = GFAdsManager()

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
                .task {
                    await monetization.refreshEntitlements()
                    await adsManager.startSDKIfNeeded(adsRemoved: monetization.isAdsRemoved)
                }
        }
    }
}
