import SwiftUI

struct RootView: View {
    @Environment(GFMonetizationManager.self) private var monetization
    @Environment(GFAdsManager.self) private var adsManager

    var body: some View {
        Group {
            TabView {
                // Each tab owns its own NavigationStack.
                // `sidebarAdaptable` lets the tabs become a sidebar when the window
                // is wide (iPad, foldable iPhone unfolded, Stage Manager/multitasking)
                // and stay a tab bar in compact widths.
                Tab("Dashboard", systemImage: "square.grid.2x2") {
                    DashboardView()
                }

                Tab("Review", systemImage: "chart.line.uptrend.xyaxis") {
                    ReviewView()
                }

                Tab("Settings", systemImage: "gear") {
                    SettingsView()
                }
            }
            .tabViewStyle(.sidebarAdaptable)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarBackground(.ultraThinMaterial, for: .tabBar)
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
