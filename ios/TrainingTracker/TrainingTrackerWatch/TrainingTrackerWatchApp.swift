import SwiftUI
import WatchKit

@main
struct TrainingTrackerWatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchWorkoutView()
        }
    }
}

struct WatchWorkoutView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State private var program: [WorkoutDay]
    @State private var sessions: [WorkoutSession]
    @State private var selectedDayIndex: Int
    @State private var exerciseIndex: Int = 0
    @State private var weight: Double = 60.0
    @State private var reps: Int = 8
    @State private var loggedSetsCount: Int = 0

    @State private var restDuration: Int = WorkoutStore.shared.loadRestSeconds()
    @State private var restEndDate: Date? = nil

    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    init() {
        let loadedProgram = WorkoutStore.shared.loadProgram()
        let loadedSessions = WorkoutStore.shared.loadSessions()
        let nextDay = WorkoutStore.shared.nextDay(from: loadedSessions, program: loadedProgram)
        let dayIdx = loadedProgram.firstIndex(where: { $0.id == nextDay.id }) ?? 0
        let plan = WorkoutStore.shared.buildPlan(for: nextDay, sessions: loadedSessions)
        _program = State(initialValue: loadedProgram)
        _sessions = State(initialValue: loadedSessions)
        _selectedDayIndex = State(initialValue: dayIdx)
        _weight = State(initialValue: plan.first?.targetWeight ?? 60.0)
        _reps = State(initialValue: plan.first?.targetReps ?? 8)
        _restDuration = State(initialValue: WorkoutStore.shared.loadRestSeconds())
    }

    private var activeDay: WorkoutDay {
        let activeProgram = program.isEmpty ? WorkoutStore.defaultProgram : program
        return activeProgram.indices.contains(selectedDayIndex) ? activeProgram[selectedDayIndex] : activeProgram[0]
    }

    var body: some View {
        let day = activeDay
        let plan = WorkoutStore.shared.buildPlan(for: day, sessions: sessions)
        let current = plan.indices.contains(exerciseIndex) ? plan[exerciseIndex] : plan.first

        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let remaining = remainingSeconds(at: timeline.date)
            let isTimerRunning = restEndDate != nil && remaining > 0

            ScrollView {
                VStack(spacing: 8) {
                    HStack {
                        Button {
                            cycleDay()
                        } label: {
                            Text(day.title)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.cyan)
                                .lineLimit(1)
                        }
                        .buttonStyle(.plain)

                        Spacer()
                        if let cur = current {
                            Text("\(loggedSetsCount)/\(cur.targetSets)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.mint)
                        }
                    }

                    if let cur = current {
                        Text(cur.name)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        HStack(spacing: 6) {
                            Button("−") {
                                WKInterfaceDevice.current().play(.click)
                                weight = max(0, ((weight - cur.step) * 10).rounded() / 10)
                            }
                            .buttonStyle(.bordered)

                            Text("\(WorkoutStore.formatWeight(weight)) \(cur.unit)")
                                .font(.title3.bold().monospacedDigit())
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            Button("+") {
                                WKInterfaceDevice.current().play(.click)
                                weight = ((weight + cur.step) * 10).rounded() / 10
                            }
                            .buttonStyle(.bordered)
                        }

                        if !cur.savedWeights.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 5) {
                                    ForEach(cur.savedWeights, id: \.self) { saved in
                                        let isSelected = abs(saved - weight) < 0.05
                                        Button {
                                            WKInterfaceDevice.current().play(.click)
                                            weight = saved
                                        } label: {
                                            Text(WorkoutStore.formatWeight(saved))
                                                .font(.caption2.monospacedDigit().weight(isSelected ? .bold : .medium))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(
                                                    isSelected ? Color.cyan.opacity(0.35) : Color.white.opacity(0.12),
                                                    in: Capsule()
                                                )
                                                .overlay(
                                                    Capsule().stroke(
                                                        isSelected ? Color.cyan : Color.white.opacity(0.2),
                                                        lineWidth: 0.8
                                                    )
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 2)
                            }
                        }

                        HStack(spacing: 8) {
                            Button("−") {
                                WKInterfaceDevice.current().play(.click)
                                reps = max(1, reps - 1)
                            }
                            .buttonStyle(.bordered)
                            Text("\(reps) reps")
                                .font(.subheadline.monospacedDigit())
                            Button("+") {
                                WKInterfaceDevice.current().play(.click)
                                reps += 1
                            }
                            .buttonStyle(.bordered)
                        }

                        Button {
                            logSet(for: cur, day: day)
                        } label: {
                            Text("Log Set")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)

                        HStack(spacing: 6) {
                            Button {
                                if isTimerRunning {
                                    restEndDate = nil
                                } else {
                                    restEndDate = Date().addingTimeInterval(TimeInterval(restDuration))
                                }
                            } label: {
                                Text(isTimerRunning ? "Rest: \(remaining)s" : "Timer \(restDuration)s")
                                    .font(.subheadline.monospacedDigit())
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(isTimerRunning ? .mint : .gray)

                            if isTimerRunning, let end = restEndDate {
                                Button("+15") {
                                    WKInterfaceDevice.current().play(.click)
                                    restEndDate = max(Date(), end).addingTimeInterval(15)
                                }
                                .font(.caption2.monospacedDigit().weight(.semibold))
                                .buttonStyle(.bordered)
                                .tint(.cyan)
                            }
                        }

                        Button("Next Exercise →") {
                            let nextIdx = (exerciseIndex + 1) % max(1, plan.count)
                            exerciseIndex = nextIdx
                            loggedSetsCount = 0
                            if plan.indices.contains(nextIdx) {
                                weight = plan[nextIdx].targetWeight
                                reps = plan[nextIdx].targetReps
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 6)
            }
        }
        .onReceive(timer) { _ in
            checkTimerCompletion()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                restDuration = WorkoutStore.shared.loadRestSeconds()
                checkTimerCompletion()
            }
        }
    }

    private func remainingSeconds(at now: Date) -> Int {
        guard let end = restEndDate else { return restDuration }
        return max(0, Int(ceil(end.timeIntervalSince(now))))
    }

    private func logSet(for exercise: ExercisePlan, day: WorkoutDay) {
        WKInterfaceDevice.current().play(.click)
        loggedSetsCount += 1
        WorkoutStore.shared.logSetInActiveDraft(
            exerciseId: exercise.id,
            exerciseName: exercise.name,
            weight: weight,
            reps: reps,
            unit: exercise.unit,
            targetSets: exercise.targetSets,
            dayId: day.id
        )
        restEndDate = Date().addingTimeInterval(TimeInterval(restDuration))
    }

    private func cycleDay() {
        let activeProgram = program.isEmpty ? WorkoutStore.defaultProgram : program
        guard !activeProgram.isEmpty else { return }
        WKInterfaceDevice.current().play(.click)
        selectedDayIndex = (selectedDayIndex + 1) % activeProgram.count
        exerciseIndex = 0
        loggedSetsCount = 0
        let newPlan = WorkoutStore.shared.buildPlan(for: activeProgram[selectedDayIndex], sessions: sessions)
        if let first = newPlan.first {
            weight = first.targetWeight
            reps = first.targetReps
        }
    }

    private func checkTimerCompletion() {
        guard let end = restEndDate else { return }
        if Date() >= end {
            restEndDate = nil
            playTripleNotificationHaptic()
        }
    }

    private func playTripleNotificationHaptic() {
        for pulse in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(pulse) * 0.45) {
                WKInterfaceDevice.current().play(.notification)
            }
        }
    }
}
