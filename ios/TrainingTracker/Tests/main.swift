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

// ThemePalette persistence including monochrome
precondition(ThemePalette.monochrome.isMonochrome)
precondition(ThemePalette.monochrome.title == "Монохром")
migStore.savePalette(.monochrome)
precondition(migStore.loadPalette() == .monochrome)
print("PASS monochrome palette persistence")

// Weekly workout plans
precondition(Weekday.allCases == [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday])
precondition(Weekday.monday.shortTitle == "Пн" && Weekday.sunday.shortTitle == "Вс")
var emptyPlan = WorkoutPlan.empty(name: "Силовая неделя", id: "plan-1")
precondition(emptyPlan.days.count == 7)
precondition(emptyPlan.days.map(\.weekday) == Weekday.allCases)
precondition(emptyPlan.activeDaysCount == 0 && emptyPlan.totalExercisesCount == 0)

let planSuite = "PlanTests-" + UUID().uuidString
let planDefaults = UserDefaults(suiteName: planSuite)!
defer { planDefaults.removePersistentDomain(forName: planSuite) }
let planStore = WorkoutStore(defaults: planDefaults)
let pGroup = planStore.addMuscleGroup("Грудь")!
let pEx = planStore.addLibraryExercise(named: "Жим", muscleGroup: pGroup)!
let pEntry = WorkoutEntry(key: pEx.id, name: pEx.name, sets: [WorkoutSet(weight: 80, reps: 8, partialReps: 1, rir: 1)], note: "пауза", unit: WeightUnit.kg, muscleGroup: pGroup)
emptyPlan.days[0].title = "Верх тела"
emptyPlan.days[0].note = "разминка 10 мин"
emptyPlan.days[0].entries = [pEntry]
emptyPlan.days[2].entries = [pEntry]
planStore.upsertPlan(emptyPlan)
precondition(planStore.loadPlans().count == 1)
precondition(planStore.loadPlans()[0].activeDaysCount == 2)
precondition(planStore.loadPlans()[0].totalExercisesCount == 2)
precondition(planStore.loadPlans()[0].day(for: .monday).title == "Верх тела")

var renamedPlan = emptyPlan
renamedPlan.name = "Базовая неделя"
planStore.upsertPlan(renamedPlan)
precondition(planStore.loadPlans().count == 1 && planStore.loadPlans()[0].name == "Базовая неделя")

// Propagation of exercise and muscle group renames into plans
precondition(planStore.renameLibraryExercise(id: pEx.id, to: "Жим лёжа", muscleGroup: pGroup))
precondition(planStore.loadPlans()[0].day(for: .monday).entries[0].name == "Жим лёжа")
precondition(planStore.loadPlans()[0].day(for: .wednesday).entries[0].name == "Жим лёжа")
precondition(planStore.renameMuscleGroup(from: pGroup, to: "Грудные"))
precondition(planStore.loadPlans()[0].day(for: .monday).entries[0].muscleGroup == "Грудные")
precondition(planStore.loadPlans()[0].day(for: .wednesday).entries[0].muscleGroup == "Грудные")
print("PASS plans CRUD & rename propagation")

// Backup v1 with plans: export, replace, merge & library ID remapping
let planBackupData = try planStore.exportBackup()
let planBackupJson = try JSONSerialization.jsonObject(with: planBackupData) as! [String: Any]
precondition((planBackupJson["plans"] as? [[String: Any]])?.count == 1)
let altSuite = "PlanBackupAlt-" + UUID().uuidString
let altDefaults = UserDefaults(suiteName: altSuite)!
defer { altDefaults.removePersistentDomain(forName: altSuite) }
let altStore = WorkoutStore(defaults: altDefaults)
try altStore.importBackup(planBackupData, mode: .replace)
precondition(altStore.loadPlans() == planStore.loadPlans())
let roundTrippedPlanBackup = try altStore.exportBackup()
precondition(roundTrippedPlanBackup == planBackupData)

// Merge preserves existing plan with matching ID and remaps library IDs for new incoming plan
var existingPlan = planStore.loadPlans()[0]
existingPlan.name = "Локальная версия"
altStore.upsertPlan(existingPlan)
let incomingPlanFixture = Data(#"""
{
  "version": 1,
  "sessions": [],
  "library": [
    {"id": "inc-lib-1", "name": "жим лёжа", "muscleGroup": "грудные"}
  ],
  "locations": [],
  "muscleGroups": ["грудные"],
  "plans": [
    {
      "id": "plan-1",
      "name": "Перезаписать нельзя",
      "days": []
    },
    {
      "id": "plan-2",
      "name": "Второй план",
      "days": [
        {
          "weekday": 5,
          "title": "Пятница",
          "entries": [
            {"key": "inc-lib-1", "name": "жим лёжа", "muscleGroup": "грудные", "unit": "кг", "sets": [{"weight": 60, "reps": 10}]}
          ]
        }
      ]
    }
  ]
}
"""#.utf8)
try altStore.importBackup(incomingPlanFixture, mode: .merge)
let mergedPlans = altStore.loadPlans()
precondition(mergedPlans.count == 2)
precondition(mergedPlans.first { $0.id == "plan-1" }?.name == "Локальная версия")
let plan2Fri = mergedPlans.first { $0.id == "plan-2" }!.day(for: .friday)
precondition(plan2Fri.entries[0].key == pEx.id)
precondition(plan2Fri.entries[0].muscleGroup == "Грудные")
print("PASS plans backup round-trip & merge")

// Legacy v1 backup without "plans" key imports cleanly
let legacyNoPlans = Data(#"{"version":1,"sessions":[],"library":[],"locations":[],"muscleGroups":[]}"#.utf8)
try altStore.importBackup(legacyNoPlans, mode: .merge)
precondition(altStore.loadPlans().count == 2)
try altStore.importBackup(legacyNoPlans, mode: .replace)
precondition(altStore.loadPlans().isEmpty)
print("PASS legacy v1 backup without plans")

// Backup validation rejects invalid plans
func rejectsPlan(_ payload: String) throws {
    let d = Data(payload.utf8)
    for mode in [WorkoutStore.ImportMode.replace, .merge] {
        do {
            try planStore.importBackup(d, mode: mode)
            print("FAIL accepted invalid plan backup: \(payload)")
            exit(1)
        } catch {
            // expected
        }
    }
}
try rejectsPlan(#"{"version":1,"sessions":[],"library":[],"locations":[],"muscleGroups":[],"plans":[{"id":"p1","name":"   ","days":[]}]}"#)
try rejectsPlan(#"{"version":1,"sessions":[],"library":[],"locations":[],"muscleGroups":[],"plans":[{"id":"p1","name":"A","days":[]},{"id":"p1","name":"B","days":[]}]}"#)
try rejectsPlan(#"{"version":1,"sessions":[],"library":[],"locations":[],"muscleGroups":[],"plans":[{"id":"p1","name":"A","days":[{"weekday":1,"entries":[]},{"weekday":1,"entries":[]}]}]}"#)
try rejectsPlan(#"{"version":1,"sessions":[],"library":[],"locations":[],"muscleGroups":[],"plans":[{"id":"p1","name":"A","days":[{"weekday":1,"entries":[{"key":"e","name":"x","unit":"lbs","sets":[{"weight":10,"reps":5}]}]}]}]}"#)
try rejectsPlan(#"{"version":1,"sessions":[],"library":[],"locations":[],"muscleGroups":[],"plans":[{"id":"p1","name":"A","days":[{"weekday":1,"entries":[{"key":"e","name":"x","unit":"кг","sets":[{"weight":-5,"reps":5}]}]}]}]}"#)
print("PASS invalid plan backup rejection")

// deletePlan
planStore.deletePlan(id: "plan-1")
precondition(planStore.loadPlans().isEmpty)
print("PASS deletePlan")

// LibraryExercise note persistence, rename isolation, legacy decode, backup round-trip & merge
let noteSuite = "LibraryNoteTests-" + UUID().uuidString
let noteDefaults = UserDefaults(suiteName: noteSuite)!
defer { noteDefaults.removePersistentDomain(forName: noteSuite) }
let noteStore = WorkoutStore(defaults: noteDefaults)
let noteGroup = noteStore.addMuscleGroup("Плечи")!
let notedEx = noteStore.addLibraryExercise(named: "Махи", muscleGroup: noteGroup, note: "  локти чуть согнуты  ")!
precondition(notedEx.note == "локти чуть согнуты")
precondition(noteStore.loadLibrary().first { $0.id == notedEx.id }?.note == "локти чуть согнуты")

// Session/plan entry notes must not be overwritten when updating library note
var notePlan = WorkoutPlan.empty(name: "Плечи", id: "note-plan")
notePlan.days[0].entries = [
    WorkoutEntry(key: notedEx.id, name: notedEx.name, sets: [], note: "заметка плана", unit: WeightUnit.kg, muscleGroup: noteGroup),
    WorkoutEntry(key: "opt-ex", name: "Жим стоя", sets: [WorkoutSet(weight: 0, reps: 0)], note: "", unit: WeightUnit.kg, muscleGroup: noteGroup)
]
noteStore.upsertPlan(notePlan)
precondition(noteStore.renameLibraryExercise(id: notedEx.id, to: "Махи в стороны", muscleGroup: noteGroup, note: "  без рывков  "))
precondition(noteStore.loadLibrary().first { $0.id == notedEx.id }?.note == "без рывков")
precondition(noteStore.loadPlans()[0].day(for: .monday).entries[0].note == "заметка плана")

// Backup round-trip preserves library note and optional 0-set / 0-rep plan entries
let noteBackup = try noteStore.exportBackup()
let noteAltSuite = "LibraryNoteAlt-" + UUID().uuidString
let noteAltDefaults = UserDefaults(suiteName: noteAltSuite)!
defer { noteAltDefaults.removePersistentDomain(forName: noteAltSuite) }
let noteAltStore = WorkoutStore(defaults: noteAltDefaults)
try noteAltStore.importBackup(noteBackup, mode: .replace)
precondition(noteAltStore.loadLibrary().first { $0.id == notedEx.id }?.note == "без рывков")
precondition(noteAltStore.loadPlans()[0].day(for: .monday).entries[0].sets.isEmpty)
precondition(noteAltStore.loadPlans()[0].day(for: .monday).entries[1].sets[0].weight == 0)
precondition(noteAltStore.loadPlans()[0].day(for: .monday).entries[1].sets[0].reps == 0)
let noteRoundTrip = try noteAltStore.exportBackup()
precondition(noteRoundTrip == noteBackup)

// Legacy library JSON without "note" decodes note as ""
let legacyLibBackup = Data(#"{"version":1,"sessions":[],"library":[{"id":"leg-1","name":"Махи в стороны","muscleGroup":"Плечи"}],"locations":[],"muscleGroups":["Плечи"]}"#.utf8)
let legacySuite = "LibraryLegacy-" + UUID().uuidString
let legacyDefaults = UserDefaults(suiteName: legacySuite)!
defer { legacyDefaults.removePersistentDomain(forName: legacySuite) }
let legacyStore = WorkoutStore(defaults: legacyDefaults)
try legacyStore.importBackup(legacyLibBackup, mode: .replace)
precondition(legacyStore.loadLibrary()[0].note == "")

// Merge fills empty local note from incoming match
try legacyStore.importBackup(noteBackup, mode: .merge)
precondition(legacyStore.loadLibrary().first { $0.name == "Махи в стороны" }?.note == "без рывков")

// Merge preserves non-empty local note over incoming note
precondition(legacyStore.renameLibraryExercise(id: "leg-1", to: "Махи в стороны", muscleGroup: "Плечи", note: "локальная заметка"))
try legacyStore.importBackup(noteBackup, mode: .merge)
precondition(legacyStore.loadLibrary().first { $0.id == "leg-1" }?.note == "локальная заметка")
print("PASS library exercise notes & optional plan entries")

// WorkoutSession planId/planWeekday persistence & lastUsedPlanId resolution
let pOne = WorkoutPlan.empty(name: "План 1", id: "p-one")
let pTwo = WorkoutPlan.empty(name: "План 2", id: "p-two")
precondition(WorkoutStore.lastUsedPlanId(from: [], availablePlans: []) == nil)
precondition(WorkoutStore.lastUsedPlanId(from: [], availablePlans: [pOne, pTwo]) == "p-one")

let sFree = WorkoutSession(id: "sf", date: "2025-04-03", dayId: "free", dayTitle: "Тренировка", note: "", entries: [row])
let sP1 = WorkoutSession(id: "sp1", date: "2025-04-01", dayId: "free", dayTitle: "Тренировка", note: "", entries: [row], planId: "p-one", planWeekday: .tuesday)
let sP2 = WorkoutSession(id: "sp2", date: "2025-04-02", dayId: "free", dayTitle: "Тренировка", note: "", entries: [row], planId: "p-two", planWeekday: .friday)
let sDeleted = WorkoutSession(id: "sd", date: "2025-04-04", dayId: "free", dayTitle: "Тренировка", note: "", entries: [row], planId: "deleted-plan", planWeekday: .monday)

precondition(WorkoutStore.lastUsedPlanId(from: [sP1], availablePlans: [pOne, pTwo]) == "p-one")
precondition(WorkoutStore.lastUsedPlanId(from: [sP1, sP2], availablePlans: [pOne, pTwo]) == "p-two")
precondition(WorkoutStore.lastUsedPlanId(from: [sP1, sFree], availablePlans: [pOne, pTwo]) == "p-one")
precondition(WorkoutStore.lastUsedPlanId(from: [sP2, sFree, sDeleted], availablePlans: [pOne, pTwo]) == "p-two")

let sessPlanSuite = "SessionPlanTests-" + UUID().uuidString
let sessPlanDefaults = UserDefaults(suiteName: sessPlanSuite)!
defer { sessPlanDefaults.removePersistentDomain(forName: sessPlanSuite) }
let sessPlanStore = WorkoutStore(defaults: sessPlanDefaults)
sessPlanStore.savePlans([pOne, pTwo])
sessPlanStore.saveSessions([sP1, sFree])
let sessPlanData = try sessPlanStore.exportBackup()
let sessPlanAltSuite = "SessionPlanAlt-" + UUID().uuidString
let sessPlanAltDefaults = UserDefaults(suiteName: sessPlanAltSuite)!
defer { sessPlanAltDefaults.removePersistentDomain(forName: sessPlanAltSuite) }
let sessPlanAltStore = WorkoutStore(defaults: sessPlanAltDefaults)
try sessPlanAltStore.importBackup(sessPlanData, mode: .replace)
let loadedSP1 = sessPlanAltStore.loadSessions().first { $0.id == "sp1" }!
precondition(loadedSP1.planId == "p-one" && loadedSP1.planWeekday == .tuesday)
let loadedSFree = sessPlanAltStore.loadSessions().first { $0.id == "sf" }!
precondition(loadedSFree.planId == nil && loadedSFree.planWeekday == nil)
let sessPlanRoundTrip = try sessPlanAltStore.exportBackup()
precondition(sessPlanRoundTrip == sessPlanData)
print("PASS session planId/planWeekday & lastUsedPlanId")

// WorkoutEntryHelpers grouping & drag reordering (including superset groups)
var eA = WorkoutEntry(key: "a", name: "A", sets: [], note: "")
var eB = WorkoutEntry(key: "b", name: "B", sets: [], note: "")
var eC = WorkoutEntry(key: "c", name: "C", sets: [], note: "")
eC.linkedToPrevious = true
var eD = WorkoutEntry(key: "d", name: "D", sets: [], note: "")
var reorderEntries = [eA, eB, eC, eD]
precondition(WorkoutEntryHelpers.groups(from: reorderEntries).map(\.id) == ["a", "b", "d"])
precondition(WorkoutEntryHelpers.groups(from: reorderEntries)[1].entries.map(\.key) == ["b", "c"])

// Move standalone A down past superset (B+C)
precondition(WorkoutEntryHelpers.moveGroup(draggedKey: "a", toTargetKey: "b", in: &reorderEntries))
precondition(reorderEntries.map(\.key) == ["b", "c", "a", "d"])
precondition(reorderEntries.map(\.linkedToPrevious) == [false, true, false, false])

// Move D up to top
precondition(WorkoutEntryHelpers.moveGroup(draggedKey: "d", toTargetKey: "b", in: &reorderEntries))
precondition(reorderEntries.map(\.key) == ["d", "b", "c", "a"])
precondition(reorderEntries.map(\.linkedToPrevious) == [false, false, true, false])

// Move superset (B+C) down to end
precondition(WorkoutEntryHelpers.moveGroup(draggedKey: "c", toTargetKey: "a", in: &reorderEntries))
precondition(reorderEntries.map(\.key) == ["d", "a", "b", "c"])
precondition(reorderEntries.map(\.linkedToPrevious) == [false, false, false, true])

// Invalid / no-op moves
precondition(!WorkoutEntryHelpers.moveGroup(draggedKey: "missing", toTargetKey: "a", in: &reorderEntries))
precondition(!WorkoutEntryHelpers.moveGroup(draggedKey: "a", toTargetKey: "a", in: &reorderEntries))
precondition(reorderEntries.map(\.key) == ["d", "a", "b", "c"])
print("PASS WorkoutEntryHelpers grouping & moveGroup")

// WorkoutEntryHelpers.applyEdits (multi-exercise group edit, unlink, remove head/middle, append)
var editedB = WorkoutEntry(key: "b", name: "B2", sets: [WorkoutSet(weight: 50, reps: 10)], note: "nb", unit: WeightUnit.lb)
var editedC = WorkoutEntry(key: "c", name: "C2", sets: [WorkoutSet(weight: 20, reps: 12)], note: "nc", unit: WeightUnit.kg)
editedC.linkedToPrevious = true
WorkoutEntryHelpers.applyEdits(saved: [editedB, editedC], to: &reorderEntries)
precondition(reorderEntries[2].name == "B2" && reorderEntries[2].unit == WeightUnit.lb && reorderEntries[2].note == "nb")
precondition(reorderEntries[3].name == "C2" && reorderEntries[3].linkedToPrevious)

// Unlink second exercise splits group into two standalone groups
editedC.linkedToPrevious = false
WorkoutEntryHelpers.applyEdits(saved: [editedB, editedC], to: &reorderEntries)
precondition(WorkoutEntryHelpers.groups(from: reorderEntries).map(\.id) == ["d", "a", "b", "c"])

// Re-link and remove head of 2-exercise group clears linkedToPrevious on next entry (editor clears head link on removal)
editedC.linkedToPrevious = true
WorkoutEntryHelpers.applyEdits(saved: [editedC], to: &reorderEntries)
precondition(WorkoutEntryHelpers.groups(from: reorderEntries).count == 3)
var unlinkedC = editedC
unlinkedC.linkedToPrevious = false
WorkoutEntryHelpers.applyEdits(saved: [unlinkedC], removedKeys: ["b"], to: &reorderEntries)
precondition(reorderEntries.map(\.key) == ["d", "a", "c"])
precondition(!reorderEntries[2].linkedToPrevious)

// Remove middle exercise of 3-exercise linked group keeps remaining 2 linked
var g1e = WorkoutEntry(key: "g1", name: "G1", sets: [], note: "")
var g2e = WorkoutEntry(key: "g2", name: "G2", sets: [], note: "")
g2e.linkedToPrevious = true
var g3e = WorkoutEntry(key: "g3", name: "G3", sets: [], note: "")
g3e.linkedToPrevious = true
var triple = [g1e, g2e, g3e]
WorkoutEntryHelpers.applyEdits(saved: [g1e, g3e], removedKeys: ["g2"], to: &triple)
precondition(triple.map(\.key) == ["g1", "g3"])
precondition(triple.map(\.linkedToPrevious) == [false, true])

// Append new entry
let freshE = WorkoutEntry(key: "new-1", name: "New", sets: [], note: "")
WorkoutEntryHelpers.applyEdits(saved: [freshE], to: &triple)
precondition(triple.map(\.key) == ["g1", "g3", "new-1"])
precondition(!triple[0].linkedToPrevious)
print("PASS WorkoutEntryHelpers.applyEdits")

// WorkoutDate.daysSince returns nil for future dates
precondition(WorkoutDate.daysSince("2099-01-01") == nil)
precondition(WorkoutDate.daysSince(WorkoutDate.isoString()) == 0)
if let past = WorkoutDate.parseISO("2025-01-01"), let ref = WorkoutDate.parseISO("2025-01-04") {
    _ = past
    precondition(WorkoutDate.daysSince("2025-01-01", relativeTo: ref) == 3)
    precondition(WorkoutDate.daysSince("2025-01-05", relativeTo: ref) == nil)
}
print("PASS WorkoutDate.daysSince future handling")

// applyEdits removes head FIRST so surviving entry can link to preceding exercise, and supports superset reorder
var xEntry = WorkoutEntry(key: "x", name: "X", sets: [], note: "")
var aEntry = WorkoutEntry(key: "a", name: "A", sets: [], note: "")
var bEntry = WorkoutEntry(key: "b", name: "B", sets: [], note: "")
bEntry.linkedToPrevious = true
var yEntry = WorkoutEntry(key: "y", name: "Y", sets: [], note: "")
var removeFirstList = [xEntry, aEntry, bEntry]
WorkoutEntryHelpers.applyEdits(saved: [bEntry], removedKeys: ["a"], to: &removeFirstList)
precondition(removeFirstList.map(\.key) == ["x", "b"])
precondition(removeFirstList[1].linkedToPrevious)

var reorderSuperset = [xEntry, aEntry, bEntry, yEntry]
var bFirst = bEntry
bFirst.linkedToPrevious = false
var aSecond = aEntry
aSecond.linkedToPrevious = true
WorkoutEntryHelpers.applyEdits(saved: [bFirst, aSecond], to: &reorderSuperset)
precondition(reorderSuperset.map(\.key) == ["x", "b", "a", "y"])
precondition(reorderSuperset.map(\.linkedToPrevious) == [false, false, true, false])
print("PASS applyEdits remove-then-save & superset reorder")

// Case-insensitive muscle group duplicate detection in library
let ciSuite = "CILibTests-" + UUID().uuidString
let ciDefaults = UserDefaults(suiteName: ciSuite)!
defer { ciDefaults.removePersistentDomain(forName: ciSuite) }
let ciStore = WorkoutStore(defaults: ciDefaults)
_ = ciStore.addLibraryExercise(named: "Тяга блока", muscleGroup: "Спина", note: "оригинал")
precondition(ciStore.hasLibraryExercise(named: "тяга блока", muscleGroup: "спина"))
precondition(!ciStore.hasLibraryExercise(named: "тяга блока", muscleGroup: "грудь"))
print("PASS case-insensitive hasLibraryExercise")

// Backup merge clears linkedToPrevious after merged/skipped unlinked duplicate
let linkDupFixture = Data(#"""
{
  "version": 1,
  "sessions": [
    {
      "id": "link-dup",
      "date": "2025-05-01",
      "entries": [
        {"key": "l1", "name": "жим", "muscleGroup": "Грудь", "unit": "кг", "sets": [{"weight": 60, "reps": 8}]},
        {"key": "l2", "name": "ЖИМ", "muscleGroup": "грудь", "unit": "кг", "sets": [{"weight": 65, "reps": 6}], "linkedToPrevious": false},
        {"key": "l3", "name": "разводка", "muscleGroup": "Грудь", "unit": "кг", "sets": [{"weight": 12, "reps": 12}], "linkedToPrevious": true}
      ]
    }
  ],
  "library": [
    {"id": "l1", "name": "жим", "muscleGroup": "Грудь"},
    {"id": "l2", "name": "ЖИМ", "muscleGroup": "грудь"},
    {"id": "l3", "name": "разводка", "muscleGroup": "Грудь"}
  ],
  "locations": [],
  "muscleGroups": ["Грудь"]
}
"""#.utf8)
try ciStore.importBackup(linkDupFixture, mode: .merge)
let mergedLinkSession = ciStore.loadSessions().first { $0.id == "link-dup" }!
precondition(mergedLinkSession.entries.count == 2)
precondition(!mergedLinkSession.entries[1].linkedToPrevious)
print("PASS merge clears linkedToPrevious after dropped duplicate")

// Empty zombie draft ignored by isMeaningfulDraft/loadActiveDraft/hasActiveDraft and replaced during merge
let draftSuite = "ZombieDraftTests-" + UUID().uuidString
let draftDefaults = UserDefaults(suiteName: draftSuite)!
defer { draftDefaults.removePersistentDomain(forName: draftSuite) }
let draftStore = WorkoutStore(defaults: draftDefaults)
let emptyDraft = WorkoutSession(id: "empty-draft", date: "2025-01-01", dayId: "free", dayTitle: "Тренировка", note: "   ", entries: [])
precondition(!emptyDraft.isMeaningfulDraft)
draftStore.saveFreeSessionDraft(emptyDraft)
precondition(!draftStore.hasActiveDraft())
precondition(draftStore.loadActiveDraft() == nil)
let incomingDraftFixture = Data(#"""
{
  "version": 1,
  "sessions": [],
  "library": [{"id": "d-ex", "name": "Жим", "muscleGroup": "Грудь"}],
  "locations": [],
  "muscleGroups": ["Грудь"],
  "draft": {
    "id": "real-draft",
    "date": "2025-06-01",
    "dayId": "free",
    "dayTitle": "Тренировка",
    "note": "",
    "entries": [{"key": "d-ex", "name": "Жим", "muscleGroup": "Грудь", "unit": "кг", "sets": [{"weight": 70, "reps": 8}]}]
  }
}
"""#.utf8)
try draftStore.importBackup(incomingDraftFixture, mode: .merge)
precondition(draftStore.hasActiveDraft())
precondition(draftStore.loadActiveDraft()?.id == "real-draft")
print("PASS empty zombie draft ignored and replaced on merge")

// Backup merge handles key collision between remapped library entry and non-library entry (both orderings)
let nonLibSuite = "NonLibMergeTests-" + UUID().uuidString
let nonLibDefaults = UserDefaults(suiteName: nonLibSuite)!
defer { nonLibDefaults.removePersistentDomain(forName: nonLibSuite) }
let nonLibStore = WorkoutStore(defaults: nonLibDefaults)
_ = nonLibStore.addMuscleGroup("Грудь")
let localPress = LibraryExercise(id: "K", name: "Жим", muscleGroup: "Грудь")
nonLibStore.saveLibrary([localPress])
let nonLibFixture = Data(#"""
{
  "version": 1,
  "sessions": [
    {
      "id": "nl-order-1",
      "date": "2025-06-02",
      "entries": [
        {"key": "inc-press", "name": "жим", "muscleGroup": "Грудь", "unit": "кг", "sets": [{"weight": 80, "reps": 5}]},
        {"key": "K", "name": "Старое упражнение", "muscleGroup": "Грудь", "unit": "кг", "sets": [{"weight": 40, "reps": 10}]}
      ]
    },
    {
      "id": "nl-order-2",
      "date": "2025-06-03",
      "entries": [
        {"key": "K", "name": "Старое упражнение", "muscleGroup": "Грудь", "unit": "кг", "sets": [{"weight": 40, "reps": 10}]},
        {"key": "inc-press", "name": "жим", "muscleGroup": "Грудь", "unit": "кг", "sets": [{"weight": 80, "reps": 5}]}
      ]
    }
  ],
  "library": [
    {"id": "inc-press", "name": "жим", "muscleGroup": "Грудь"}
  ],
  "locations": [],
  "muscleGroups": ["Грудь"]
}
"""#.utf8)
try nonLibStore.importBackup(nonLibFixture, mode: .merge)
let nl1 = nonLibStore.loadSessions().first { $0.id == "nl-order-1" }!
let nl2 = nonLibStore.loadSessions().first { $0.id == "nl-order-2" }!
precondition(nl1.entries.count == 2 && Set(nl1.entries.map(\.key)).count == 2)
precondition(nl2.entries.count == 2 && Set(nl2.entries.map(\.key)).count == 2)
let nonLibRoundTrip = try nonLibStore.exportBackup()
try nonLibStore.importBackup(nonLibRoundTrip, mode: .replace)
print("PASS merge key collision with non-library entry")

// deleteMuscleGroup disambiguates library exercises instead of creating uneditable duplicates
let delGrpSuite = "DelGrpTests-" + UUID().uuidString
let delGrpDefaults = UserDefaults(suiteName: delGrpSuite)!
defer { delGrpDefaults.removePersistentDomain(forName: delGrpSuite) }
let delGrpStore = WorkoutStore(defaults: delGrpDefaults)
_ = delGrpStore.addMuscleGroup("Грудь")
let ungroupedPress = delGrpStore.addLibraryExercise(named: "Жим", muscleGroup: nil)!
let chestPress = delGrpStore.addLibraryExercise(named: "Жим", muscleGroup: "Грудь")!
delGrpStore.deleteMuscleGroup("Грудь")
let afterDelLib = delGrpStore.loadLibrary()
let ex1 = afterDelLib.first { $0.id == ungroupedPress.id }!
let ex2 = afterDelLib.first { $0.id == chestPress.id }!
precondition(ex1.muscleGroup == nil && ex2.muscleGroup == nil)
precondition(ex1.name.compare(ex2.name, options: .caseInsensitive) != .orderedSame)
precondition(delGrpStore.renameLibraryExercise(id: ex1.id, to: ex1.name, muscleGroup: nil, note: "правка 1"))
precondition(delGrpStore.renameLibraryExercise(id: ex2.id, to: ex2.name, muscleGroup: nil, note: "правка 2"))
print("PASS deleteMuscleGroup disambiguates duplicate names")
