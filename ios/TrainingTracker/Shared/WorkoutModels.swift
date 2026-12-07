import Foundation
import SwiftUI

enum ThemePalette: String, CaseIterable, Codable, Identifiable {
    case iridescent = "iridescent"
    case aurora = "aurora"
    case sunset = "sunset"
    case obsidian = "obsidian"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .iridescent: return "Iridescent"
        case .aurora: return "Aurora"
        case .sunset: return "Sunset"
        case .obsidian: return "Obsidian"
        }
    }

    var primaryGlow: Color {
        switch self {
        case .iridescent: return Color(red: 0.42, green: 0.80, blue: 0.98)
        case .aurora: return Color(red: 0.20, green: 0.85, blue: 0.65)
        case .sunset: return Color(red: 0.98, green: 0.56, blue: 0.34)
        case .obsidian: return Color(red: 0.72, green: 0.82, blue: 0.92)
        }
    }

    var secondaryGlow: Color {
        switch self {
        case .iridescent: return Color(red: 0.96, green: 0.54, blue: 0.46)
        case .aurora: return Color(red: 0.32, green: 0.64, blue: 0.98)
        case .sunset: return Color(red: 0.88, green: 0.42, blue: 0.72)
        case .obsidian: return Color(red: 0.40, green: 0.46, blue: 0.56)
        }
    }

    var tertiaryGlow: Color {
        switch self {
        case .iridescent: return Color(red: 0.65, green: 0.55, blue: 0.98)
        case .aurora: return Color(red: 0.48, green: 0.90, blue: 0.80)
        case .sunset: return Color(red: 0.98, green: 0.78, blue: 0.34)
        case .obsidian: return Color(red: 0.55, green: 0.65, blue: 0.78)
        }
    }
}

enum DesignStyle: String, CaseIterable, Codable, Identifiable {
    case liquidRefraction = "liquidRefraction"
    case hydroflask = "hydroflask"
    case obsidianLens = "obsidianLens"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .liquidRefraction: return "Liquid Glass"
        case .hydroflask: return "Hydroflask"
        case .obsidianLens: return "Obsidian Lens"
        }
    }

    var subtitle: String {
        switch self {
        case .liquidRefraction: return "Refraction & chromatic rim"
        case .hydroflask: return "Luminous capsules & hairline"
        case .obsidianLens: return "OLED smoked crystal"
        }
    }
}

struct ExerciseTemplate: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var targetSets: Int
    var targetReps: Int
    var step: Double
    var unit: String
    var savedWeights: [Double]
}

struct WorkoutDay: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var shortNote: String
    var exercises: [ExerciseTemplate]
}

struct WorkoutSet: Codable, Hashable {
    var weight: Double
    var reps: Int
}

struct WorkoutEntry: Codable, Hashable {
    let key: String
    var name: String
    var sets: [WorkoutSet]
    var note: String
}

struct WorkoutSession: Codable, Identifiable, Hashable {
    let id: String
    let date: String
    var dayId: String
    var dayTitle: String
    var note: String
    var entries: [WorkoutEntry]

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case dayId
        case dayTitle
        case split
        case note
        case entries
    }

    init(id: String, date: String, dayId: String, dayTitle: String, note: String, entries: [WorkoutEntry]) {
        self.id = id
        self.date = date
        self.dayId = dayId
        self.dayTitle = dayTitle
        self.note = note
        self.entries = entries
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        date = try container.decode(String.self, forKey: .date)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        entries = try container.decodeIfPresent([WorkoutEntry].self, forKey: .entries) ?? []

        if let decodedDayId = try container.decodeIfPresent(String.self, forKey: .dayId) {
            dayId = decodedDayId
            if let decodedTitle = try container.decodeIfPresent(String.self, forKey: .dayTitle), !decodedTitle.isEmpty {
                dayTitle = decodedTitle
            } else {
                dayTitle = Self.legacyDayTitle(for: decodedDayId)
            }
        } else if let legacySplit = try container.decodeIfPresent(String.self, forKey: .split) {
            dayId = legacySplit
            dayTitle = Self.legacyDayTitle(for: legacySplit)
        } else {
            dayId = "chest+biceps"
            dayTitle = "Chest + Biceps"
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(date, forKey: .date)
        try container.encode(dayId, forKey: .dayId)
        try container.encode(dayTitle, forKey: .dayTitle)
        try container.encode(note, forKey: .note)
        try container.encode(entries, forKey: .entries)
    }

    var totalVolumeKg: Double {
        let lbKeys = Set(
            WorkoutStore.shared.loadProgram()
                .flatMap(\.exercises)
                .filter { $0.unit.lowercased() == "lb" }
                .map(\.id)
        )
        return entries.reduce(0) { sum, entry in
            let isLb = entry.key == "calf_raise" || lbKeys.contains(entry.key)
            let factor = isLb ? 0.4536 : 1.0
            return sum + entry.sets.reduce(0) { $0 + $1.weight * factor * Double($1.reps) }
        }
    }

    private static func legacyDayTitle(for split: String) -> String {
        switch split {
        case "chest+biceps": return "Chest + Biceps"
        case "back+triceps": return "Back + Triceps"
        case "legs+shoulders": return "Legs + Shoulders"
        default: return split
        }
    }
}

struct ExercisePlan: Identifiable, Hashable {
    let id: String
    let name: String
    let targetSets: Int
    let targetReps: Int
    let step: Double
    let unit: String
    let targetWeight: Double
    let prevSummary: String
    let rationale: String
    let savedWeights: [Double]
}

struct ActiveDraftState: Codable, Equatable {
    var dayId: String
    var entries: [WorkoutEntry]
    var currentExerciseId: String
    var currentExerciseName: String
    var currentWeight: Double
    var currentReps: Int
    var currentUnit: String
    var currentTargetSets: Int
    var timerEndDate: Date?
    var timerDuration: Int
    var updatedAt: Date
}

final class WorkoutStore {
    static let shared = WorkoutStore()
    static let appGroupID = "group.com.misha.trainingtracker"

    private let sessionsKey = "t11_swift_sessions_v1"
    private let paletteKey = "t11_theme_palette_v1"
    private let designStyleKey = "t11_design_style_v1"
    private let restSecondsKey = "t11_rest_seconds_v1"
    private let programKey = "t11_program_v1"
    private let activeDraftKey = "t11_active_draft_v1"

    private var defaults: UserDefaults {
        UserDefaults(suiteName: Self.appGroupID) ?? .standard
    }

    func loadPalette() -> ThemePalette {
        if let raw = defaults.string(forKey: paletteKey),
           let p = ThemePalette(rawValue: raw) {
            return p
        }
        return .iridescent
    }

    func savePalette(_ palette: ThemePalette) {
        defaults.set(palette.rawValue, forKey: paletteKey)
    }

    func loadDesignStyle() -> DesignStyle {
        if let raw = defaults.string(forKey: designStyleKey),
           let style = DesignStyle(rawValue: raw) {
            return style
        }
        return .liquidRefraction
    }

    func saveDesignStyle(_ style: DesignStyle) {
        defaults.set(style.rawValue, forKey: designStyleKey)
    }

    func loadRestSeconds() -> Int {
        let val = defaults.integer(forKey: restSecondsKey)
        return val > 0 ? val : 90
    }

    func saveRestSeconds(_ seconds: Int) {
        defaults.set(seconds, forKey: restSecondsKey)
    }

    func loadProgram() -> [WorkoutDay] {
        if let data = defaults.data(forKey: programKey),
           let decoded = try? JSONDecoder().decode([WorkoutDay].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        return Self.defaultProgram
    }

    func saveProgram(_ program: [WorkoutDay]) {
        if let data = try? JSONEncoder().encode(program) {
            defaults.set(data, forKey: programKey)
        }
    }

    func loadSessions() -> [WorkoutSession] {
        if let data = defaults.data(forKey: sessionsKey),
           let decoded = try? JSONDecoder().decode([WorkoutSession].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        return Self.initialSessions
    }

    func saveSessions(_ sessions: [WorkoutSession]) {
        if let data = try? JSONEncoder().encode(sessions) {
            defaults.set(data, forKey: sessionsKey)
        }
    }

    func loadActiveDraft() -> ActiveDraftState? {
        guard let data = defaults.data(forKey: activeDraftKey),
              let decoded = try? JSONDecoder().decode(ActiveDraftState.self, from: data) else {
            return nil
        }
        return decoded
    }

    func saveActiveDraft(_ draft: ActiveDraftState?) {
        guard let draft else {
            defaults.removeObject(forKey: activeDraftKey)
            return
        }
        if let data = try? JSONEncoder().encode(draft) {
            defaults.set(data, forKey: activeDraftKey)
        }
    }

    @discardableResult
    func addSavedWeight(_ weight: Double, forExerciseId: String) -> [WorkoutDay] {
        let rounded = Self.roundWeight(weight)
        var program = loadProgram()
        for dayIdx in program.indices {
            for exIdx in program[dayIdx].exercises.indices where program[dayIdx].exercises[exIdx].id == forExerciseId {
                let merged = Self.normalizedWeights(program[dayIdx].exercises[exIdx].savedWeights + [rounded])
                program[dayIdx].exercises[exIdx].savedWeights = merged
            }
        }
        saveProgram(program)
        return program
    }

    @discardableResult
    func removeSavedWeight(_ weight: Double, forExerciseId: String) -> [WorkoutDay] {
        let rounded = Self.roundWeight(weight)
        var program = loadProgram()
        for dayIdx in program.indices {
            for exIdx in program[dayIdx].exercises.indices where program[dayIdx].exercises[exIdx].id == forExerciseId {
                program[dayIdx].exercises[exIdx].savedWeights.removeAll {
                    abs(Self.roundWeight($0) - rounded) < 0.05
                }
            }
        }
        saveProgram(program)
        return program
    }

    func nextDay(from sessions: [WorkoutSession], program: [WorkoutDay]) -> WorkoutDay {
        let activeProgram = program.isEmpty ? Self.defaultProgram : program
        guard let last = sessions.sorted(by: { $0.date < $1.date }).last,
              let idx = activeProgram.firstIndex(where: { $0.id == last.dayId }) else {
            return activeProgram.first ?? Self.defaultProgram[0]
        }
        return activeProgram[(idx + 1) % activeProgram.count]
    }

    func buildPlan(for day: WorkoutDay, sessions: [WorkoutSession]) -> [ExercisePlan] {
        let sortedSessions = sessions.sorted(by: { $0.date > $1.date })
        let prevDaySession = sortedSessions.first(where: { $0.dayId == day.id })

        return day.exercises.map { tpl in
            let historicalWeights = sortedSessions
                .flatMap(\.entries)
                .filter { $0.key == tpl.id }
                .flatMap(\.sets)
                .map(\.weight)

            let prevEntry = prevDaySession?.entries.first(where: { $0.key == tpl.id })
                ?? sortedSessions.compactMap { $0.entries.first(where: { $0.key == tpl.id }) }.first

            guard let prevEntry, let lastSet = prevEntry.sets.last else {
                let fallbackTarget = 20.0
                let mergedWeights = Self.normalizedWeights(tpl.savedWeights + historicalWeights + [fallbackTarget])
                return ExercisePlan(
                    id: tpl.id,
                    name: tpl.name,
                    targetSets: tpl.targetSets,
                    targetReps: tpl.targetReps,
                    step: tpl.step,
                    unit: tpl.unit,
                    targetWeight: fallbackTarget,
                    prevSummary: "No prior log",
                    rationale: "Baseline start",
                    savedWeights: mergedWeights
                )
            }

            let note = prevEntry.note.lowercased()
            let minReps = prevEntry.sets.map(\.reps).min() ?? 0
            let hasDeload = note.contains("deload") || note.contains("dropped") || note.contains("form")
            let allClean = minReps >= tpl.targetReps && !note.contains("shallow") && !note.contains("cheating")

            let targetWeight: Double
            let rationale: String

            if note.contains("shallow") {
                targetWeight = max(tpl.step, Self.roundWeight(lastSet.weight - tpl.step))
                rationale = "Drop for depth"
            } else if hasDeload {
                targetWeight = Self.roundWeight(lastSet.weight)
                rationale = "Hold after deload"
            } else if allClean {
                targetWeight = Self.roundWeight(lastSet.weight + tpl.step)
                rationale = "+\(Self.formatWeight(tpl.step)) \(tpl.unit)"
            } else {
                targetWeight = Self.roundWeight(prevEntry.sets.map(\.weight).max() ?? lastSet.weight)
                rationale = "Complete \(tpl.targetSets)×\(tpl.targetReps)"
            }

            let summary = prevEntry.sets
                .map { "\(Self.formatWeight($0.weight))×\($0.reps)" }
                .joined(separator: ", ")
            let mergedWeights = Self.normalizedWeights(tpl.savedWeights + historicalWeights + [targetWeight])

            return ExercisePlan(
                id: tpl.id,
                name: tpl.name,
                targetSets: tpl.targetSets,
                targetReps: tpl.targetReps,
                step: tpl.step,
                unit: tpl.unit,
                targetWeight: targetWeight,
                prevSummary: summary,
                rationale: rationale,
                savedWeights: mergedWeights
            )
        }
    }

    @discardableResult
    func logSetInActiveDraft(
        exerciseId: String,
        exerciseName: String,
        weight: Double,
        reps: Int,
        unit: String,
        targetSets: Int,
        dayId: String,
        noteTag: String = ""
    ) -> ActiveDraftState {
        let existing = loadActiveDraft()
        var entries = (existing?.dayId == dayId) ? (existing?.entries ?? []) : []
        let newSet = WorkoutSet(weight: Self.roundWeight(weight), reps: reps)

        if let idx = entries.firstIndex(where: { $0.key == exerciseId }) {
            entries[idx].sets.append(newSet)
            entries[idx].name = exerciseName
            if !noteTag.isEmpty {
                if entries[idx].note.isEmpty {
                    entries[idx].note = noteTag
                } else if !entries[idx].note.lowercased().contains(noteTag.lowercased()) {
                    entries[idx].note += ", \(noteTag)"
                }
            }
        } else {
            entries.append(WorkoutEntry(key: exerciseId, name: exerciseName, sets: [newSet], note: noteTag))
        }

        let updated = ActiveDraftState(
            dayId: dayId,
            entries: entries,
            currentExerciseId: exerciseId,
            currentExerciseName: exerciseName,
            currentWeight: Self.roundWeight(weight),
            currentReps: reps,
            currentUnit: unit,
            currentTargetSets: targetSets,
            timerEndDate: existing?.dayId == dayId ? existing?.timerEndDate : nil,
            timerDuration: existing?.timerDuration ?? loadRestSeconds(),
            updatedAt: Date()
        )
        saveActiveDraft(updated)
        return updated
    }

    static func formatWeight(_ w: Double) -> String {
        w.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(w)) : String(format: "%.1f", w)
    }

    private static func roundWeight(_ w: Double) -> Double {
        (w * 10).rounded() / 10
    }

    private static func normalizedWeights(_ weights: [Double]) -> [Double] {
        var unique: [Double] = []
        for w in weights where w > 0 {
            let r = roundWeight(w)
            if !unique.contains(where: { abs($0 - r) < 0.05 }) {
                unique.append(r)
            }
        }
        return unique.sorted()
    }

    static let defaultProgram: [WorkoutDay] = [
        WorkoutDay(
            id: "chest+biceps",
            title: "Chest + Biceps",
            shortNote: "4×8 compounds · 3×8 isolation · +2.5 kg on clean sets.",
            exercises: [
                ExerciseTemplate(id: "bench_flat", name: "Flat Bench Press", targetSets: 4, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [60, 62.5, 65, 67.5, 70]),
                ExerciseTemplate(id: "bench_incline", name: "Incline Bench Press", targetSets: 4, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [37.5, 40, 42.5, 45]),
                ExerciseTemplate(id: "biceps_bar", name: "Standing Barbell Curl", targetSets: 3, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [27.5, 30, 32.5, 35, 37.5]),
                ExerciseTemplate(id: "hammers", name: "Hammer Curls", targetSets: 3, targetReps: 8, step: 2.0, unit: "kg", savedWeights: [10, 12, 14, 16])
            ]
        ),
        WorkoutDay(
            id: "back+triceps",
            title: "Back + Triceps",
            shortNote: "4×8 compounds · 3×8 isolation · Focus on clean form.",
            exercises: [
                ExerciseTemplate(id: "row_waist", name: "Seated Cable Row", targetSets: 4, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [65.5, 68, 70.5, 73]),
                ExerciseTemplate(id: "row_shoulders", name: "High Row Machine", targetSets: 4, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [67.5, 70, 74.5, 77, 79.5]),
                ExerciseTemplate(id: "french_press", name: "Dumbbell French Press", targetSets: 4, targetReps: 8, step: 2.0, unit: "kg", savedWeights: [24, 26, 28, 30, 32]),
                ExerciseTemplate(id: "triceps_pushdown", name: "Triceps Pushdown", targetSets: 3, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [51.9, 54.4, 56.9, 59.4]),
                ExerciseTemplate(id: "abs_plate", name: "Weighted Plate Abs", targetSets: 4, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [15, 17.5, 20, 22.5, 25])
            ]
        ),
        WorkoutDay(
            id: "legs+shoulders",
            title: "Legs + Shoulders",
            shortNote: "4×8 squat · 3×8 accessories · Squat depth beats weight.",
            exercises: [
                ExerciseTemplate(id: "squat", name: "Barbell Squat", targetSets: 4, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [75, 77.5, 80, 82.5, 85]),
                ExerciseTemplate(id: "leg_curl", name: "Lying Leg Curl", targetSets: 3, targetReps: 8, step: 5.0, unit: "kg", savedWeights: [65, 70, 75, 80, 85]),
                ExerciseTemplate(id: "calf_raise", name: "Calf Raise", targetSets: 3, targetReps: 8, step: 10.0, unit: "lb", savedWeights: [210, 220, 230, 240, 250, 260]),
                ExerciseTemplate(id: "lateral_raise", name: "Dumbbell Lateral Raise", targetSets: 3, targetReps: 8, step: 2.0, unit: "kg", savedWeights: [16, 18, 20, 22, 24]),
                ExerciseTemplate(id: "bench_row", name: "Chest-Supported Row", targetSets: 3, targetReps: 8, step: 2.0, unit: "kg", savedWeights: [18, 20, 22, 24, 26])
            ]
        )
    ]

    static let initialSessions: [WorkoutSession] = []
}
