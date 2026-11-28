import SwiftUI
import AppTrackingTransparency

#if canImport(GoogleMobileAds)
import GoogleMobileAds
import UIKit
#endif
#if canImport(UserMessagingPlatform)
import UserMessagingPlatform
#endif

@MainActor
@Observable
final class GFAdsManager {
    static let infoPlistAppIDKey = "GADApplicationIdentifier"
    static let appID = "ca-app-pub-9917450718827221~5441078952"
    static let productionBannerAdUnitID = "ca-app-pub-9917450718827221/2699365544"
    static let debugBannerAdUnitID = "ca-app-pub-3940256099942544/2435281174"

    private(set) var didStartSDK = false

    /// True once Google's consent form (EEA, UK, Switzerland) allows ad requests.
    private(set) var canRequestAds = false

    /// True where Google requires an "Ad Privacy Choices" entry point.
    private(set) var privacyOptionsRequired = false

    var isConfigured: Bool {
        guard let value = Bundle.main.object(forInfoDictionaryKey: Self.infoPlistAppIDKey) as? String else {
            return false
        }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Runs Google's consent form, then Apple's tracking prompt, then starts
    /// the SDK only if consent allows ads. Someone who bought Remove Ads skips
    /// all of it. When this returns, the Remove Ads offer and the 30-day
    /// reminder may run.
    func startSDKIfNeeded(adsRemoved: Bool = false) async {
        defer { AdSupportCenter.shared.consentFlowDidFinish() }
        guard !didStartSDK, !adsRemoved else { return }
        guard isConfigured else {
            #if DEBUG
            print("AdMob disabled: missing \(Self.infoPlistAppIDKey) in Info.plist")
            #endif
            return
        }

        #if canImport(UserMessagingPlatform)
        do {
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
            try await ConsentForm.loadAndPresentIfRequired(from: nil)
        } catch {
            #if DEBUG
            print("Ad consent flow error: \(error.localizedDescription)")
            #endif
        }
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        canRequestAds = ConsentInformation.shared.canRequestAds
        #else
        canRequestAds = true
        #endif

        // Tracking prompt after the consent form so the two never stack, and
        // before the SDK starts so ad personalization follows the choice.
        await requestTrackingPermissionIfNeeded()

        guard canRequestAds else { return }

        #if canImport(GoogleMobileAds)
        _ = await MobileAds.shared.start()
        #endif

        didStartSDK = true
    }

    /// Opens Google's privacy options so the person can change their ad choice.
    func presentPrivacyOptions() async {
        #if canImport(UserMessagingPlatform)
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: nil)
        } catch {
            #if DEBUG
            print("Privacy options error: \(error.localizedDescription)")
            #endif
        }
        canRequestAds = ConsentInformation.shared.canRequestAds
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        AdSupportCenter.shared.evaluate()
        #endif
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

    /// No ad request before consent allows it.
    var canShowBanner: Bool {
        isConfigured && didStartSDK && canRequestAds
    }
}

/// The adaptive banner. It is sized to the width it is given, clipped to that
/// slot, and takes no space until AdMob has delivered an ad, so an empty or
/// failed load never leaves a blank gap.
struct GFAdBannerPlacement: View {
    let adUnitID: String

    @State private var availableWidth: CGFloat = 0
    @State private var isLoaded = false

    private let cornerRadius: CGFloat = 14

    var body: some View {
        #if canImport(GoogleMobileAds)
        // Anchored adaptive banner: Google's recommended size for a banner that
        // spans a width. The minimum of 320 keeps the request valid before the
        // first layout pass has measured the width.
        let adSize = currentOrientationAnchoredAdaptiveBanner(width: max(320, availableWidth))

        Color.clear
            .frame(height: isLoaded ? adSize.size.height : 0)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newWidth in
                availableWidth = newWidth
            }
            .overlay {
                GFAdBannerRepresentable(adUnitID: adUnitID, adSize: adSize, isLoaded: $isLoaded)
                    .frame(width: adSize.size.width, height: adSize.size.height)
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .clipped()
        #else
        Color.clear.frame(height: 0)
        #endif
    }
}

/// Places the banner in the native bottom accessory above the tab bar (iOS 26+),
/// so it picks up the system's glass styling and never covers the tab bar.
/// Hidden when the user has removed ads or the SDK is not configured.
struct GFAdAccessoryModifier: ViewModifier {
    @Environment(GFMonetizationManager.self) private var monetization
    @Environment(GFAdsManager.self) private var adsManager

    func body(content: Content) -> some View {
        if !monetization.isAdsRemoved && adsManager.canShowBanner {
            content.tabViewBottomAccessory {
                GFAdBannerPlacement(adUnitID: adsManager.bannerAdUnitID)
                    .padding(.horizontal, 16)
            }
        } else {
            content
        }
    }
}

#if canImport(GoogleMobileAds)
private struct GFAdBannerRepresentable: UIViewRepresentable {
    let adUnitID: String
    let adSize: AdSize
    @Binding var isLoaded: Bool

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

        let sizeChanged = context.coordinator.lastLoadedSize != adSize.size
        let unitChanged = context.coordinator.lastLoadedUnitID != adUnitID

        if unitChanged {
            bannerView.adUnitID = adUnitID
        }

        // Only reload when the size or unit actually changes, not on every
        // SwiftUI update. Extra requests are wasted and can violate AdMob policy.
        if sizeChanged || unitChanged {
            bannerView.adSize = adSize
            bannerView.load(Request())
            context.coordinator.lastLoadedSize = adSize.size
            context.coordinator.lastLoadedUnitID = adUnitID
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(isLoaded: $isLoaded)
    }

    final class Coordinator: NSObject, BannerViewDelegate {
        var lastLoadedSize: CGSize = .zero
        var lastLoadedUnitID: String = ""
        private let isLoaded: Binding<Bool>

        init(isLoaded: Binding<Bool>) {
            self.isLoaded = isLoaded
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            isLoaded.wrappedValue = true
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            isLoaded.wrappedValue = false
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
