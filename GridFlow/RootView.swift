import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            // Each tab owns its own NavigationStack and its own banner inset, so
            // the ad sits above the tab bar instead of covering it.
            // `sidebarAdaptable` lets the tabs become a sidebar when the window
            // is wide (iPad, foldable iPhone unfolded, Stage Manager/multitasking)
            // and stay a tab bar in compact widths.
            Tab("Dashboard", systemImage: "square.grid.2x2") {
                DashboardView()
                    .gfBannerInset()
            }

            Tab("Review", systemImage: "chart.line.uptrend.xyaxis") {
                ReviewView()
                    .gfBannerInset()
            }

            Tab("Settings", systemImage: "gear") {
                SettingsView()
                    .gfBannerInset()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(.ultraThinMaterial, for: .tabBar)
    }
}
