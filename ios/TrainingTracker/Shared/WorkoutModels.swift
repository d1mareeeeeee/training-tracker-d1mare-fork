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
        case .iridescent: return "Перламутр"
        case .aurora: return "Аврора"
        case .sunset: return "Закат"
        case .obsidian: return "Обсидиан"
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
        case .liquidRefraction: return "Жидкое стекло"
        case .hydroflask: return "Капсулы"
        case .obsidianLens: return "Обсидиановая линза"
        }
    }

    var subtitle: String {
        switch self {
        case .liquidRefraction: return "Преломление и хроматический контур"
        case .hydroflask: return "Светящиеся капсулы и тонкие линии"
        case .obsidianLens: return "Дымчатый кристалл для OLED"
        }
    }
}

struct LibraryExercise: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var muscleGroup: String?

    var displayName: String { muscleGroup.map { "\($0). \(name)" } ?? name }
}

struct WorkoutSet: Codable, Hashable {
    var weight: Double
    var reps: Int
    /// Partial (half) reps done after the full reps. 0 = none.
    var partialReps: Int
    /// Reps in reserve. nil = not recorded.
    var rir: Double?

    /// Set copied from another workout: nil = normal set, .pending = not touched yet, .edited = changed/confirmed.
    /// Tracked per set, never by comparing with the source workout.
    var copyState: SetCopyState?

    init(weight: Double, reps: Int, partialReps: Int = 0, rir: Double? = nil, copyState: SetCopyState? = nil) {
        self.weight = weight
        self.reps = reps
        self.partialReps = partialReps
        self.rir = rir
        self.copyState = copyState
    }

    private enum CodingKeys: String, CodingKey {
        case weight, reps, partialReps, rir, copyState
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        weight = try container.decode(Double.self, forKey: .weight)
        reps = try container.decode(Int.self, forKey: .reps)
        partialReps = try container.decodeIfPresent(Int.self, forKey: .partialReps) ?? 0
        rir = try container.decodeIfPresent(Double.self, forKey: .rir)
        copyState = try container.decodeIfPresent(SetCopyState.self, forKey: .copyState)
    }
}

enum SetCopyState: String, Codable, Hashable {
    case pending
    case edited
}

enum WeightUnit {
    static let kg = "кг"
    static let lb = "фнт"
    static let all = [kg, lb]
}

struct WorkoutEntry: Codable, Hashable {
    var key: String
    var name: String
    var sets: [WorkoutSet]
    var note: String
    /// "кг" or "фнт".
    var unit: String
    var linkedToPrevious = false
    var muscleGroup: String?

    var displayName: String { muscleGroup.map { "\($0). \(name)" } ?? name }

    init(key: String, name: String, sets: [WorkoutSet], note: String, unit: String = WeightUnit.kg, muscleGroup: String? = nil) {
        self.key = key
        self.name = name
        self.sets = sets
        self.note = note
        self.unit = unit
        self.muscleGroup = muscleGroup
    }

    private enum CodingKeys: String, CodingKey {
        case key, name, sets, note, unit, linkedToPrevious, muscleGroup
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.decode(String.self, forKey: .key)
        name = try container.decode(String.self, forKey: .name)
        sets = try container.decode([WorkoutSet].self, forKey: .sets)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        muscleGroup = try container.decodeIfPresent(String.self, forKey: .muscleGroup)
        linkedToPrevious = try container.decodeIfPresent(Bool.self, forKey: .linkedToPrevious) ?? false
        unit = try container.decodeIfPresent(String.self, forKey: .unit) ?? WeightUnit.kg
    }
}

struct WorkoutSession: Codable, Identifiable, Hashable {
    let id: String
    let date: String
    var dayId: String
    var dayTitle: String
    var note: String
    var entries: [WorkoutEntry]
    /// Where the workout took place. "" = not set.
    var location: String

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case dayId
        case dayTitle
        case split
        case note
        case entries
        case location
    }

    init(id: String, date: String, dayId: String, dayTitle: String, note: String, entries: [WorkoutEntry], location: String = "") {
        self.id = id
        self.date = date
        self.dayId = dayId
        self.dayTitle = dayTitle
        self.note = note
        self.entries = entries
        self.location = location
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        date = try container.decode(String.self, forKey: .date)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        entries = try container.decodeIfPresent([WorkoutEntry].self, forKey: .entries) ?? []
        location = try container.decodeIfPresent(String.self, forKey: .location) ?? ""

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
        try container.encode(location, forKey: .location)
    }

    var totalVolumeKg: Double {
        entries.reduce(0) { sum, entry in
            let factor = entry.unit == WeightUnit.lb ? 0.4536 : 1.0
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

final class WorkoutStore {
    static let shared = WorkoutStore()
    static let appGroupID = "group.com.misha.trainingtracker"

    private let sessionsKey = "t11_swift_sessions_v1"
    private let paletteKey = "t11_theme_palette_v1"
    private let designStyleKey = "t11_design_style_v1"
    private let restSecondsKey = "t11_rest_seconds_v1"
    private let muscleGroupsKey = "t11_muscle_groups_v1"
    private let libraryKey = "t11_exercise_library_v1"
    private let freeSessionDraftKey = "t11_free_session_draft_v1"
    private let locationsKey = "t11_locations_v1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = UserDefaults(suiteName: WorkoutStore.appGroupID) ?? .standard) {
        self.defaults = defaults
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

    func loadMuscleGroups() -> [String] {
        defaults.stringArray(forKey: muscleGroupsKey) ?? []
    }

    func addMuscleGroup(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let groups = loadMuscleGroups()
        if let existing = groups.first(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            return existing
        }
        defaults.set(groups + [name], forKey: muscleGroupsKey)
        return name
    }

    func migrateMuscleGroupsIfNeeded() {
        let flag = "t11_split_muscle_groups_v1"
        guard !isFlagSet(flag) else { return }
        func split(_ full: String) -> (String, String?) {
            guard let separator = full.range(of: ". ") else { return (full, nil) }
            let name = full[separator.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, let group = addMuscleGroup(String(full[..<separator.lowerBound])) else { return (full, nil) }
            return (name, group)
        }
        func migrate(_ session: inout WorkoutSession) {
            for i in session.entries.indices where session.entries[i].muscleGroup == nil {
                let (name, group) = split(session.entries[i].name)
                session.entries[i].name = name
                session.entries[i].muscleGroup = group
            }
        }
        var library = loadLibrary()
        for i in library.indices where library[i].muscleGroup == nil {
            let (name, group) = split(library[i].name)
            library[i].name = name
            library[i].muscleGroup = group
        }
        saveLibrary(library)
        var sessions = loadSessions()
        for i in sessions.indices { migrate(&sessions[i]) }
        saveSessions(sessions)
        if var draft = loadFreeSessionDraft() {
            migrate(&draft)
            saveFreeSessionDraft(draft)
        }
        setFlag(flag)
    }

    func loadLibrary() -> [LibraryExercise] {
        guard let data = defaults.data(forKey: libraryKey),
              let decoded = try? JSONDecoder().decode([LibraryExercise].self, from: data) else {
            return []
        }
        return decoded
    }

    func saveLibrary(_ library: [LibraryExercise]) {
        if let data = try? JSONEncoder().encode(library) {
            defaults.set(data, forKey: libraryKey)
        }
    }

    /// Adds an exercise to the library (or returns the existing one with the same name).
    @discardableResult
    func addLibraryExercise(named rawName: String, muscleGroup: String? = nil) -> LibraryExercise? {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        var library = loadLibrary()
        if let existing = library.first(where: { $0.muscleGroup == muscleGroup && $0.name.compare(name, options: .caseInsensitive) == .orderedSame }) {
            return existing
        }
        let created = LibraryExercise(id: UUID().uuidString, name: name, muscleGroup: muscleGroup)
        library.append(created)
        saveLibrary(library)
        return created
    }

    /// Renames a library exercise and updates its name in past workouts and the open draft.
    func renameLibraryExercise(id: String, to rawName: String, muscleGroup: String?) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        var library = loadLibrary()
        guard let idx = library.firstIndex(where: { $0.id == id }) else { return }
        library[idx].name = name
        library[idx].muscleGroup = muscleGroup
        saveLibrary(library)

        var sessions = loadSessions()
        for s in sessions.indices {
            for e in sessions[s].entries.indices where sessions[s].entries[e].key == id {
                sessions[s].entries[e].name = name
                sessions[s].entries[e].muscleGroup = muscleGroup
            }
        }
        saveSessions(sessions)

        if var draft = loadFreeSessionDraft() {
            for e in draft.entries.indices where draft.entries[e].key == id {
                draft.entries[e].name = name
                draft.entries[e].muscleGroup = muscleGroup
            }
            saveFreeSessionDraft(draft)
        }
    }

    /// Removes an exercise from the library. Past workouts keep their records.
    func deleteLibraryExercise(id: String) {
        var library = loadLibrary()
        library.removeAll { $0.id == id }
        saveLibrary(library)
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

    func isFlagSet(_ key: String) -> Bool {
        defaults.bool(forKey: key)
    }

    func setFlag(_ key: String) {
        defaults.set(true, forKey: key)
    }

    func mergeLiftNamesIfNeeded() {
        let flag = "t11_merge_lift_names_v1"
        guard !isFlagSet(flag) else { return }
        var library = loadLibrary()
        var sessions = loadSessions()
        var draft = loadFreeSessionDraft()

        for (short, full) in [("жл", "жим лежа"), ("ст", "становая тяга")] {
            func normalized(_ name: String) -> String {
                name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    .replacingOccurrences(of: "ё", with: "е")
            }
            func matches(_ name: String) -> Bool {
                let value = normalized(name)
                return value == short || value == full
            }
            let variants = library.filter { matches($0.name) }
            let preferred = variants.first { normalized($0.name) == full } ?? variants.first
            let ids = Set(variants.map(\.id))
            let group = preferred?.muscleGroup ?? variants.compactMap(\.muscleGroup).first
            var key = preferred?.id
            if let index = library.firstIndex(where: { $0.id == key }) {
                library[index].name = full
                library[index].muscleGroup = group
                library.removeAll { ids.contains($0.id) && $0.id != key }
            }

            func update(_ session: inout WorkoutSession) {
                var entries: [WorkoutEntry] = []
                for var entry in session.entries {
                    if ids.contains(entry.key) || matches(entry.name) {
                        if key == nil { key = entry.key }
                        entry.key = key ?? entry.key
                        entry.name = full
                        entry.muscleGroup = group ?? entry.muscleGroup
                        if let i = entries.firstIndex(where: { $0.key == entry.key && $0.unit == entry.unit }) {
                            entries[i].sets += entry.sets
                            if !entry.note.isEmpty && entry.note != entries[i].note {
                                entries[i].note = [entries[i].note, entry.note].filter { !$0.isEmpty }.joined(separator: "\n")
                            }
                            continue
                        }
                    }
                    entries.append(entry)
                }
                session.entries = entries
            }
            for i in sessions.indices { update(&sessions[i]) }
            if var current = draft {
                update(&current)
                draft = current
            }
        }
        saveSessions(sessions)
        saveFreeSessionDraft(draft)
        saveLibrary(library)
        setFlag(flag)
    }

    func renameHomeLocationIfNeeded() {
        let flag = "t11_lowercase_home_v1"
        guard !isFlagSet(flag) else { return }
        let locations = loadLocations()
        if locations.contains("Дом") {
            var seenHome = false
            let renamed = locations.compactMap { place -> String? in
                guard place == "Дом" || place == "дом" else { return place }
                guard !seenHome else { return nil }
                seenHome = true
                return "дом"
            }
            defaults.set(renamed, forKey: locationsKey)
        }
        var sessions = loadSessions()
        let matches = sessions.indices.filter { sessions[$0].location == "Дом" }
        if !matches.isEmpty {
            for i in matches { sessions[i].location = "дом" }
            saveSessions(sessions)
        }
        if var draft = loadFreeSessionDraft(), draft.location == "Дом" {
            draft.location = "дом"
            saveFreeSessionDraft(draft)
        }
        setFlag(flag)
    }

    func loadLocations() -> [String] {
        defaults.stringArray(forKey: locationsKey) ?? []
    }

    /// Adds a training location (case-insensitive duplicates are ignored). Returns the stored name.
    @discardableResult
    func addLocation(_ rawName: String) -> String? {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        var locations = loadLocations()
        if let existing = locations.first(where: { $0.compare(name, options: .caseInsensitive) == .orderedSame }) {
            return existing
        }
        locations.append(name)
        defaults.set(locations, forKey: locationsKey)
        return name
    }

    func deleteLocation(_ name: String) {
        var locations = loadLocations()
        locations.removeAll { $0 == name }
        defaults.set(locations, forKey: locationsKey)
    }

    func loadFreeSessionDraft() -> WorkoutSession? {
        guard let data = defaults.data(forKey: freeSessionDraftKey) else { return nil }
        return try? JSONDecoder().decode(WorkoutSession.self, from: data)
    }

    func saveFreeSessionDraft(_ session: WorkoutSession?) {
        guard let session else {
            defaults.removeObject(forKey: freeSessionDraftKey)
            return
        }
        if let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: freeSessionDraftKey)
        }
    }

    static func formatWeight(_ w: Double) -> String {
        w.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(w)) : String(format: "%.1f", w)
    }

    static let initialSessions: [WorkoutSession] = []
}

extension WorkoutStore {
    private struct Backup: Codable {
        let version: Int
        var sessions: [WorkoutSession]
        var library: [LibraryExercise]
        var muscleGroups: [String]
        var locations: [String]
        var draft: WorkoutSession?
    }

    private func snapshot() -> Backup {
        Backup(version: 1, sessions: loadSessions(), library: loadLibrary(), muscleGroups: loadMuscleGroups(),
               locations: loadLocations(), draft: loadFreeSessionDraft())
    }

    func exportBackup() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(snapshot())
    }

    enum ImportMode { case replace, merge }

    private func merging(_ incoming: Backup) -> Backup {
        var result = snapshot()
        func union(_ current: [String], _ extra: [String]) -> [String] {
            var seen = Set(current.map { $0.lowercased() })
            return current + extra.filter { seen.insert($0.lowercased()).inserted }
        }
        result.locations = union(result.locations, incoming.locations)
        result.muscleGroups = union(result.muscleGroups, incoming.muscleGroups)
        var mapping: [String: LibraryExercise] = [:]
        for var item in incoming.library {
            if let group = item.muscleGroup {
                item.muscleGroup = result.muscleGroups.first { $0.lowercased() == group.lowercased() } ?? group
            }
            if let match = result.library.first(where: { $0.id == item.id }) ?? result.library.first(where: {
                $0.name.lowercased() == item.name.lowercased() && $0.muscleGroup == item.muscleGroup
            }) {
                mapping[item.id] = match
            } else {
                result.library.append(item)
                mapping[item.id] = item
            }
        }
        func mapped(_ source: WorkoutSession) -> WorkoutSession {
            var session = source
            for i in session.entries.indices {
                guard let item = mapping[session.entries[i].key] else { continue }
                session.entries[i].key = item.id
                session.entries[i].name = item.name
                session.entries[i].muscleGroup = item.muscleGroup
            }
            session.location = result.locations.first { $0.lowercased() == source.location.lowercased() } ?? source.location
            return session
        }
        let ids = Set(result.sessions.map(\.id))
        let additions = incoming.sessions.filter { !ids.contains($0.id) }.map(mapped)
        result.sessions += additions
        if result.draft == nil, let draft = incoming.draft, !result.sessions.contains(where: { $0.id == draft.id }) {
            result.draft = mapped(draft)
        }
        return result
    }

    enum BackupError: LocalizedError {
        case unsupportedVersion, invalidData
        var errorDescription: String? {
            switch self {
            case .unsupportedVersion: return "Версия резервной копии не поддерживается."
            case .invalidData: return "Файл повреждён или не является резервной копией тренировок."
            }
        }
    }

    func importBackup(_ data: Data, mode: ImportMode) throws {
        struct Header: Decodable { let version: Int }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else { throw BackupError.invalidData }
        guard header.version == 1 else { throw BackupError.unsupportedVersion }
        guard let incoming = try? decoder.decode(Backup.self, from: data) else { throw BackupError.invalidData }
        let backup = mode == .merge ? merging(incoming) : incoming
        try validate(incoming)
        if mode == .merge { try validate(backup) }
        saveSessions(backup.sessions)
        saveLibrary(backup.library)
        defaults.set(backup.locations, forKey: locationsKey)
        defaults.set(backup.muscleGroups, forKey: muscleGroupsKey)
        saveFreeSessionDraft(backup.draft)
    }

    private func validate(_ backup: Backup) throws {
        let dates = DateFormatter()
        dates.locale = Locale(identifier: "en_US_POSIX")
        dates.dateFormat = "yyyy-MM-dd"
        var ids = Set<String>()
        var keys = Set<String>()
        for item in backup.library {
            guard !item.id.isEmpty, !item.name.isEmpty, keys.insert(item.id).inserted else { throw BackupError.invalidData }
        }
        for session in backup.sessions + (backup.draft.map { [$0] } ?? []) {
            guard !session.id.isEmpty, ids.insert(session.id).inserted,
                  !session.entries.isEmpty || session.id == backup.draft?.id,
                  let date = dates.date(from: session.date), dates.string(from: date) == session.date else {
                throw BackupError.invalidData
            }
            var exercises = Set<String>()
            for entry in session.entries {
                guard !entry.key.isEmpty, !entry.name.isEmpty, exercises.insert(entry.key).inserted,
                      WeightUnit.all.contains(entry.unit), entry.sets.allSatisfy({
                          $0.weight >= 0 && $0.weight < Double(Int.max) && $0.reps >= 0 && $0.partialReps >= 0 && abs($0.rir ?? 0) < Double(Int.max)
                      }) else { throw BackupError.invalidData }
            }
        }
    }
}
