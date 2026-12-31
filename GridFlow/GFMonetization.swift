import Foundation

import StoreKit

@MainActor
@Observable
final class GFMonetizationManager {
    static let shared = GFMonetizationManager()

    static let removeAdsProductID = "me.streaksy.premium.remove_ads"
    private static let cachedEntitlementKey = "gf.cached.remove_ads.entitlement"

    private(set) var isAdsRemoved: Bool
    private(set) var removeAdsProduct: Product?
    private(set) var isLoadingProducts = false
    private(set) var isPurchasing = false

    private var transactionUpdatesTask: Task<Void, Never>?

    init() {
        isAdsRemoved = UserDefaults.standard.bool(forKey: Self.cachedEntitlementKey)

        transactionUpdatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self.refreshEntitlements()
            }
        }

        Task {
            await refreshEntitlements()
            await loadProducts()
        }
    }

    // No deinit: this manager is owned by the App for the whole session, and
    // a deinit cannot touch main-actor state under Swift's isolation rules.

    func loadProducts() async {
        guard !isLoadingProducts else { return }

        isLoadingProducts = true
        defer { isLoadingProducts = false }

        do {
            let products = try await Product.products(for: [Self.removeAdsProductID])
            removeAdsProduct = products.first(where: { $0.id == Self.removeAdsProductID })
        } catch {
            removeAdsProduct = nil
        }
    }

    func purchaseRemoveAds() async throws {
        if removeAdsProduct == nil {
            await loadProducts()
        }

        guard let product = removeAdsProduct else {
            throw GFPurchaseError.productUnavailable
        }

        isPurchasing = true
        defer { isPurchasing = false }

        let result = try await product.purchase()

        switch result {
        case .success(let verification):
            let transaction = try verified(verification)
            await transaction.finish()
            await refreshEntitlements()

        case .pending:
            throw GFPurchaseError.pending

        case .userCancelled:
            throw GFPurchaseError.userCancelled

        @unknown default:
            throw GFPurchaseError.unknown
        }
    }

    func restorePurchases() async throws {
        try await AppStore.sync()
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var unlocked = false

        for await verification in Transaction.currentEntitlements {
            guard case .verified(let transaction) = verification else { continue }
            guard transaction.productID == Self.removeAdsProductID else { continue }
            guard transaction.revocationDate == nil else { continue }

            unlocked = true
            break
        }

        let changed = isAdsRemoved != unlocked
        isAdsRemoved = unlocked
        UserDefaults.standard.set(unlocked, forKey: Self.cachedEntitlementKey)
        if changed { NativeAdStore.shared.accessChanged() }
    }

    private func verified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw GFPurchaseError.verificationFailed
        case .verified(let safe):
            return safe
        }
    }
}

enum GFPurchaseError: LocalizedError, Equatable {
    case productUnavailable
    case pending
    case userCancelled
    case verificationFailed
    case unknown

    var errorDescription: String? {
        switch self {
        case .productUnavailable:
            return "The Remove Ads product is not available right now."
        case .pending:
            return "Your purchase is pending approval."
        case .userCancelled:
            return "Purchase canceled."
        case .verificationFailed:
            return "Purchase verification failed."
        case .unknown:
            return "Purchase failed due to an unknown error."
        }
    }
}
