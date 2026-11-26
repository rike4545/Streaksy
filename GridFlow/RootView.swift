import SwiftUI

struct RootView: View {
    @EnvironmentObject private var monetization: GFMonetizationManager
    @EnvironmentObject private var adsManager: GFAdsManager

    var body: some View {
        Group {
            TabView {
                // Each tab owns its own NavigationStack.
                DashboardView()
                    .tabItem { Label("Dashboard", systemImage: "square.grid.2x2") }

                ReviewView()
                    .tabItem { Label("Review", systemImage: "chart.line.uptrend.xyaxis") }

                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gear") }
            }
            .modifier(GFTabBarBackgroundModifier())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !monetization.isAdsRemoved && adsManager.canShowBanner {
                    VStack(spacing: 0) {
                        Divider().opacity(0.25)
                        GFAdBannerPlacement(adUnitID: adsManager.bannerAdUnitID)
                            .padding(.horizontal, 8)
                            .padding(.top, 4)
                            .padding(.bottom, 2)
                    }
                    .background(.ultraThinMaterial)
                }
            }
        }
    }
}

private struct GFTabBarBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content
                .toolbarBackground(.visible, for: .tabBar)
                .toolbarBackground(.ultraThinMaterial, for: .tabBar)
        } else {
            content
        }
    }
}
