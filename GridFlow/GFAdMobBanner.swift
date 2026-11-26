import SwiftUI
import AppTrackingTransparency

#if canImport(GoogleMobileAds)
import GoogleMobileAds
import UIKit
#endif

@MainActor
@Observable
final class GFAdsManager {
    static let infoPlistAppIDKey = "GADApplicationIdentifier"
    static let appID = "ca-app-pub-9917450718827221~5441078952"
    static let productionBannerAdUnitID = "ca-app-pub-9917450718827221/2699365544"
    static let debugBannerAdUnitID = "ca-app-pub-3940256099942544/2435281174"

    private(set) var didStartSDK = false

    var isConfigured: Bool {
        guard let value = Bundle.main.object(forInfoDictionaryKey: Self.infoPlistAppIDKey) as? String else {
            return false
        }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func startSDKIfNeeded() async {
        guard !didStartSDK else { return }
        guard isConfigured else {
            #if DEBUG
            print("AdMob disabled: missing \(Self.infoPlistAppIDKey) in Info.plist")
            #endif
            return
        }

        // Ask for tracking permission before the SDK starts so ad personalization
        // follows the user's choice. iOS only shows the prompt once; later calls
        // return the stored answer immediately.
        await requestTrackingPermissionIfNeeded()

        #if canImport(GoogleMobileAds)
        MobileAds.shared.start(completionHandler: nil)
        #endif

        didStartSDK = true
    }

    private func requestTrackingPermissionIfNeeded() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }

    var bannerAdUnitID: String {
        #if DEBUG
        return Self.debugBannerAdUnitID
        #else
        return Self.productionBannerAdUnitID
        #endif
    }

    var canShowBanner: Bool {
        isConfigured && didStartSDK
    }
}

struct GFAdBannerPlacement: View {
    let adUnitID: String

    // Measured width of the slot; adaptive banners are sized from it.
    @State private var availableWidth: CGFloat = 0

    var body: some View {
        #if canImport(GoogleMobileAds)
        // Size the slot to the ad's real height. A fixed height clips the
        // larger adaptive banner sizes.
        let adSize = largeAnchoredAdaptiveBanner(width: max(320, availableWidth))

        Color.clear
            .frame(height: adSize.size.height)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newWidth in
                availableWidth = newWidth
            }
            .overlay {
                GFAdBannerRepresentable(adUnitID: adUnitID, adSize: adSize)
                    .frame(width: adSize.size.width, height: adSize.size.height)
            }
            .clipped()
        #else
        Color.clear.frame(height: 0)
        #endif
    }
}

/// Adds the banner above the bottom edge of a tab's content, unless ads are removed.
/// Applied per tab so the tab bar stays visible below the ad.
struct GFBannerInsetModifier: ViewModifier {
    @Environment(GFMonetizationManager.self) private var monetization
    @Environment(GFAdsManager.self) private var adsManager

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if !monetization.isAdsRemoved && adsManager.canShowBanner {
                VStack(spacing: 0) {
                    Divider().opacity(0.25)
                    GFAdBannerPlacement(adUnitID: adsManager.bannerAdUnitID)
                        .padding(.top, 4)
                        .padding(.bottom, 2)
                }
                .background(.ultraThinMaterial)
            }
        }
    }
}

extension View {
    func gfBannerInset() -> some View {
        modifier(GFBannerInsetModifier())
    }
}

#if canImport(GoogleMobileAds)
private struct GFAdBannerRepresentable: UIViewRepresentable {
    let adUnitID: String
    let adSize: AdSize

    func makeUIView(context: Context) -> BannerView {
        let bannerView = BannerView(adSize: adSize)
        bannerView.adUnitID = adUnitID
        bannerView.delegate = context.coordinator
        bannerView.rootViewController = UIApplication.shared.gfTopViewController()
        bannerView.load(Request())

        context.coordinator.lastLoadedUnitID = adUnitID
        context.coordinator.lastLoadedSize = adSize.size

        return bannerView
    }

    func updateUIView(_ bannerView: BannerView, context: Context) {
        bannerView.rootViewController = UIApplication.shared.gfTopViewController()

        if bannerView.adUnitID != adUnitID {
            bannerView.adUnitID = adUnitID
        }

        let sizeChanged = context.coordinator.lastLoadedSize != adSize.size
        let unitChanged = context.coordinator.lastLoadedUnitID != adUnitID

        if sizeChanged || unitChanged {
            bannerView.adSize = adSize
            bannerView.load(Request())
            context.coordinator.lastLoadedSize = adSize.size
            context.coordinator.lastLoadedUnitID = adUnitID
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, BannerViewDelegate {
        var lastLoadedSize: CGSize = .zero
        var lastLoadedUnitID: String = ""

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            #if DEBUG
            print("AdMob banner failed: \(error.localizedDescription)")
            #endif
        }
    }
}

private extension UIApplication {
    func gfTopViewController(base: UIViewController? = nil) -> UIViewController? {
        let root = base ?? connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: \.isKeyWindow)?
            .rootViewController

        if let nav = root as? UINavigationController {
            return gfTopViewController(base: nav.visibleViewController)
        }

        if let tab = root as? UITabBarController,
           let selected = tab.selectedViewController {
            return gfTopViewController(base: selected)
        }

        if let presented = root?.presentedViewController {
            return gfTopViewController(base: presented)
        }

        return root
    }
}
#endif
