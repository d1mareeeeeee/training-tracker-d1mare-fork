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
