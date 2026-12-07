import Foundation
import SwiftUI
import Combine
import CoreHaptics
import UserNotifications
import ActivityKit
import UIKit

private final class RestNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        if #available(iOS 17.0, *) {
            RestTimerNotificationHelper.cancelBurst()
        }
    }
}

@MainActor
final class RestTimerManager: ObservableObject {
    static let shared = RestTimerManager()

    @Published var endDate: Date?
    @Published var totalDuration: Int = 90
    @Published var remainingSeconds: Int = 90
    @Published var isRunning: Bool = false
    @Published var notificationAuthStatus: UNAuthorizationStatus = .notDetermined

    private var tickCancellable: AnyCancellable?
    private var hapticEngine: CHHapticEngine?
    private let notificationDelegate = RestNotificationDelegate()

    private var currentDayId: String = ""
    private var currentDayTitle: String = ""
    private var currentExerciseId: String = ""
    private var currentExerciseName: String = ""
    private var currentWeight: Double = 0
    private var currentUnit: String = "kg"
    private var currentReps: Int = 0
    private var currentSetsLogged: Int = 0
    private var currentTargetSets: Int = 0

    init() {
        UNUserNotificationCenter.current().delegate = notificationDelegate

        let savedRest = max(1, WorkoutStore.shared.loadRestSeconds())
        self.totalDuration = savedRest
        self.remainingSeconds = savedRest

        if let draft = WorkoutStore.shared.loadActiveDraft() {
            syncMetadata(from: draft)
            if let draftEnd = draft.timerEndDate, draftEnd > Date() {
                if draft.timerDuration > 0 {
                    self.totalDuration = draft.timerDuration
                }
                self.endDate = draftEnd
                self.remainingSeconds = max(0, Int(ceil(draftEnd.timeIntervalSinceNow)))
                self.isRunning = true
                startTickTimer()
            }
        }

        refreshNotificationStatus()
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshNotificationStatus()
            }
        }
    }

    func requestNotificationPermissionIfNeeded() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.notificationAuthStatus = settings.authorizationStatus
                if settings.authorizationStatus == .notDetermined {
                    self.requestNotificationPermission()
                }
            }
        }
    }

    func start(
        duration: Int,
        dayId: String,
        dayTitle: String,
        exerciseId: String,
        exerciseName: String,
        weight: Double,
        unit: String,
        reps: Int,
        setsLogged: Int,
        targetSets: Int,
        scheduleAlerts: Bool = true
    ) {
        let now = Date()
        let clampedDuration = max(1, duration)
        let targetEnd = now.addingTimeInterval(TimeInterval(clampedDuration))

        totalDuration = clampedDuration
        endDate = targetEnd
        remainingSeconds = clampedDuration
        isRunning = true
        startTickTimer()

        currentDayId = dayId
        currentDayTitle = dayTitle
        currentExerciseId = exerciseId
        currentExerciseName = exerciseName
        currentWeight = weight
        currentUnit = unit
        currentReps = reps
        currentSetsLogged = setsLogged
        currentTargetSets = targetSets

        var draft = WorkoutStore.shared.loadActiveDraft() ?? ActiveDraftState(
            dayId: dayId,
            entries: [],
            currentExerciseId: exerciseId,
            currentExerciseName: exerciseName,
            currentWeight: weight,
            currentReps: reps,
            currentUnit: unit,
            currentTargetSets: targetSets,
            timerEndDate: targetEnd,
            timerDuration: clampedDuration,
            updatedAt: now
        )
        draft.dayId = dayId
        draft.currentExerciseId = exerciseId
        draft.currentExerciseName = exerciseName
        draft.currentWeight = weight
        draft.currentReps = reps
        draft.currentUnit = unit
        draft.currentTargetSets = targetSets
        draft.timerEndDate = targetEnd
        draft.timerDuration = clampedDuration
        draft.updatedAt = now
        WorkoutStore.shared.saveActiveDraft(draft)

        if scheduleAlerts {
            requestNotificationPermissionIfNeeded()
            RestTimerNotificationHelper.scheduleBurst(
                after: TimeInterval(clampedDuration),
                exerciseName: exerciseName,
                nextSetNumber: setsLogged + 1
            )
        } else {
            RestTimerNotificationHelper.cancelBurst()
        }

        startOrUpdateLiveActivity(
            dayTitle: dayTitle,
            state: RestTimerAttributes.ContentState(
                startDate: now,
                endDate: targetEnd,
                totalDuration: clampedDuration,
                exerciseId: exerciseId,
                exerciseName: exerciseName,
                weight: weight,
                unit: unit,
                reps: reps,
                setsLogged: setsLogged,
                targetSets: targetSets,
                dayId: dayId,
                isPaused: false
            )
        )
    }

    func addTime(_ delta: Int) {
        let now = Date()
        let base = max(now, endDate ?? now)
        let minEnd = now.addingTimeInterval(5)
        let newEnd = max(minEnd, base.addingTimeInterval(TimeInterval(delta)))
        let newRemaining = max(5, Int(ceil(newEnd.timeIntervalSince(now))))

        endDate = newEnd
        remainingSeconds = newRemaining
        isRunning = true
        startTickTimer()

        var exerciseName = currentExerciseName
        var nextSetNumber = currentSetsLogged + 1

        if var draft = WorkoutStore.shared.loadActiveDraft() {
            syncMetadata(from: draft)
            draft.timerEndDate = newEnd
            draft.updatedAt = now
            WorkoutStore.shared.saveActiveDraft(draft)

            if !draft.currentExerciseName.isEmpty {
                exerciseName = draft.currentExerciseName
            }
            if let entry = draft.entries.first(where: { $0.key == draft.currentExerciseId }) {
                nextSetNumber = entry.sets.count + 1
            }
        }

        let interval = max(1, newEnd.timeIntervalSince(now))
        RestTimerNotificationHelper.scheduleBurst(
            after: interval,
            exerciseName: exerciseName.isEmpty ? "Next Set" : exerciseName,
            nextSetNumber: max(1, nextSetNumber)
        )

        updateLiveActivities(endDate: newEnd)
    }

    func stop() {
        transitionToStopped()

        if var draft = WorkoutStore.shared.loadActiveDraft() {
            draft.timerEndDate = nil
            draft.updatedAt = Date()
            WorkoutStore.shared.saveActiveDraft(draft)
        }

        RestTimerNotificationHelper.cancelBurst()
        endAllLiveActivities()
    }

    func handleAppBecameActive() {
        RestTimerNotificationHelper.cancelBurst()
        refreshNotificationStatus()

        guard var draft = WorkoutStore.shared.loadActiveDraft() else {
            totalDuration = max(1, WorkoutStore.shared.loadRestSeconds())
            transitionToStopped()
            endAllLiveActivities()
            return
        }

        syncMetadata(from: draft)

        guard let draftEnd = draft.timerEndDate else {
            totalDuration = max(1, WorkoutStore.shared.loadRestSeconds())
            transitionToStopped()
            endAllLiveActivities()
            return
        }

        if draftEnd <= Date() {
            draft.timerEndDate = nil
            draft.updatedAt = Date()
            WorkoutStore.shared.saveActiveDraft(draft)
            totalDuration = max(1, WorkoutStore.shared.loadRestSeconds())
            transitionToStopped()
            endAllLiveActivities()
        } else {
            if draft.timerDuration > 0 {
                totalDuration = draft.timerDuration
            }
            endDate = draftEnd
            remainingSeconds = max(0, Int(ceil(draftEnd.timeIntervalSinceNow)))
            isRunning = true
            startTickTimer()
        }
    }

    func playTripleHaptic() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            playFallbackTripleImpact()
            return
        }

        do {
            if hapticEngine == nil {
                let engine = try CHHapticEngine()
                engine.isAutoShutdownEnabled = true
                engine.resetHandler = { [weak self] in
                    Task { @MainActor [weak self] in
                        try? self?.hapticEngine?.start()
                    }
                }
                hapticEngine = engine
            }

            guard let engine = hapticEngine else {
                playFallbackTripleImpact()
                return
            }

            try engine.start()

            let offsets: [TimeInterval] = [0.0, 0.38, 0.76]
            let events = offsets.map { offset in
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.75)
                    ],
                    relativeTime: offset
                )
            }

            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            playFallbackTripleImpact()
        }
    }

    // MARK: - Private Helpers

    private func startTickTimer() {
        guard tickCancellable == nil else { return }
        tickCancellable = Timer.publish(every: 0.5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleTick()
                }
            }
    }

    private func stopTickTimer() {
        tickCancellable?.cancel()
        tickCancellable = nil
    }

    private func handleTick() {
        guard isRunning, let endDate else {
            stopTickTimer()
            return
        }
        let remaining = endDate.timeIntervalSinceNow
        if remaining <= 0 {
            playTripleHaptic()
            RestTimerNotificationHelper.cancelBurst()
            transitionToStopped()

            if var draft = WorkoutStore.shared.loadActiveDraft() {
                draft.timerEndDate = nil
                draft.updatedAt = Date()
                WorkoutStore.shared.saveActiveDraft(draft)
            }

            endAllLiveActivities()
        } else {
            let nextSec = max(0, Int(ceil(remaining)))
            if nextSec != remainingSeconds {
                remainingSeconds = nextSec
            }
        }
    }

    private func transitionToStopped() {
        stopTickTimer()
        isRunning = false
        endDate = nil
        remainingSeconds = totalDuration
    }

    private func syncMetadata(from draft: ActiveDraftState) {
        currentDayId = draft.dayId
        currentExerciseId = draft.currentExerciseId
        currentExerciseName = draft.currentExerciseName
        currentWeight = draft.currentWeight
        currentUnit = draft.currentUnit
        currentReps = draft.currentReps
        currentTargetSets = draft.currentTargetSets
        if let entry = draft.entries.first(where: { $0.key == draft.currentExerciseId }) {
            currentSetsLogged = entry.sets.count
        }
    }

    private func refreshNotificationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            Task { @MainActor [weak self] in
                self?.notificationAuthStatus = settings.authorizationStatus
            }
        }
    }

    private func startOrUpdateLiveActivity(dayTitle: String, state: RestTimerAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let content = ActivityContent(state: state, staleDate: state.endDate.addingTimeInterval(300))
        let existing = Activity<RestTimerAttributes>.activities

        if let primary = existing.first(where: { $0.attributes.dayTitle == dayTitle }) {
            Task {
                await primary.update(content)
                for extra in existing where extra.id != primary.id {
                    await extra.end(nil, dismissalPolicy: .immediate)
                }
            }
            return
        }

        if !existing.isEmpty {
            Task {
                for activity in existing {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }
        }

        let attributes = RestTimerAttributes(dayTitle: dayTitle)
        do {
            _ = try Activity.request(attributes: attributes, content: content, pushType: nil)
        } catch {
            // Gracefully ignore when Live Activities cannot be started
        }
    }

    private func updateLiveActivities(endDate: Date) {
        let activities = Activity<RestTimerAttributes>.activities
        guard !activities.isEmpty else { return }
        let now = Date()

        Task {
            for activity in activities {
                var updatedState = activity.content.state
                updatedState.startDate = min(updatedState.startDate, now)
                updatedState.endDate = endDate
                updatedState.totalDuration = max(updatedState.totalDuration, Int(ceil(endDate.timeIntervalSinceNow)))
                updatedState.isPaused = false
                let content = ActivityContent(state: updatedState, staleDate: endDate.addingTimeInterval(300))
                await activity.update(content)
            }
        }
    }

    private func endAllLiveActivities() {
        let activities = Activity<RestTimerAttributes>.activities
        guard !activities.isEmpty else { return }

        Task {
            for activity in activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private func playFallbackTripleImpact() {
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.prepare()
        let offsets: [TimeInterval] = [0.0, 0.38, 0.76]
        for offset in offsets {
            DispatchQueue.main.asyncAfter(deadline: .now() + offset) {
                generator.impactOccurred(intensity: 1.0)
            }
        }
    }
}
