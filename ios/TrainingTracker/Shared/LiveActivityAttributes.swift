#if canImport(ActivityKit) && !os(watchOS)
import ActivityKit
import Foundation

@available(iOS 17.0, *)
struct RestTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var startDate: Date
        var endDate: Date
        var totalDuration: Int
        var exerciseId: String
        var exerciseName: String
        var weight: Double
        var unit: String
        var reps: Int
        var setsLogged: Int
        var targetSets: Int
        var dayId: String
        var isPaused: Bool
    }

    var dayTitle: String
}
#endif
