//
//  GFAppearanceMode.swift
//  GridFlow
//
//  Created by Bryan on 1/1/26.
//


//
//  GFAppearanceMode.swift
//  GridFlow
//

import SwiftUI

enum GFAppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .dark:   return "Dark"
        }
    }

    var colorSchemeOverride: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}
