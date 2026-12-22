// Run on macOS: swiftc Shared/WorkoutModels.swift Tests/main.swift -o /tmp/workout-tests && /tmp/workout-tests
import Foundation

let suite = "BackupTests-" + UUID().uuidString
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }
let store = WorkoutStore(defaults: defaults)
let group = store.addMuscleGroup("Спина")!
let exercise = store.addLibraryExercise(named: "Тяга", muscleGroup: group)!
store.addLocation("Зал")
let set = WorkoutSet(weight: 22.5, reps: 8, partialReps: 2, rir: -0.5)
let row = WorkoutEntry(key: exercise.id, name: exercise.name, sets: [set], note: "темп", unit: WeightUnit.lb, muscleGroup: group)
let session = WorkoutSession(id: "one", date: "2025-01-01", dayId: "free", dayTitle: "Тренировка", note: "утро", entries: [row], location: "Зал")
store.saveSessions([session])
store.saveFreeSessionDraft(WorkoutSession(id: "draft", date: "2025-01-02", dayId: "free", dayTitle: "Тренировка", note: "", entries: [row]))
let data = try store.exportBackup()
let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
precondition(json["version"] as? Int == 1 && json["locations"] as? [String] == ["Зал"] && json["muscleGroups"] as? [String] == ["Спина"])
precondition((json["library"] as? [[String: String]])?.first?["name"] == "Тяга" && json["draft"] != nil)
let exported = try JSONDecoder().decode([WorkoutSession].self, from: JSONSerialization.data(withJSONObject: json["sessions"]!))
precondition(exported == [session])
print("PASS export")

let fixture = Data(#"{"version":1,"sessions":[{"id":"two","date":"2025-01-03","entries":[{"key":"x","name":"тяга","muscleGroup":"Спина","sets":[{"weight":12,"reps":4}]}]}],"library":[{"id":"x","name":"тяга","muscleGroup":"Спина"}],"locations":["Парк"],"muscleGroups":["Спина"]}"#.utf8)
try store.importBackup(fixture, mode: .replace)
precondition(store.loadSessions().map(\.id) == ["two"] && store.loadSessions()[0].entries[0].sets[0].reps == 4)
precondition(store.loadLocations() == ["Парк"] && store.loadLibrary().map(\.id) == ["x"] && store.loadFreeSessionDraft() == nil)
print("PASS import, replace")
try store.importBackup(data, mode: .replace)
let restored = try store.exportBackup()
precondition(restored == data)
print("PASS round trip")
try store.importBackup(fixture, mode: .merge)
precondition(store.loadSessions().first == session && store.loadSessions().map(\.id) == ["one", "two"])
precondition(store.loadSessions()[1].entries[0].key == exercise.id && store.loadLibrary() == [exercise])
precondition(store.loadLocations() == ["Зал", "Парк"] && store.loadFreeSessionDraft()?.id == "draft")
print("PASS merge")
var edited = store.loadSessions()
edited[1].note = "правка"
store.saveSessions(edited)
let before = try store.exportBackup()
try store.importBackup(fixture, mode: .merge)
let after = try store.exportBackup()
precondition(before == after)
print("PASS repeated import preserves edits")
func rejects(_ invalid: Data) throws {
    for mode in [WorkoutStore.ImportMode.replace, .merge] {
        do {
            try store.importBackup(invalid, mode: mode)
            print("FAIL accepted invalid backup")
            exit(1)
        } catch {
            let unchanged = try store.exportBackup()
            precondition(unchanged == before)
        }
    }
}
try rejects(Data(data.dropLast()))
print("PASS corrupt JSON")
var newer = json
newer["version"] = 2
try rejects(JSONSerialization.data(withJSONObject: newer))
print("PASS unsupported version")
var broken = json
broken["sessions"] = [["id":"missing-entries", "date":"2025-01-01"]]
try rejects(JSONSerialization.data(withJSONObject: broken))
broken["sessions"] = (json["sessions"] as! [Any]) + (json["sessions"] as! [Any])
try rejects(JSONSerialization.data(withJSONObject: broken))
print("PASS incomplete and duplicate sessions")

// WorkoutDate validation & formatting
precondition(WorkoutDate.parseISO("2024-02-29") != nil)
precondition(WorkoutDate.parseISO("2025-02-29") == nil)
precondition(WorkoutDate.parseISO("2025-13-01") == nil)
precondition(WorkoutDate.parseISO("25-01-01") == nil)
precondition(WorkoutDate.parseISO("2025-01-05") != nil)
if let leap = WorkoutDate.parseISO("2024-02-29") {
    precondition(WorkoutDate.isoString(from: leap) == "2024-02-29")
}
print("PASS WorkoutDate")

// Safe weight formatting (2 decimals, no Int overflow trap)
precondition(WorkoutStore.formatWeight(0) == "0")
precondition(WorkoutStore.formatWeight(-0.0) == "0")
precondition(WorkoutStore.formatWeight(20) == "20")
precondition(WorkoutStore.formatWeight(22.5) == "22.5")
precondition(WorkoutStore.formatWeight(1.25) == "1.25")
precondition(WorkoutStore.formatWeight(13.75) == "13.75")
precondition(WorkoutStore.formatWeight(-0.5) == "-0.5")
precondition(WorkoutStore.formatWeight(-1.0) == "-1")
precondition(WorkoutStore.formatWeight(.nan) == "0")
precondition(WorkoutStore.formatWeight(.infinity) == "0")
precondition(WorkoutStore.formatWeight(1e20).count > 0)
print("PASS formatWeight")

// Weight unit conversion
precondition(WeightUnit.convert(50, from: WeightUnit.kg, to: WeightUnit.kg) == 50)
precondition(abs(WeightUnit.convert(100, from: WeightUnit.lb, to: WeightUnit.kg) - 45.36) < 0.01)
let backToKg = WeightUnit.convert(WeightUnit.convert(60, from: WeightUnit.kg, to: WeightUnit.lb), from: WeightUnit.lb, to: WeightUnit.kg)
precondition(abs(backToKg - 60) < 0.02)
print("PASS WeightUnit.convert")

// Stable same-day ordering
let sameDayA = WorkoutSession(id: "a", date: "2025-02-01", dayId: "free", dayTitle: "Тренировка", note: "", entries: [row])
let sameDayB = WorkoutSession(id: "b", date: "2025-02-01", dayId: "free", dayTitle: "Тренировка", note: "", entries: [row])
let earlierDay = WorkoutSession(id: "c", date: "2025-01-31", dayId: "free", dayTitle: "Тренировка", note: "", entries: [row])
precondition([sameDayA, earlierDay, sameDayB].chronological.map(\.id) == ["c", "a", "b"])
precondition([sameDayA, earlierDay, sameDayB].reverseChronological.map(\.id) == ["b", "a", "c"])
print("PASS chronological ordering")

// Merge backup with case-variant library duplicates & mixed units in one session
let dupFixture = Data(#"""
{
  "version": 1,
  "sessions": [
    {
      "id": "dup-same-unit",
      "date": "2025-01-04",
      "entries": [
        {"key": "u1", "name": "тяга", "muscleGroup": "Спина", "unit": "кг", "sets": [{"weight": 40, "reps": 8}], "note": "n1"},
        {"key": "u2", "name": "ТЯГА", "muscleGroup": "спина", "unit": "кг", "sets": [{"weight": 42.5, "reps": 6}], "note": "n2"}
      ]
    },
    {
      "id": "dup-mixed-unit",
      "date": "2025-01-05",
      "entries": [
        {"key": "m1", "name": "тяга", "muscleGroup": "Спина", "unit": "кг", "sets": [{"weight": 40, "reps": 8}]},
        {"key": "m2", "name": "Тяга", "muscleGroup": "Спина", "unit": "фнт", "sets": [{"weight": 90, "reps": 8}]}
      ]
    }
  ],
  "library": [
    {"id": "u1", "name": "тяга", "muscleGroup": "Спина"},
    {"id": "u2", "name": "ТЯГА", "muscleGroup": "спина"},
    {"id": "m1", "name": "тяга", "muscleGroup": "Спина"},
    {"id": "m2", "name": "Тяга", "muscleGroup": "Спина"}
  ],
  "locations": [],
  "muscleGroups": ["Спина", "спина"]
}
"""#.utf8)
try store.importBackup(dupFixture, mode: .merge)
let sameUnitSession = store.loadSessions().first { $0.id == "dup-same-unit" }!
precondition(sameUnitSession.entries.count == 1 && sameUnitSession.entries[0].sets.count == 2)
let mixedUnitSession = store.loadSessions().first { $0.id == "dup-mixed-unit" }!
precondition(mixedUnitSession.entries.count == 2 && Set(mixedUnitSession.entries.map(\.key)).count == 2)
print("PASS merge case-variant & mixed-unit collisions")

// mergeLiftNamesIfNeeded with mixed units must keep unique entry keys & survive backup round-trip
let migSuite = "MigrationTests-" + UUID().uuidString
let migDefaults = UserDefaults(suiteName: migSuite)!
defer { migDefaults.removePersistentDomain(forName: migSuite) }
let migStore = WorkoutStore(defaults: migDefaults)
let bpShort = migStore.addLibraryExercise(named: "жл", muscleGroup: "Грудь")!
let bpFull = migStore.addLibraryExercise(named: "жим лежа", muscleGroup: "Грудь")!
migStore.saveSessions([
    WorkoutSession(
        id: "bp-mixed",
        date: "2025-03-01",
        dayId: "free",
        dayTitle: "Тренировка",
        note: "",
        entries: [
            WorkoutEntry(key: bpShort.id, name: "жл", sets: [WorkoutSet(weight: 80, reps: 5)], note: "", unit: WeightUnit.kg, muscleGroup: "Грудь"),
            WorkoutEntry(key: bpFull.id, name: "жим лежа", sets: [WorkoutSet(weight: 185, reps: 5)], note: "", unit: WeightUnit.lb, muscleGroup: "Грудь")
        ]
    )
])
migStore.mergeLiftNamesIfNeeded()
let migEntries = migStore.loadSessions()[0].entries
precondition(migEntries.count == 2 && Set(migEntries.map(\.key)).count == 2)
let migExport = try migStore.exportBackup()
try migStore.importBackup(migExport, mode: .replace)
print("PASS mergeLiftNamesIfNeeded mixed-unit safety")

// Duplicate rename guard
let secondEx = migStore.addLibraryExercise(named: "разводка", muscleGroup: "Грудь")!
precondition(!migStore.renameLibraryExercise(id: secondEx.id, to: "Жим лежа", muscleGroup: "Грудь"))
precondition(migStore.renameLibraryExercise(id: secondEx.id, to: "разводка гантелей", muscleGroup: "Грудь"))
print("PASS renameLibraryExercise duplicate guard")

// Muscle group rename & delete propagation
let g1 = migStore.addMuscleGroup("Ноги")!
let g2 = migStore.addMuscleGroup("Руки")!
let legEx = migStore.addLibraryExercise(named: "присед", muscleGroup: g1)!
migStore.saveFreeSessionDraft(WorkoutSession(
    id: "g-draft",
    date: "2025-03-02",
    dayId: "free",
    dayTitle: "Тренировка",
    note: "",
    entries: [WorkoutEntry(key: legEx.id, name: legEx.name, sets: [WorkoutSet(weight: 100, reps: 5)], note: "", unit: WeightUnit.kg, muscleGroup: g1)]
))
precondition(!migStore.renameMuscleGroup(from: g1, to: g2))
precondition(migStore.renameMuscleGroup(from: g1, to: "Квадрицепс"))
precondition(migStore.loadMuscleGroups().contains("Квадрицепс") && !migStore.loadMuscleGroups().contains(g1))
precondition(migStore.loadLibrary().first { $0.id == legEx.id }?.muscleGroup == "Квадрицепс")
precondition(migStore.loadFreeSessionDraft()?.entries.first?.muscleGroup == "Квадрицепс")
precondition(migStore.hasActiveDraft())
migStore.deleteMuscleGroup("Квадрицепс")
precondition(!migStore.loadMuscleGroups().contains("Квадрицепс"))
precondition(migStore.loadLibrary().first { $0.id == legEx.id }?.muscleGroup == nil)
print("PASS muscle group rename & delete")
