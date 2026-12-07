#if canImport(AppIntents) && canImport(ActivityKit) && !os(watchOS)
import ActivityKit
import AppIntents
import Foundation
import UserNotifications

@available(iOS 17.0, *)
enum RestTimerNotificationHelper {
    static let alertIds = ["rest_timer_1", "rest_timer_2", "rest_timer_3"]

    static func cancelBurst() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: alertIds)
        center.removeDeliveredNotifications(withIdentifiers: alertIds)
    }

    static func scheduleBurst(after seconds: TimeInterval, exerciseName: String, nextSetNumber: Int) {
        let baseDelay = max(1.0, seconds)
        let offsets: [TimeInterval] = [0.0, 3.0, 6.0]

        Task {
            let center = UNUserNotificationCenter.current()
            var settings = await center.notificationSettings()
            if settings.authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
                settings = await center.notificationSettings()
            }
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                return
            }

            center.removePendingNotificationRequests(withIdentifiers: alertIds)
            center.removeDeliveredNotifications(withIdentifiers: alertIds)

            for (index, offset) in offsets.enumerated() {
                let content = UNMutableNotificationContent()
                content.title = index == 0 ? "Rest Complete" : "Set \(nextSetNumber) Ready (\(index + 1)/3)"
                content.body = "\(exerciseName) · Start set \(nextSetNumber)"
                content.sound = .default
                content.interruptionLevel = .active
                content.relevanceScore = 1.0

                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: baseDelay + offset,
                    repeats: false
                )
                let request = UNNotificationRequest(
                    identifier: alertIds[index],
                    content: content,
                    trigger: trigger
                )
                try? await center.add(request)
            }
        }
    }

    static func scheduleTestLockScreenAlert(in seconds: TimeInterval = 5) {
        scheduleBurst(after: seconds, exerciseName: "Test Rest Alert", nextSetNumber: 2)
    }
}

@available(iOS 17.0, *)
struct LogSetFromLiveActivityIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Log Next Set"

    init() {}

    func perform() async throws -> some IntentResult {
        let restDuration = max(1, WorkoutStore.shared.loadRestSeconds())
        let activeState = Activity<RestTimerAttributes>.activities.first?.content.state
        let existingDraft = WorkoutStore.shared.loadActiveDraft()

        let exerciseId = activeState?.exerciseId ?? existingDraft?.currentExerciseId ?? ""
        let exerciseName = activeState?.exerciseName ?? existingDraft?.currentExerciseName ?? "Exercise"
        let weight = activeState?.weight ?? existingDraft?.currentWeight ?? 20
        let reps = activeState?.reps ?? existingDraft?.currentReps ?? 8
        let unit = activeState?.unit ?? existingDraft?.currentUnit ?? "kg"
        let targetSets = activeState?.targetSets ?? existingDraft?.currentTargetSets ?? 3
        let dayId = activeState?.dayId ?? existingDraft?.dayId ?? ""

        var draft = WorkoutStore.shared.logSetInActiveDraft(
            exerciseId: exerciseId,
            exerciseName: exerciseName,
            weight: weight,
            reps: reps,
            unit: unit,
            targetSets: targetSets,
            dayId: dayId
        )

        let now = Date()
        let newEndDate = now.addingTimeInterval(TimeInterval(restDuration))
        draft.timerEndDate = newEndDate
        draft.timerDuration = restDuration
        draft.updatedAt = now
        WorkoutStore.shared.saveActiveDraft(draft)

        let setsLogged = draft.entries.first(where: { $0.key == exerciseId })?.sets.count ?? ((activeState?.setsLogged ?? 0) + 1)
        RestTimerNotificationHelper.scheduleBurst(
            after: TimeInterval(restDuration),
            exerciseName: exerciseName,
            nextSetNumber: setsLogged + 1
        )

        for activity in Activity<RestTimerAttributes>.activities {
            var state = activity.content.state
            state.startDate = now
            state.endDate = newEndDate
            state.totalDuration = restDuration
            state.setsLogged = setsLogged
            state.isPaused = false
            await activity.update(
                ActivityContent(state: state, staleDate: newEndDate.addingTimeInterval(300))
            )
        }

        return .result()
    }
}

@available(iOS 17.0, *)
struct AdjustRestTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Adjust Rest Timer"

    @Parameter(title: "Delta Seconds")
    var deltaSeconds: Int

    init() {
        self.deltaSeconds = 15
    }

    init(deltaSeconds: Int) {
        self.deltaSeconds = deltaSeconds
    }

    func perform() async throws -> some IntentResult {
        let now = Date()
        var draft = WorkoutStore.shared.loadActiveDraft()
        let activeState = Activity<RestTimerAttributes>.activities.first?.content.state
        let baseDate = max(now, draft?.timerEndDate ?? activeState?.endDate ?? now)
        let newEndDate = max(now.addingTimeInterval(5), baseDate.addingTimeInterval(TimeInterval(deltaSeconds)))

        if var currentDraft = draft {
            currentDraft.timerEndDate = newEndDate
            currentDraft.updatedAt = now
            WorkoutStore.shared.saveActiveDraft(currentDraft)
            draft = currentDraft
        }

        let exerciseName = draft?.currentExerciseName ?? activeState?.exerciseName ?? "Workout"
        let exerciseId = draft?.currentExerciseId ?? activeState?.exerciseId ?? ""
        let setsLogged = draft?.entries.first(where: { $0.key == exerciseId })?.sets.count
            ?? activeState?.setsLogged
            ?? 0

        RestTimerNotificationHelper.scheduleBurst(
            after: max(1.0, newEndDate.timeIntervalSinceNow),
            exerciseName: exerciseName,
            nextSetNumber: setsLogged + 1
        )

        for activity in Activity<RestTimerAttributes>.activities {
            var state = activity.content.state
            state.startDate = min(state.startDate, now)
            state.endDate = newEndDate
            state.totalDuration = max(state.totalDuration, Int(ceil(newEndDate.timeIntervalSinceNow)))
            state.isPaused = false
            await activity.update(
                ActivityContent(state: state, staleDate: newEndDate.addingTimeInterval(300))
            )
        }

        return .result()
    }
}

@available(iOS 17.0, *)
struct StopRestTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop Rest Timer"

    init() {}

    func perform() async throws -> some IntentResult {
        if var draft = WorkoutStore.shared.loadActiveDraft() {
            draft.timerEndDate = nil
            draft.updatedAt = Date()
            WorkoutStore.shared.saveActiveDraft(draft)
        }

        RestTimerNotificationHelper.cancelBurst()

        for activity in Activity<RestTimerAttributes>.activities {
            await activity.end(activity.content, dismissalPolicy: .immediate)
        }

        return .result()
    }
}
#endif
