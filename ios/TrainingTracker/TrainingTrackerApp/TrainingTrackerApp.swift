import SwiftUI
import WidgetKit
import UIKit

@main
struct TrainingTrackerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @State private var program: [WorkoutDay]
    @State private var sessions: [WorkoutSession]
    @State private var selectedDayId: String
    @State private var selectedTab: AppTab
    @State private var draftEntries: [WorkoutEntry]
    @State private var selectedExerciseId: String
    @State private var weightInput: Double
    @State private var repsInput: Int
    @State private var selectedNoteTag: String = ""
    @State private var palette: ThemePalette
    @State private var designStyle: DesignStyle
    @State private var restDuration: Int
    @State private var showProgramEditor: Bool
    @State private var didApplyLaunchDemo: Bool = false

    @Environment(\.scenePhase) private var scenePhase
    @Namespace private var tabNamespace

    private let launchTimerDemo: Bool

    init() {
        let args = ProcessInfo.processInfo.arguments
        let loadedProgram = WorkoutStore.shared.loadProgram()
        let loadedSessions = WorkoutStore.shared.loadSessions()
        let activeDraft = WorkoutStore.shared.loadActiveDraft()

        let initialPalette = Self.parseEnumArg(prefix: "--ui-palette=", from: args, default: WorkoutStore.shared.loadPalette())
        let initialStyle = Self.parseEnumArg(prefix: "--ui-style=", from: args, default: WorkoutStore.shared.loadDesignStyle())
        let initialRest = WorkoutStore.shared.loadRestSeconds()

        var initialTab: AppTab = .today
        var initialShowProgramEditor = false
        if let tabArg = Self.argValue(prefix: "--ui-tab=", from: args)?.lowercased() {
            switch tabArg {
            case "today": initialTab = .today
            case "log": initialTab = .log
            case "progress": initialTab = .progress
            case "settings": initialTab = .settings
            case "program":
                initialTab = .today
                initialShowProgramEditor = true
            default: break
            }
        }

        let suggestedDay = WorkoutStore.shared.nextDay(from: loadedSessions, program: loadedProgram)
        let resolvedDay: WorkoutDay
        if let activeDraft,
           let draftDay = loadedProgram.first(where: { $0.id == activeDraft.dayId }),
           (!activeDraft.entries.isEmpty || (activeDraft.timerEndDate ?? .distantPast) > Date()) {
            resolvedDay = draftDay
        } else {
            resolvedDay = suggestedDay
        }

        let plan = WorkoutStore.shared.buildPlan(for: resolvedDay, sessions: loadedSessions)
        let firstEx = plan.first

        let initialEntries = (activeDraft?.dayId == resolvedDay.id) ? (activeDraft?.entries ?? []) : []
        let matchedDraftExercise: ExercisePlan? = {
            guard let activeDraft, activeDraft.dayId == resolvedDay.id else { return nil }
            return plan.first(where: { $0.id == activeDraft.currentExerciseId })
        }()

        let resolvedExId = matchedDraftExercise?.id ?? firstEx?.id ?? ""
        let resolvedWeight: Double = {
            if let activeDraft, matchedDraftExercise != nil, activeDraft.currentWeight > 0 {
                return activeDraft.currentWeight
            }
            return matchedDraftExercise?.targetWeight ?? firstEx?.targetWeight ?? 60.0
        }()
        let resolvedReps: Int = {
            if let activeDraft, matchedDraftExercise != nil, activeDraft.currentReps > 0 {
                return activeDraft.currentReps
            }
            return matchedDraftExercise?.targetReps ?? firstEx?.targetReps ?? 8
        }()

        _program = State(initialValue: loadedProgram)
        _sessions = State(initialValue: loadedSessions)
        _selectedDayId = State(initialValue: resolvedDay.id)
        _selectedTab = State(initialValue: initialTab)
        _draftEntries = State(initialValue: initialEntries)
        _selectedExerciseId = State(initialValue: resolvedExId)
        _weightInput = State(initialValue: resolvedWeight)
        _repsInput = State(initialValue: resolvedReps)
        _palette = State(initialValue: initialPalette)
        _designStyle = State(initialValue: initialStyle)
        _restDuration = State(initialValue: initialRest)
        _showProgramEditor = State(initialValue: initialShowProgramEditor)
        self.launchTimerDemo = Self.argValue(prefix: "--ui-timer-demo=", from: args) == "1"
    }

    private var activeDay: WorkoutDay {
        program.first(where: { $0.id == selectedDayId })
            ?? program.first
            ?? WorkoutStore.defaultProgram[0]
    }

    var body: some View {
        let currentDay = activeDay
        let currentPlan = WorkoutStore.shared.buildPlan(for: currentDay, sessions: sessions)

        ZStack(alignment: .bottom) {
            AtmosphericBackdrop(activeTab: selectedTab, palette: palette, style: designStyle)

            VStack(spacing: 0) {
                TopHeaderBar(
                    title: selectedTab.title,
                    dayTitle: currentDay.title,
                    palette: palette,
                    style: designStyle,
                    trailingActionIcon: "slider.horizontal.3",
                    onTrailingAction: { showProgramEditor = true }
                )
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 10)

                TabView(selection: $selectedTab) {
                    TodayView(
                        program: program,
                        sessions: sessions,
                        selectedDayId: $selectedDayId,
                        palette: palette,
                        style: designStyle,
                        onStartWorkout: {
                            syncExerciseToDay(currentDay, forceReset: false)
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                selectedTab = .log
                            }
                        },
                        onSelectExercise: { ex in
                            selectedExerciseId = ex.id
                            weightInput = ex.targetWeight
                            repsInput = ex.targetReps
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                selectedTab = .log
                            }
                        },
                        onEditProgram: {
                            showProgramEditor = true
                        }
                    )
                    .tag(AppTab.today)

                    QuickLogView(
                        day: currentDay,
                        plan: currentPlan,
                        palette: palette,
                        style: designStyle,
                        timerManager: RestTimerManager.shared,
                        restDuration: $restDuration,
                        selectedExerciseId: $selectedExerciseId,
                        weightInput: $weightInput,
                        repsInput: $repsInput,
                        selectedNoteTag: $selectedNoteTag,
                        draftEntries: $draftEntries,
                        onAddCustomWeight: addCustomWeight,
                        onRemoveCustomWeight: removeCustomWeight,
                        onSaveDraft: persistActiveDraft,
                        onSaveSession: saveCurrentSession
                    )
                    .tag(AppTab.log)

                    ProgressViewScreen(
                        program: program,
                        sessions: sessions,
                        palette: palette,
                        style: designStyle,
                        onQuickLog: {
                            syncExerciseToDay(currentDay, forceReset: false)
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                selectedTab = .log
                            }
                        }
                    )
                    .tag(AppTab.progress)

                    SettingsView(
                        designStyle: $designStyle,
                        palette: $palette,
                        restDuration: $restDuration,
                        program: program,
                        timerManager: RestTimerManager.shared,
                        onOpenProgramEditor: {
                            showProgramEditor = true
                        }
                    )
                    .tag(AppTab.settings)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.spring(response: 0.34, dampingFraction: 0.86), value: selectedTab)
            }

            FloatingGlassTabBar(
                selectedTab: $selectedTab,
                namespace: tabNamespace,
                style: designStyle,
                palette: palette
            )
            .padding(.bottom, 8)
        }
        .sheet(isPresented: $showProgramEditor) {
            ProgramEditorView(
                program: $program,
                palette: palette,
                style: designStyle,
                onSaveProgram: applyProgramUpdate
            )
            .preferredColorScheme(.dark)
        }
        .task {
            RestTimerManager.shared.requestNotificationPermissionIfNeeded()
        }
        .onAppear {
            if launchTimerDemo && !didApplyLaunchDemo {
                didApplyLaunchDemo = true
                let demoEx = currentPlan.first(where: { $0.id == selectedExerciseId }) ?? currentPlan.first
                let loggedSets = draftEntries.first(where: { $0.key == (demoEx?.id ?? selectedExerciseId) })?.sets.count ?? 1
                RestTimerManager.shared.start(
                    duration: restDuration,
                    dayId: currentDay.id,
                    dayTitle: currentDay.title,
                    exerciseId: demoEx?.id ?? selectedExerciseId,
                    exerciseName: demoEx?.name ?? "Exercise",
                    weight: weightInput,
                    unit: demoEx?.unit ?? "kg",
                    reps: repsInput,
                    setsLogged: loggedSets,
                    targetSets: demoEx?.targetSets ?? 4,
                    scheduleAlerts: false
                )
            }
        }
        .onChange(of: selectedDayId) { _, _ in
            syncExerciseToDay(activeDay, forceReset: false)
            if let draft = WorkoutStore.shared.loadActiveDraft(), draft.dayId == selectedDayId {
                draftEntries = draft.entries
            }
        }
        .onChange(of: designStyle) { _, newVal in
            WorkoutStore.shared.saveDesignStyle(newVal)
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onChange(of: palette) { _, newVal in
            WorkoutStore.shared.savePalette(newVal)
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onChange(of: restDuration) { _, newVal in
            WorkoutStore.shared.saveRestSeconds(newVal)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            RestTimerManager.shared.handleAppBecameActive()
            if let draft = WorkoutStore.shared.loadActiveDraft(), draft.dayId == selectedDayId {
                draftEntries = draft.entries
            }
        }
    }

    private func syncExerciseToDay(_ day: WorkoutDay, forceReset: Bool) {
        let plan = WorkoutStore.shared.buildPlan(for: day, sessions: sessions)
        if !forceReset, let existing = plan.first(where: { $0.id == selectedExerciseId }) {
            if weightInput <= 0 {
                weightInput = existing.targetWeight
            }
            if repsInput <= 0 {
                repsInput = existing.targetReps
            }
            return
        }
        if let first = plan.first {
            selectedExerciseId = first.id
            weightInput = first.targetWeight
            repsInput = first.targetReps
        }
    }

    private func addCustomWeight(_ weight: Double, _ exerciseId: String) {
        program = WorkoutStore.shared.addSavedWeight(weight, forExerciseId: exerciseId)
    }

    private func removeCustomWeight(_ weight: Double, _ exerciseId: String) {
        program = WorkoutStore.shared.removeSavedWeight(weight, forExerciseId: exerciseId)
    }

    private func persistActiveDraft() {
        let day = activeDay
        let plan = WorkoutStore.shared.buildPlan(for: day, sessions: sessions)
        let currentEx = plan.first(where: { $0.id == selectedExerciseId }) ?? plan.first
        let draft = ActiveDraftState(
            dayId: day.id,
            entries: draftEntries,
            currentExerciseId: currentEx?.id ?? selectedExerciseId,
            currentExerciseName: currentEx?.name ?? "",
            currentWeight: weightInput,
            currentReps: repsInput,
            currentUnit: currentEx?.unit ?? "kg",
            currentTargetSets: currentEx?.targetSets ?? 4,
            timerEndDate: RestTimerManager.shared.endDate,
            timerDuration: restDuration,
            updatedAt: Date()
        )
        WorkoutStore.shared.saveActiveDraft(draft)
    }

    private func applyProgramUpdate(_ updated: [WorkoutDay]) {
        let sanitized = updated.isEmpty ? WorkoutStore.defaultProgram : updated
        program = sanitized
        WorkoutStore.shared.saveProgram(sanitized)
        if !sanitized.contains(where: { $0.id == selectedDayId }), let firstDay = sanitized.first {
            selectedDayId = firstDay.id
        }
        syncExerciseToDay(activeDay, forceReset: false)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func saveCurrentSession() {
        guard !draftEntries.isEmpty else { return }
        let day = activeDay
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        let newSession = WorkoutSession(
            id: UUID().uuidString,
            date: df.string(from: Date()),
            dayId: day.id,
            dayTitle: day.title,
            note: "",
            entries: draftEntries
        )
        sessions.append(newSession)
        WorkoutStore.shared.saveSessions(sessions)
        WorkoutStore.shared.saveActiveDraft(nil)
        RestTimerManager.shared.stop()
        WidgetCenter.shared.reloadAllTimelines()

        draftEntries = []
        let next = WorkoutStore.shared.nextDay(from: sessions, program: program)
        selectedDayId = next.id
        syncExerciseToDay(next, forceReset: true)
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            selectedTab = .progress
        }
    }

    private static func argValue(prefix: String, from args: [String]) -> String? {
        guard let match = args.first(where: { $0.hasPrefix(prefix) }) else { return nil }
        return String(match.dropFirst(prefix.count))
    }

    private static func parseEnumArg<T: RawRepresentable>(
        prefix: String,
        from args: [String],
        default fallback: T
    ) -> T where T.RawValue == String {
        guard let raw = argValue(prefix: prefix, from: args),
              let parsed = T(rawValue: raw) else {
            return fallback
        }
        return parsed
    }
}
