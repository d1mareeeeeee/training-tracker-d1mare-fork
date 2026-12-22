import SwiftUI
import UniformTypeIdentifiers

// MARK: - Plans Tab

struct PlansView: View {
    let plans: [WorkoutPlan]
    let palette: ThemePalette
    let style: DesignStyle
    let onPlansChanged: ([WorkoutPlan]) -> Void
    let onLibraryChanged: () -> Void

    @State private var showCreateAlert = false
    @State private var newPlanName = ""
    @State private var editingPlan: WorkoutPlan?
    @State private var renamingPlan: WorkoutPlan?
    @State private var renameText = ""
    @State private var deletingPlan: WorkoutPlan?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                if plans.isEmpty {
                    emptyHeroCard
                } else {
                    addPlanButton

                    ForEach(plans) { plan in
                        planCard(plan)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
        .alert("Новый план", isPresented: $showCreateAlert) {
            TextField("Например, Силовая неделя", text: $newPlanName)
                .textInputAutocapitalization(.never)
            Button("Отмена", role: .cancel) {}
            Button("Создать", action: createPlan)
                .disabled(newPlanName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .alert(
            "Переименовать план",
            isPresented: Binding(
                get: { renamingPlan != nil },
                set: { if !$0 { renamingPlan = nil } }
            )
        ) {
            TextField("Название плана", text: $renameText)
                .textInputAutocapitalization(.never)
            Button("Отмена", role: .cancel) { renamingPlan = nil }
            Button("Сохранить") {
                if let target = renamingPlan {
                    renamePlan(id: target.id, to: renameText)
                }
                renamingPlan = nil
            }
            .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .confirmationDialog(
            "Удалить план «\(deletingPlan?.name ?? "")»?",
            isPresented: Binding(
                get: { deletingPlan != nil },
                set: { if !$0 { deletingPlan = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Удалить", role: .destructive) {
                if let target = deletingPlan {
                    deletePlan(id: target.id)
                }
                deletingPlan = nil
            }
        } message: {
            Text("Расписание и упражнения внутри плана будут удалены. Прошлые тренировки сохранятся.")
        }
        .fullScreenCover(item: $editingPlan) { plan in
            PlanEditorView(
                plan: plan,
                palette: palette,
                style: style,
                onSave: { updated in
                    upsertPlan(updated)
                },
                onDelete: {
                    deletePlan(id: plan.id)
                },
                onLibraryChanged: onLibraryChanged
            )
            .preferredColorScheme(.dark)
        }
    }

    // MARK: Subviews

    private var emptyHeroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Планы тренировок")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(.white)

            Text("Составь расписание тренировок по дням недели — от понедельника до воскресенья.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.72))

            addPlanButton
        }
        .padding(20)
        .background(
            GlassCardSurface(
                cornerRadius: 30,
                palette: palette,
                style: style,
                accentTop: palette.primaryGlow,
                accentBottom: palette.secondaryGlow
            )
        )
    }

    private var addPlanButton: some View {
        Button {
            newPlanName = ""
            showCreateAlert = true
        } label: {
            Label("Добавить план", systemImage: "plus")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(ctaGradient, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(style == .obsidianLens ? 0.30 : 0.42), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func planCard(_ plan: WorkoutPlan) -> some View {
        let activeDays = plan.activeDaysCount
        let totalExercises = plan.totalExercisesCount

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(plan.name)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 8)

                Menu {
                    Button("Редактировать", systemImage: "slider.horizontal.3") {
                        editingPlan = plan
                    }
                    Button("Переименовать", systemImage: "pencil") {
                        renameText = plan.name
                        renamingPlan = plan
                    }
                    Button("Удалить", systemImage: "trash", role: .destructive) {
                        deletingPlan = plan
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
            }

            HStack(spacing: 6) {
                ForEach(Weekday.allCases) { weekday in
                    let hasExercises = !plan.day(for: weekday).entries.isEmpty
                    Text(weekday.shortTitle)
                        .font(.system(size: 11, weight: hasExercises ? .semibold : .regular))
                        .foregroundStyle(hasExercises ? .white : .white.opacity(0.48))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(hasExercises ? palette.primaryGlow.opacity(0.28) : Color.white.opacity(0.05))
                        )
                        .overlay(
                            Capsule()
                                .stroke(
                                    hasExercises ? palette.primaryGlow.opacity(0.65) : Color.white.opacity(0.12),
                                    lineWidth: 0.8
                                )
                        )
                }
            }

            Text(totalExercises == 0 ? "Упражнений пока нет" : "Дней: \(activeDays) · Упражнений: \(totalExercises)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.white.opacity(0.6))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            GlassCardSurface(
                cornerRadius: 24,
                palette: palette,
                style: style,
                accentTop: palette.primaryGlow,
                accentBottom: palette.tertiaryGlow,
                useLiveGlass: false
            )
        )
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture {
            editingPlan = plan
        }
    }

    private var ctaGradient: LinearGradient {
        switch style {
        case .liquidRefraction, .hydroflask:
            return LinearGradient(
                colors: [palette.primaryGlow.opacity(0.45), palette.secondaryGlow.opacity(0.38)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .obsidianLens:
            return LinearGradient(
                colors: [palette.primaryGlow.opacity(0.28), palette.secondaryGlow.opacity(0.22)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // MARK: Actions

    private func createPlan() {
        let name = newPlanName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let created = WorkoutPlan.empty(name: name)
        var updated = plans
        updated.append(created)
        WorkoutStore.shared.savePlans(updated)
        onPlansChanged(updated)
        newPlanName = ""
        editingPlan = created
    }

    private func upsertPlan(_ plan: WorkoutPlan) {
        WorkoutStore.shared.upsertPlan(plan)
        onPlansChanged(WorkoutStore.shared.loadPlans())
    }

    private func renamePlan(id: String, to rawName: String) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, var target = plans.first(where: { $0.id == id }) else { return }
        target.name = name
        upsertPlan(target)
    }

    private func deletePlan(id: String) {
        WorkoutStore.shared.deletePlan(id: id)
        onPlansChanged(WorkoutStore.shared.loadPlans())
    }
}

// MARK: - Weekly Plan Editor

struct PlanEditorView: View {
    let palette: ThemePalette
    let style: DesignStyle
    let onSave: (WorkoutPlan) -> Void
    let onDelete: () -> Void
    let onLibraryChanged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var plan: WorkoutPlan
    @State private var selectedWeekday: Weekday = .monday
    @State private var library: [LibraryExercise] = WorkoutStore.shared.loadLibrary()
    @State private var showPicker = false
    @State private var pendingExercise: LibraryExercise?
    @State private var editingTarget: EditorTarget?
    @State private var showRenameAlert = false
    @State private var renameText = ""
    @State private var confirmClearDay = false
    @State private var confirmDeletePlan = false
    @State private var draggingEntryKey: String?

    init(
        plan: WorkoutPlan,
        palette: ThemePalette,
        style: DesignStyle,
        onSave: @escaping (WorkoutPlan) -> Void,
        onDelete: @escaping () -> Void,
        onLibraryChanged: @escaping () -> Void
    ) {
        var normalized = plan
        normalized.normalizeDays()
        _plan = State(initialValue: normalized)
        self.palette = palette
        self.style = style
        self.onSave = onSave
        self.onDelete = onDelete
        self.onLibraryChanged = onLibraryChanged
    }

    private var dayIndex: Int {
        if let idx = plan.days.firstIndex(where: { $0.weekday == selectedWeekday }) {
            return idx
        }
        return 0
    }

    private var currentDay: WorkoutPlanDay {
        plan.days[dayIndex]
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                AtmosphericBackdrop(activeTab: .plans, palette: palette, style: style)

                VStack(spacing: 12) {
                    weekdaySelector
                        .padding(.horizontal, 16)
                        .padding(.top, 8)

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 12) {
                            dayHeader
                            dayTitleField
                            dayNoteField

                            if currentDay.entries.isEmpty {
                                emptyDayState
                            } else {
                                ForEach(WorkoutEntryHelpers.groups(from: currentDay.entries)) { group in
                                    WorkoutEntryGroupCard(
                                        group: group,
                                        palette: palette,
                                        style: style,
                                        isPlanMode: true,
                                        allowContextMenu: false,
                                        onSelect: {
                                            draggingEntryKey = nil
                                            editingTarget = EditorTarget(group: $0)
                                        },
                                        onRemove: { removeEntry(key: $0) }
                                    )
                                    .opacity(draggingEntryKey == group.id ? 0.35 : 1.0)
                                    .onDrag {
                                        draggingEntryKey = group.id
                                        return NSItemProvider(object: group.id as NSString)
                                    }
                                    .onDrop(
                                        of: [.text],
                                        delegate: EntryReorderDropDelegate(
                                            targetKey: group.id,
                                            entries: $plan.days[dayIndex].entries,
                                            draggingKey: $draggingEntryKey
                                        )
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 110)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }

                addButton
                    .padding(.bottom, 20)
            }
            .navigationTitle(plan.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Переименовать план", systemImage: "pencil") {
                            renameText = plan.name
                            showRenameAlert = true
                        }
                        if !currentDay.entries.isEmpty {
                            Button("Очистить день", systemImage: "eraser", role: .destructive) {
                                confirmClearDay = true
                            }
                        }
                        Divider()
                        Button("Удалить план", systemImage: "trash", role: .destructive) {
                            confirmDeletePlan = true
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Действия с планом")
                }
            }
            .alert("Переименовать план", isPresented: $showRenameAlert) {
                TextField("Название плана", text: $renameText)
                    .textInputAutocapitalization(.never)
                Button("Отмена", role: .cancel) {}
                Button("Сохранить") {
                    let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        plan.name = trimmed
                    }
                }
                .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .confirmationDialog(
                "Очистить \(selectedWeekday.title.lowercased())?",
                isPresented: $confirmClearDay,
                titleVisibility: .visible
            ) {
                Button("Очистить", role: .destructive) {
                    withAnimation(.spring(duration: 0.22)) {
                        plan.days[dayIndex].entries = []
                    }
                }
            } message: {
                Text("Все упражнения этого дня будут удалены из плана.")
            }
            .confirmationDialog(
                "Удалить план «\(plan.name)»?",
                isPresented: $confirmDeletePlan,
                titleVisibility: .visible
            ) {
                Button("Удалить", role: .destructive) {
                    onDelete()
                    dismiss()
                }
            } message: {
                Text("Расписание и упражнения внутри плана будут удалены. Прошлые тренировки сохранятся.")
            }
        }
        .onDrop(of: [.text], delegate: EntryReorderResetDropDelegate(draggingKey: $draggingEntryKey))
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                draggingEntryKey = nil
            }
        }
        .sheet(isPresented: $showPicker, onDismiss: openPendingExercise) {
            ExercisePickerSheet(
                library: $library,
                alreadyAdded: Set(currentDay.entries.map(\.key)),
                onGroupRenamed: { old, new in
                    for d in plan.days.indices {
                        for e in plan.days[d].entries.indices where plan.days[d].entries[e].muscleGroup == old {
                            plan.days[d].entries[e].muscleGroup = new
                        }
                    }
                },
                onGroupsChanged: {
                    library = WorkoutStore.shared.loadLibrary()
                    onLibraryChanged()
                }
            ) { picked in
                pendingExercise = picked
                showPicker = false
            }
            .preferredColorScheme(.dark)
        }
        .sheet(item: $editingTarget) { target in
            ExerciseEntryEditor(
                target: target,
                previousName: previousEntry(for: target)?.displayName,
                isPlanMode: true,
                libraryNotes: Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0.note) }),
                onSave: { saved, removed in
                    WorkoutEntryHelpers.applyEdits(saved: saved, removedKeys: removed, to: &plan.days[dayIndex].entries)
                }
            )
            .preferredColorScheme(.dark)
        }
        .onChange(of: plan) { _, newValue in
            onSave(newValue)
        }
        .onDisappear {
            draggingEntryKey = nil
            onLibraryChanged()
        }
    }

    // MARK: Subviews

    private var weekdaySelector: some View {
        HStack(spacing: 6) {
            ForEach(Weekday.allCases) { weekday in
                let isSelected = weekday == selectedWeekday
                let hasExercises = !plan.day(for: weekday).entries.isEmpty
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        draggingEntryKey = nil
                        selectedWeekday = weekday
                    }
                } label: {
                    VStack(spacing: 4) {
                        Text(weekday.shortTitle)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? .white : .white.opacity(0.66))
                        Circle()
                            .fill(hasExercises ? palette.primaryGlow : Color.clear)
                            .frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(isSelected ? palette.primaryGlow.opacity(0.30) : Color.white.opacity(0.06))
                    )
                    .overlay(
                        Capsule()
                            .stroke(
                                isSelected ? Color.white.opacity(0.45) : Color.white.opacity(0.14),
                                lineWidth: isSelected ? 1.0 : 0.8
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var dayHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(selectedWeekday.title)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private var dayTitleField: some View {
        HStack(spacing: 10) {
            Image(systemName: "tag")
                .foregroundStyle(palette.primaryGlow)
            TextField("Название дня (необязательно)", text: $plan.days[dayIndex].title)
                .textInputAutocapitalization(.never)
                .font(.system(size: 14))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))
    }

    private var dayNoteField: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "note.text")
                .foregroundStyle(palette.primaryGlow)
                .padding(.top, 2)
            TextField("Заметка к дню", text: $plan.days[dayIndex].note, axis: .vertical)
                .textInputAutocapitalization(.never)
                .lineLimit(1...4)
                .font(.system(size: 14))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))
    }

    private var emptyDayState: some View {
        VStack(spacing: 8) {
            Image(systemName: "bed.double")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
            Text("День отдыха")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Нажми +, чтобы добавить упражнения на этот день.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private var addButton: some View {
        Button {
            draggingEntryKey = nil
            library = WorkoutStore.shared.loadLibrary()
            showPicker = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(
                    LinearGradient(
                        colors: [palette.primaryGlow.opacity(0.55), palette.secondaryGlow.opacity(0.45)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Circle()
                )
                .overlay(Circle().stroke(Color.white.opacity(0.42), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Добавить упражнение")
    }

    // MARK: Actions

    private func previousEntry(for target: EditorTarget) -> WorkoutEntry? {
        let entries = currentDay.entries
        let index = entries.firstIndex { $0.key == target.entries.first?.key } ?? entries.count
        return index > 0 ? entries[index - 1] : nil
    }

    private func openPendingExercise() {
        guard let picked = pendingExercise else { return }
        pendingExercise = nil

        if let existingGroup = WorkoutEntryHelpers.groups(from: currentDay.entries).first(where: { group in
            group.entries.contains(where: { $0.key == picked.id })
        }) {
            editingTarget = EditorTarget(group: existingGroup)
            return
        }

        let entry = WorkoutEntry(
            key: picked.id,
            name: picked.name,
            sets: [],
            note: picked.note,
            unit: WeightUnit.kg,
            muscleGroup: picked.muscleGroup
        )
        editingTarget = EditorTarget(entry: entry, isNew: true)
    }

    private func removeEntry(key: String) {
        withAnimation(.spring(duration: 0.22)) {
            if let i = plan.days[dayIndex].entries.firstIndex(where: { $0.key == key }) {
                WorkoutEntryHelpers.removeEntry(at: i, from: &plan.days[dayIndex].entries)
            }
        }
    }
}
