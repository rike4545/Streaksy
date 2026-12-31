import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            // Each tab owns its own NavigationStack.
            // `sidebarAdaptable` lets the tabs become a sidebar when the window
            // is wide (iPad, foldable iPhone unfolded, Stage Manager/multitasking)
            // and stay a tab bar in compact widths.
            Tab("Dashboard", systemImage: "square.grid.2x2") {
                DashboardView()
                    .modifier(GFPinnedAdBanner())
            }

            Tab("Review", systemImage: "chart.line.uptrend.xyaxis") {
                ReviewView()
                    .modifier(GFPinnedAdBanner())
            }

            Tab("Settings", systemImage: "gear") {
                SettingsView()
                    .modifier(GFPinnedAdBanner())
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(.ultraThinMaterial, for: .tabBar)
    }
}
