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
    static let shared = GFAdsManager()

    static let infoPlistAppIDKey = "GADApplicationIdentifier"
    static let appID = "ca-app-pub-9917450718827221~5441078952"
    static let productionBannerAdUnitID = "ca-app-pub-9917450718827221/2699365544"
    static let debugBannerAdUnitID = "ca-app-pub-3940256099942544/2934735716"

    /// Longest the first ad request waits for mediation adapters. Google's own
    /// limit is 30 seconds, which is longer than many visits to the app.
    static let adapterStartupLimit: Duration = .seconds(4)

    /// True once the SDK is ready for ad requests: every adapter has started,
    /// or `adapterStartupLimit` has passed.
    private(set) var didStartSDK = false

    /// True once `MobileAds.start()` has been called; it must run only once.
    private var hasRequestedSDKStart = false

    /// True while the consent form or tracking prompt may be on screen.
    private var isRunningConsentFlow = false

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
    /// all of it. When the flow finishes, the Remove Ads offer and the 30-day
    /// reminder may run.
    ///
    /// Safe to call again: it does nothing once the SDK has been started, and
    /// retries if an earlier attempt could not get consent (for example, a
    /// first launch while offline).
    func startSDKIfNeeded(adsRemoved: Bool = false) async {
        // A second caller must not report the flow as finished while a form is
        // still up, and a retry must not open a form over the support sheet.
        guard !isRunningConsentFlow, AdSupportCenter.shared.activePrompt == nil else { return }
        isRunningConsentFlow = true
        AdSupportCenter.shared.consentFlowWillBegin()
        defer {
            isRunningConsentFlow = false
            AdSupportCenter.shared.consentFlowDidFinish()
        }

        guard !hasRequestedSDKStart, !adsRemoved else { return }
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
        hasRequestedSDKStart = true
        startMobileAds()
    }

    /// Starts the SDK and allows ad requests when every adapter is ready or
    /// `adapterStartupLimit` passes, whichever comes first. Slower adapters
    /// keep starting in the background and can join later requests.
    private func startMobileAds() {
        #if canImport(GoogleMobileAds)
        Task {
            _ = await MobileAds.shared.start()
            markSDKReady()
        }
        Task {
            try? await Task.sleep(for: Self.adapterStartupLimit)
            markSDKReady()
        }
        #else
        markSDKReady()
        #endif
    }

    private func markSDKReady() {
        guard !didStartSDK else { return }
        didStartSDK = true
        // The first native ad loads now, before a screen needs it.
        NativeAdStore.shared.preload()
    }

    /// Opens Google's privacy options so the person can change their ad choice,
    /// then starts the SDK if that choice newly allows ads.
    func presentPrivacyOptions(adsRemoved: Bool) async {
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
        NativeAdStore.shared.accessChanged()
        await startSDKIfNeeded(adsRemoved: adsRemoved)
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
    var canShowAds: Bool {
        isConfigured && didStartSDK && canRequestAds
    }
}

/// One fixed 320x50 banner (AdMob `AdSizeBanner`) under an "Advertisement"
/// label. It takes no space until AdMob has delivered its first ad, so an empty
/// or failed first load never leaves a blank bar. After that it stays visible.
struct GFAdBannerPlacement: View {
    let adUnitID: String

    @State private var isLoaded = false

    var body: some View {
        #if canImport(GoogleMobileAds)
        VStack(spacing: 4) {
            if isLoaded {
                Text("Advertisement")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            GFAdBannerRepresentable(adUnitID: adUnitID, adSize: AdSizeBanner, isLoaded: $isLoaded)
                // The banner keeps its full size: the SDK refuses to load an ad
                // into a view with no height. Only the slot collapses.
                .frame(width: AdSizeBanner.size.width, height: AdSizeBanner.size.height)
                .frame(height: isLoaded ? AdSizeBanner.size.height : 0, alignment: .top)
                .clipped()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, isLoaded ? 6 : 0)
        .background {
            if isLoaded { Rectangle().fill(.bar).ignoresSafeArea(edges: .horizontal) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Advertisement")
        .accessibilityHidden(!isLoaded)
        #else
        Color.clear.frame(height: 0)
        #endif
    }
}

/// Pins the banner above the tab bar. Put it on each tab's screen. The system's
/// tab bar accessory is not used: it is no taller than the ad, so the label does
/// not fit, and it shows as an empty bar until an ad loads.
/// Hidden when the user has removed ads or the SDK is not configured.
struct GFPinnedAdBanner: ViewModifier {
    @Environment(GFMonetizationManager.self) private var monetization
    @Environment(GFAdsManager.self) private var adsManager

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if !monetization.isAdsRemoved && adsManager.canShowAds {
                GFAdBannerPlacement(adUnitID: adsManager.bannerAdUnitID)
            }
        }
    }
}

#if canImport(GoogleMobileAds)
/// Seconds to wait before asking for another banner after consecutive failed
/// first loads: 20, 40, 80, 160, then every 5 minutes while it is on screen.
enum AdBannerRetryPolicy {
    static func delay(afterFailures failures: Int) -> Double {
        guard failures <= 4 else { return 300 }
        return 20 * Double(1 << max(0, failures - 1))
    }
}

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
        /// True once an ad has shown. After that the SDK refreshes the banner
        /// by itself, and a failed refresh keeps the current ad on screen.
        private var hasLoadedAd = false
        private var failedAttempts = 0
        private var retryTask: Task<Void, Never>?

        init(isLoaded: Binding<Bool>) {
            self.isLoaded = isLoaded
        }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            hasLoadedAd = true
            failedAttempts = 0
            retryTask?.cancel()
            isLoaded.wrappedValue = true
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            #if DEBUG
            print("AdMob banner failed: \(error.localizedDescription)")
            #endif
            guard !hasLoadedAd else { return }
            failedAttempts += 1
            let delay = AdBannerRetryPolicy.delay(afterFailures: failedAttempts)
            retryTask?.cancel()
            retryTask = Task { @MainActor [weak bannerView] in
                try? await Task.sleep(for: .seconds(delay))
                // While the banner is off screen, wait another round instead of spending a request.
                while !Task.isCancelled, let view = bannerView, view.window == nil {
                    try? await Task.sleep(for: .seconds(delay))
                }
                guard !Task.isCancelled, let bannerView else { return }
                bannerView.load(Request())
            }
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
