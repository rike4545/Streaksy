//
//  GFLiveActivityCoordinator.swift
//  GridFlow
//
//  Created by Bryan on 1/1/26.
//


import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

// Live Activity shows your top pinned items & progress.
// Updated on every store write (including intents).
enum GFLiveActivityCoordinator {

    static func updateIfRunning(snapshot: GFWidgetSnapshot) async {
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        // If no focus items, end existing activities.
        if snapshot.focus.isEmpty {
            for a in Activity<GFTodayFocusAttributes>.activities {
                await a.end(nil, dismissalPolicy: .immediate)
            }
            return
        }

        // Ensure one activity exists.
        if Activity<GFTodayFocusAttributes>.activities.isEmpty {
            await start(snapshot: snapshot)
            return
        }

        // Update all existing.
        let state = GFTodayFocusAttributes.ContentState(focus: snapshot.focus, updatedAt: snapshot.generatedAt)
        for a in Activity<GFTodayFocusAttributes>.activities {
            if #available(iOS 16.2, *) {
                let content = ActivityContent(state: state, staleDate: nil)
                await a.update(content)
            } else {
                await a.update(using: state)
            }
        }
        #endif
    }

    static func start(snapshot: GFWidgetSnapshot) async {
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attrs = GFTodayFocusAttributes()
        let state = GFTodayFocusAttributes.ContentState(focus: snapshot.focus, updatedAt: snapshot.generatedAt)
        do {
            if #available(iOS 16.2, *) {
                let content = ActivityContent(state: state, staleDate: nil)
                _ = try Activity.request(attributes: attrs, content: content, pushType: nil)
            } else {
                _ = try Activity.request(attributes: attrs, contentState: state, pushType: nil)
            }
        } catch {
            print("Live Activity start failed: \(error)")
        }
        #endif
    }
}

// MARK: - Attributes (shared with widget extension)

// `nonisolated`: the project defaults every type to the main actor, but
// ActivityKit encodes and decodes these off the main actor, so the
// conformances must not be main-actor isolated.
nonisolated struct GFTodayFocusAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable {
        var focus: [GFFocusItem]
        var updatedAt: Date
    }
}
