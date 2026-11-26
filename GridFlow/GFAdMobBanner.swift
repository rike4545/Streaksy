import SwiftUI
import Combine

#if canImport(GoogleMobileAds)
import GoogleMobileAds
import UIKit
#endif

@MainActor
final class GFAdsManager: ObservableObject {
    static let infoPlistAppIDKey = "GADApplicationIdentifier"
    static let appID = "ca-app-pub-9917450718827221~5441078952"
    static let productionBannerAdUnitID = "ca-app-pub-9917450718827221/2699365544"
    static let debugBannerAdUnitID = "ca-app-pub-3940256099942544/2435281174"

    @Published private(set) var didStartSDK = false

    var isConfigured: Bool {
        guard let value = Bundle.main.object(forInfoDictionaryKey: Self.infoPlistAppIDKey) as? String else {
            return false
        }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func startSDKIfNeeded() {
        guard !didStartSDK else { return }
        guard isConfigured else {
            #if DEBUG
            print("AdMob disabled: missing \(Self.infoPlistAppIDKey) in Info.plist")
            #endif
            return
        }

        #if canImport(GoogleMobileAds)
        MobileAds.shared.start(completionHandler: nil)
        #endif

        didStartSDK = true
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

    var body: some View {
        #if canImport(GoogleMobileAds)
        GeometryReader { geo in
            let width = max(320, geo.size.width)
            let adSize = largeAnchoredAdaptiveBanner(width: width)

            GFAdBannerRepresentable(adUnitID: adUnitID, adSize: adSize)
                .frame(width: adSize.size.width, height: adSize.size.height)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 64)
        #else
        Color.clear.frame(height: 0)
        #endif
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
