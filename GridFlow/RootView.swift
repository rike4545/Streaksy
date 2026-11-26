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
        // One banner for the whole app, shown in the native accessory above the tab bar.
        .modifier(GFAdAccessoryModifier())
    }
}
