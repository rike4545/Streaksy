//
//  GridFlowApp.swift
//  GridFlow
//

import SwiftUI

@main
struct GridFlowApp: App {

    @StateObject private var store = GFStore()
    @StateObject private var monetization = GFMonetizationManager()
    @StateObject private var adsManager = GFAdsManager()

    // Optional override (defaults to System)
    @AppStorage("gfAppearanceMode") private var appearanceModeRaw: String = GFAppearanceMode.system.rawValue
    @AppStorage("gfAccentHex") private var accentHex: String = "#5B8CFF"

    private var preferredScheme: ColorScheme? {
        GFAppearanceMode(rawValue: appearanceModeRaw)?.colorSchemeOverride
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(monetization)
                .environmentObject(adsManager)
                .preferredColorScheme(preferredScheme) // enables dark mode support + optional override
                .tint(Color(hex: accentHex))
                .task {
                    adsManager.startSDKIfNeeded()
                }
        }
    }
}
