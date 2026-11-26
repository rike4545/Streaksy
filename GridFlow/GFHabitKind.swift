//
//  GFHabitKind.swift
//  GridFlow
//
//  Created by Bryan on 1/1/26.
//


import Foundation
import SwiftUI

// MARK: - Calendar helpers used across the app

extension Calendar {
    func startOfDaySafe(_ date: Date) -> Date { startOfDay(for: date) }
}

// MARK: - Color helper (hex)

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = Int(s, radix: 16) else { self = .blue; return }
        let r = Double((v >> 16) & 0xFF) / 255.0
        let g = Double((v >> 8) & 0xFF) / 255.0
        let b = Double(v & 0xFF) / 255.0
        self = Color(red: r, green: g, blue: b)
    }
}

// MARK: - Habit types

nonisolated public enum GFHabitKind: String, Codable, CaseIterable, Hashable, Sendable {
    case check
    case count
    case timer
}

nonisolated public enum GFGoalPeriod: String, Codable, CaseIterable, Hashable, Sendable {
    case day
    case week
    case month
}

nonisolated public struct GFHabitLog: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var day: Date
    public var value: Double
    public var note: String?

    public init(id: UUID = UUID(), day: Date, value: Double, note: String? = nil) {
        self.id = id
        self.day = day
        self.value = value
        self.note = note
    }
}

nonisolated public struct GFHabit: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var emoji: String
    public var colorHex: String

    public var kind: GFHabitKind
    public var goalPeriod: GFGoalPeriod
    public var goalTarget: Int            // times per week/month (ignored for day)
    public var metricTarget: Double       // check: 1, count: #, timer: seconds
    public var quickAdd: Double           // count: #, timer: seconds

    public var isPinned: Bool
    public var isArchived: Bool
    public var createdAt: Date

    public var logs: [GFHabitLog]

    public init(
        id: UUID = UUID(),
        name: String,
        emoji: String = "✅",
        colorHex: String = "#2563EB",
        kind: GFHabitKind = .check,
        goalPeriod: GFGoalPeriod = .day,
        goalTarget: Int = 1,
        metricTarget: Double = 1,
        quickAdd: Double = 1,
        isPinned: Bool = false,
        isArchived: Bool = false,
        createdAt: Date = Date(),
        logs: [GFHabitLog] = []
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
        self.kind = kind
        self.goalPeriod = goalPeriod
        self.goalTarget = goalTarget
        self.metricTarget = metricTarget
        self.quickAdd = quickAdd
        self.isPinned = isPinned
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.logs = logs
    }
}

// MARK: - Routine types

nonisolated public enum GFRoutineRule: Hashable, Sendable {
    case allRequired
    case atLeast(Int)

    public var title: String {
        switch self {
        case .allRequired: return "All required"
        case .atLeast(let n): return "At least \(max(1, n))"
        }
    }
}

extension GFRoutineRule: Codable {
    private enum CodingKeys: String, CodingKey { case kind, n }
    private enum Kind: String, Codable { case allRequired, atLeast }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .allRequired:
            try c.encode(Kind.allRequired, forKey: .kind)
        case .atLeast(let n):
            try c.encode(Kind.atLeast, forKey: .kind)
            try c.encode(n, forKey: .n)
        }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try c.decode(Kind.self, forKey: .kind)
        switch kind {
        case .allRequired:
            self = .allRequired
        case .atLeast:
            self = .atLeast(try c.decode(Int.self, forKey: .n))
        }
    }
}

nonisolated public struct GFRoutineStepLog: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var day: Date
    public init(id: UUID = UUID(), day: Date) { self.id = id; self.day = day }
}

nonisolated public struct GFRoutineStep: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var order: Int
    public var isOptional: Bool
    public var logs: [GFRoutineStepLog]

    public init(id: UUID = UUID(), title: String, order: Int, isOptional: Bool, logs: [GFRoutineStepLog] = []) {
        self.id = id
        self.title = title
        self.order = order
        self.isOptional = isOptional
        self.logs = logs
    }
}

nonisolated public struct GFRoutine: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var emoji: String
    public var colorHex: String
    public var rule: GFRoutineRule
    public var isPinned: Bool
    public var isArchived: Bool
    public var createdAt: Date
    public var steps: [GFRoutineStep]

    public init(
        id: UUID = UUID(),
        name: String,
        emoji: String = "✅",
        colorHex: String = "#16A34A",
        rule: GFRoutineRule = .allRequired,
        isPinned: Bool = false,
        isArchived: Bool = false,
        createdAt: Date = Date(),
        steps: [GFRoutineStep] = []
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
        self.rule = rule
        self.isPinned = isPinned
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.steps = steps
    }
}

// MARK: - Event log types

nonisolated public struct GFEventLog: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var loggedAt: Date
    public var note: String?

    public init(id: UUID = UUID(), loggedAt: Date, note: String? = nil) {
        self.id = id
        self.loggedAt = loggedAt
        self.note = note
    }
}

nonisolated public struct GFEvent: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var emoji: String
    public var colorHex: String
    public var isPinned: Bool
    public var isArchived: Bool
    public var createdAt: Date
    public var logs: [GFEventLog]

    public init(
        id: UUID = UUID(),
        name: String,
        emoji: String = "📌",
        colorHex: String = "#0EA5E9",
        isPinned: Bool = false,
        isArchived: Bool = false,
        createdAt: Date = Date(),
        logs: [GFEventLog] = []
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
        self.isPinned = isPinned
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.logs = logs
    }
}

// MARK: - Widget-ish snapshot types (used by GFStore)

nonisolated public enum GFFocusItemType: String, Codable, Hashable, Sendable { case habit, routine, event }

nonisolated public struct GFFocusItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var type: GFFocusItemType
    public var title: String
    public var emoji: String
    public var colorHex: String
    public var subtitle: String
    public var isCompleteToday: Bool
}

nonisolated public struct GFWidgetSnapshot: Codable, Hashable, Sendable {
    public var generatedAt: Date
    public var focus: [GFFocusItem]
}
