import SwiftUI
import WidgetKit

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
    @State private var sessions: [WorkoutSession]
    @State private var selectedTab: AppTab
    @State private var palette: ThemePalette
    @State private var designStyle: DesignStyle
    @State private var showFreeSession: Bool = false
    @State private var editingSession: WorkoutSession?
    @State private var copyAfterDismiss: WorkoutSession?
    @State private var copySource: WorkoutSession?
    @State private var libraryVersion: Int = 0
    @State private var hasDraft: Bool

    @Namespace private var tabNamespace

    init() {
        let args = ProcessInfo.processInfo.arguments

        let initialPalette = Self.parseEnumArg(prefix: "--ui-palette=", from: args, default: WorkoutStore.shared.loadPalette())
        let initialStyle = Self.parseEnumArg(prefix: "--ui-style=", from: args, default: WorkoutStore.shared.loadDesignStyle())

        var initialTab: AppTab = .today
        if let tabArg = Self.argValue(prefix: "--ui-tab=", from: args)?.lowercased() {
            switch tabArg {
            case "today": initialTab = .today
            case "exercises": initialTab = .exercises
            case "progress": initialTab = .progress
            case "settings": initialTab = .settings
            default: break
            }
        }

        WorkoutStore.shared.migrateMuscleGroupsIfNeeded()
        WorkoutStore.shared.mergeLiftNamesIfNeeded()
        WorkoutStore.shared.renameHomeLocationIfNeeded()
        _sessions = State(initialValue: WorkoutStore.shared.loadSessions())
        _selectedTab = State(initialValue: initialTab)
        _palette = State(initialValue: initialPalette)
        _designStyle = State(initialValue: initialStyle)
        _hasDraft = State(initialValue: WorkoutStore.shared.hasActiveDraft())
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            AtmosphericBackdrop(activeTab: selectedTab, palette: palette, style: designStyle)

            VStack(spacing: 0) {
                TopHeaderBar(
                    title: selectedTab.title,
                    palette: palette,
                    style: designStyle
                )
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 10)

                TabView(selection: $selectedTab) {
                    TodayView(
                        sessions: sessions,
                        hasDraft: hasDraft,
                        palette: palette,
                        style: designStyle,
                        onNewSession: { showFreeSession = true },
                        onEditSession: { editingSession = $0 }
                    )
                    .tag(AppTab.today)

                    ExercisesView(
                        palette: palette,
                        style: designStyle,
                        libraryVersion: libraryVersion,
                        onLibraryChanged: {
                            sessions = WorkoutStore.shared.loadSessions()
                            WidgetCenter.shared.reloadAllTimelines()
                        }
                    )
                    .tag(AppTab.exercises)

                    ProgressViewScreen(
                        sessions: sessions,
                        palette: palette,
                        style: designStyle,
                        onQuickLog: { showFreeSession = true },
                        onEditSession: { editingSession = $0 }
                    )
                    .tag(AppTab.progress)

                    SettingsView(designStyle: $designStyle, palette: $palette) {
                        sessions = WorkoutStore.shared.loadSessions()
                        libraryVersion += 1
                        hasDraft = WorkoutStore.shared.hasActiveDraft()
                        WidgetCenter.shared.reloadAllTimelines()
                    }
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
        .fullScreenCover(isPresented: $showFreeSession, onDismiss: {
            hasDraft = WorkoutStore.shared.hasActiveDraft()
            libraryVersion += 1
        }) {
            FreeSessionView(
                sessions: sessions,
                palette: palette,
                style: designStyle,
                onFinish: saveFreeSession
            )
            .preferredColorScheme(.dark)
        }
        .fullScreenCover(item: $editingSession, onDismiss: {
            if let source = copyAfterDismiss {
                copyAfterDismiss = nil
                requestCopy(source)
            }
        }) { past in
            FreeSessionView(
                sessions: sessions.filter { $0.id != past.id },
                palette: palette,
                style: designStyle,
                editing: past,
                onDeletePast: { deleteSession(id: past.id) },
                onCopyPast: { source in
                    copyAfterDismiss = source
                    editingSession = nil
                },
                onFinish: updateSession
            )
            .preferredColorScheme(.dark)
        }
        .confirmationDialog(
            "Заменить незавершённую тренировку?",
            isPresented: Binding(get: { copySource != nil }, set: { if !$0 { copySource = nil } }),
            titleVisibility: .visible
        ) {
            Button("Заменить", role: .destructive) {
                if let source = copySource { copyToToday(source) }
                copySource = nil
            }
        } message: {
            Text("У тебя уже есть начатая тренировка. Она будет удалена.")
        }
        .onChange(of: designStyle) { _, newVal in
            WorkoutStore.shared.saveDesignStyle(newVal)
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onChange(of: palette) { _, newVal in
            WorkoutStore.shared.savePalette(newVal)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func saveFreeSession(_ session: WorkoutSession) {
        sessions.append(session)
        WorkoutStore.shared.saveSessions(sessions)
        hasDraft = WorkoutStore.shared.hasActiveDraft()
        WidgetCenter.shared.reloadAllTimelines()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            selectedTab = .progress
        }
    }

    private func requestCopy(_ source: WorkoutSession) {
        if WorkoutStore.shared.hasActiveDraft() {
            copySource = source
        } else {
            copyToToday(source)
        }
    }

    /// New workout for today with the same exercises; every set starts as "not edited yet".
    private func copyToToday(_ source: WorkoutSession) {
        let entries = source.entries.map { entry -> WorkoutEntry in
            var copy = entry
            copy.sets = entry.sets.map {
                var set = $0
                set.copyState = .pending
                return set
            }
            return copy
        }
        let fresh = WorkoutSession(
            id: UUID().uuidString,
            date: WorkoutDate.isoString(),
            dayId: FreeSessionView.dayId,
            dayTitle: FreeSessionView.dayTitle,
            note: "",
            entries: entries,
            location: source.location
        )
        WorkoutStore.shared.saveFreeSessionDraft(fresh)
        hasDraft = true
        showFreeSession = true
    }

    private func updateSession(_ session: WorkoutSession) {
        guard let idx = sessions.firstIndex(where: { $0.id == session.id }) else { return }
        sessions[idx] = session
        WorkoutStore.shared.saveSessions(sessions)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func deleteSession(id: String) {
        sessions.removeAll { $0.id == id }
        WorkoutStore.shared.saveSessions(sessions)
        WidgetCenter.shared.reloadAllTimelines()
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
