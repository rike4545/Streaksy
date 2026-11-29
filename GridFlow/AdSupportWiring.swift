//
//  AdSupportWiring.swift
//  GridFlow
//
//  Connects the ad-support prompts (decline offer and 30-day reminder) to
//  GFMonetizationManager's existing Remove Ads purchase.
//

import StoreKit
import SwiftUI

@MainActor
private struct StreaksyAdSupportPrompts: ViewModifier {
    @Environment(GFMonetizationManager.self) private var monetization

    func body(content: Content) -> some View {
        content.adSupportPrompts(
            isAdFree: monetization.isAdsRemoved,
            price: monetization.removeAdsProduct?.displayPrice,
            isPurchasing: monetization.isPurchasing,
            purchase: { try? await monetization.purchaseRemoveAds() },
            restore: { try? await monetization.restorePurchases() }
        )
    }
}

@MainActor
extension View {
    func streaksyAdSupportPrompts() -> some View {
        modifier(StreaksyAdSupportPrompts())
    }
}
