import SwiftUI
import UniformTypeIdentifiers

extension SetCopyState {
    var outlineColor: Color {
        switch self {
        case .pending: return .red
        case .edited: return .green
        }
    }
}

// MARK: - Reusable Workout Entry Card

struct WorkoutEntryGroupCard: View {
    let group: WorkoutEntryGroup
    let palette: ThemePalette
    let style: DesignStyle
    var isPlanMode: Bool = false
    var allowContextMenu: Bool = true
    let onSelect: (WorkoutEntryGroup) -> Void
    let onRemove: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if group.entries.count > 1 {
                Label("Выполнялись вместе", systemImage: "link")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primaryGlow)
            }
            ForEach(group.entries, id: \.key) { entry in
                if entry.key != group.entries.first?.key { Divider() }
                entryCard(entry)
            }
        }
        .padding(16)
        .background(
            GlassCardSurface(
                cornerRadius: 22,
                palette: palette,
                style: style,
                accentTop: palette.primaryGlow,
                accentBottom: palette.tertiaryGlow,
                useLiveGlass: false
            )
        )
    }

    @ViewBuilder
    private func entryCard(_ entry: WorkoutEntry) -> some View {
        let button = Button {
            onSelect(group)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(entry.displayName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    if !entry.sets.isEmpty {
                        Text("подходов: \(entry.sets.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.4))
                }

                if !entry.sets.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        SetTableRow(number: "№", weight: "Вес", reps: "Повт.", rir: "RIR", dimWeight: isPlanMode)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                        ForEach(Array(entry.sets.enumerated()), id: \.offset) { idx, set in
                            let weightText = isPlanMode
                                ? "—"
                                : (set.weight > 0 ? "\(WorkoutStore.formatWeight(set.weight)) \(entry.unit)" : "—")
                            let repsText = (set.reps == 0 && set.partialReps == 0)
                                ? "—"
                                : (set.partialReps > 0 ? "\(set.reps):\(set.partialReps)" : String(set.reps))
                            SetTableRow(number: String(idx + 1),
                                        weight: weightText,
                                        reps: repsText,
                                        rir: set.rir.map(WorkoutStore.formatWeight) ?? "",
                                        dimWeight: isPlanMode)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(palette.primaryGlow)
                                .padding(.vertical, 3)
                                .overlay {
                                    if let state = set.copyState {
                                        RoundedRectangle(cornerRadius: 7).stroke(state.outlineColor, lineWidth: 1.4)
                                    }
                                }
                        }
                    }
                }

                if !entry.note.isEmpty {
                    Text(entry.note)
                        .font(.caption)
                        .italic()
                        .foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)

        if allowContextMenu {
            button.contextMenu {
                Button("Убрать", systemImage: "trash", role: .destructive) {
                    onRemove(entry.key)
                }
            }
        } else {
            button
        }
    }
}

struct EntryReorderDropDelegate: DropDelegate {
    let targetKey: String
    @Binding var entries: [WorkoutEntry]
    @Binding var draggingKey: String?

    func dropEntered(info: DropInfo) {
        guard let dragged = draggingKey, dragged != targetKey else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            _ = WorkoutEntryHelpers.moveGroup(draggedKey: dragged, toTargetKey: targetKey, in: &entries)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingKey = nil
        return true
    }
}

struct EntryReorderResetDropDelegate: DropDelegate {
    @Binding var draggingKey: String?

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingKey = nil
        return true
    }
}

// MARK: - Free Session Screen

struct FreeSessionView: View {
    static let dayId = "free"
    static let dayTitle = "Тренировка"

    let sessions: [WorkoutSession]
    let plans: [WorkoutPlan]
    let palette: ThemePalette
    let style: DesignStyle
    let onFinish: (WorkoutSession) -> Void
    /// Set when editing a saved past workout instead of a new one.
    let isEditingPast: Bool
    let onCopyPast: ((WorkoutSession) -> Void)?
    let onDeletePast: (() -> Void)?
    var onStoreDataChanged: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: WorkoutSession
    @State private var library: [LibraryExercise] = WorkoutStore.shared.loadLibrary()
    @State private var showPicker = false
    @State private var pendingExercise: LibraryExercise?
    @State private var editing: EditorTarget?
    @State private var confirmDiscard = false
    @State private var confirmPendingOnFinish = false
    @State private var locations: [String] = WorkoutStore.shared.loadLocations()
    @State private var showAddLocation = false
    @State private var newLocation = ""
    @State private var selectedPlanId: String?
    @State private var selectedWeekday: Weekday
    @State private var applySelectedPlanOnSave: Bool
    @State private var draggingEntryKey: String?

    init(
        sessions: [WorkoutSession],
        plans: [WorkoutPlan] = [],
        palette: ThemePalette,
        style: DesignStyle,
        editing existing: WorkoutSession? = nil,
        onDeletePast: (() -> Void)? = nil,
        onCopyPast: ((WorkoutSession) -> Void)? = nil,
        onStoreDataChanged: (() -> Void)? = nil,
        onFinish: @escaping (WorkoutSession) -> Void
    ) {
        self.isEditingPast = existing != nil
        self.onCopyPast = onCopyPast
        self.onDeletePast = onDeletePast
        self.onStoreDataChanged = onStoreDataChanged
        self.sessions = sessions
        self.plans = plans
        self.palette = palette
        self.style = style
        self.onFinish = onFinish

        let loadedDraft = existing == nil ? WorkoutStore.shared.loadActiveDraft() : nil

        let defaultPlanId: String?
        if let existing {
            if let existingPlanId = existing.planId, plans.contains(where: { $0.id == existingPlanId }) {
                defaultPlanId = existingPlanId
            } else {
                defaultPlanId = nil
            }
        } else if let draft = loadedDraft {
            if let draftPlanId = draft.planId, plans.contains(where: { $0.id == draftPlanId }) {
                defaultPlanId = draftPlanId
            } else {
                defaultPlanId = nil
            }
        } else {
            defaultPlanId = WorkoutStore.lastUsedPlanId(from: sessions, availablePlans: plans)
        }

        let defaultWeekday = (existing ?? loadedDraft)?.planWeekday ?? Weekday.today()

        let initial = existing ?? loadedDraft ?? WorkoutSession(
            id: UUID().uuidString,
            date: WorkoutDate.isoString(),
            dayId: Self.dayId,
            dayTitle: Self.dayTitle,
            note: "",
            entries: [],
            planId: defaultPlanId,
            planWeekday: defaultPlanId == nil ? nil : defaultWeekday
        )
        _session = State(initialValue: initial)
        _selectedPlanId = State(initialValue: defaultPlanId)
        _selectedWeekday = State(initialValue: defaultWeekday)
        _applySelectedPlanOnSave = State(initialValue: existing == nil && initial.entries.isEmpty && defaultPlanId != nil)
    }


    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                AtmosphericBackdrop(activeTab: .today, palette: palette, style: style)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        if !isEditingPast && !plans.isEmpty && (applySelectedPlanOnSave || session.entries.isEmpty) {
                            planPickerCard
                        } else if !plans.isEmpty {
                            planAssignmentRow
                        }
                        locationPicker
                        datePickerRow
                        sessionNoteField

                        if session.entries.isEmpty {
                            emptyState
                        } else {
                            ForEach(WorkoutEntryHelpers.groups(from: session.entries)) { group in
                                WorkoutEntryGroupCard(
                                    group: group,
                                    palette: palette,
                                    style: style,
                                    allowContextMenu: false,
                                    onSelect: {
                                        draggingEntryKey = nil
                                        editing = EditorTarget(group: $0)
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
                                        entries: $session.entries,
                                        draggingKey: $draggingEntryKey
                                    )
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 110)
                }
                .scrollDismissesKeyboard(.interactively)

                addButton
                    .padding(.bottom, 20)
            }
            .navigationTitle(isEditingPast ? WorkoutDate.displayDate(session.date) : Self.dayTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isEditingPast ? "Отмена" : "Закрыть") { dismiss() }
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Menu {
                        if let onCopyPast {
                            Button("Скопировать в сегодня", systemImage: "doc.on.doc") { onCopyPast(session) }
                                .disabled(session.entries.isEmpty)
                        }
                        Button("Удалить тренировку", systemImage: "trash", role: .destructive) {
                            confirmDiscard = true
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Действия с тренировкой")
                    Button("Сохранить", action: finish)
                        .disabled(session.entries.isEmpty && !canApplySelectedPlanDay)
                }
            }
            .confirmationDialog("Удалить эту тренировку?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Удалить", role: .destructive) {
                    if isEditingPast {
                        onDeletePast?()
                    } else {
                        WorkoutStore.shared.saveFreeSessionDraft(nil)
                    }
                    dismiss()
                }
            }
        }
        .onDrop(of: [.text], delegate: EntryReorderResetDropDelegate(draggingKey: $draggingEntryKey))
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                draggingEntryKey = nil
            }
        }
        .onDisappear {
            draggingEntryKey = nil
        }
        .sheet(isPresented: $showPicker, onDismiss: openPendingExercise) {
            ExercisePickerSheet(
                library: $library,
                alreadyAdded: Set(session.entries.map(\.key)),
                onGroupRenamed: { old, new in
                    for i in session.entries.indices where session.entries[i].muscleGroup == old {
                        session.entries[i].muscleGroup = new
                    }
                },
                onGroupsChanged: {
                    library = WorkoutStore.shared.loadLibrary()
                    onStoreDataChanged?()
                }
            ) { picked in
                pendingExercise = picked
                showPicker = false
            }
            .preferredColorScheme(.dark)
        }
        .sheet(item: $editing) { target in
            ExerciseEntryEditor(
                target: target,
                previousName: previousEntry(for: target)?.displayName,
                libraryNotes: Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0.note) }),
                onSave: { saved, removed in
                    WorkoutEntryHelpers.applyEdits(saved: saved, removedKeys: removed, to: &session.entries)
                }
            )
            .preferredColorScheme(.dark)
        }
        .alert("Новое место", isPresented: $showAddLocation) {
            TextField("Например, зал на Ленина", text: $newLocation)
                .textInputAutocapitalization(.never)
            Button("Отмена", role: .cancel) {}
            Button("Добавить") {
                if let added = WorkoutStore.shared.addLocation(newLocation) {
                    locations = WorkoutStore.shared.loadLocations()
                    session.location = added
                }
            }
        }
        .confirmationDialog(
            "Неотредактированных подходов: \(pendingSetCount)",
            isPresented: $confirmPendingOnFinish,
            titleVisibility: .visible
        ) {
            if dropsAllEntriesIfPendingRemoved {
                Button("Удалить тренировку", role: .destructive) {
                    deleteSessionAndDismiss()
                }
            } else {
                Button("Убрать их и сохранить", role: .destructive) {
                    commitFinish(dropPending: true)
                }
            }
            Button("Сохранить как есть") {
                commitFinish(dropPending: false)
            }
        } message: {
            Text(
                dropsAllEntriesIfPendingRemoved
                    ? "Все подходы скопированы и не менялись. Если убрать их, тренировка будет пустой."
                    : "Подходы с красной обводкой скопированы и не менялись."
            )
        }
        .onChange(of: selectedPlanId) { _, newValue in
            guard !isEditingPast && (applySelectedPlanOnSave || session.entries.isEmpty) else { return }
            applySelectedPlanOnSave = (newValue != nil)
            session.planId = newValue
            session.planWeekday = newValue == nil ? nil : selectedWeekday
        }
        .onChange(of: selectedWeekday) { _, newValue in
            guard !isEditingPast && applySelectedPlanOnSave && selectedPlanId != nil else { return }
            session.planId = selectedPlanId
            session.planWeekday = newValue
        }
        .onChange(of: session.entries.isEmpty) { _, isEmpty in
            guard !isEditingPast && isEmpty else { return }
            if let existingPlanId = session.planId, plans.contains(where: { $0.id == existingPlanId }) {
                selectedPlanId = existingPlanId
            } else {
                selectedPlanId = nil
            }
            if let existingWeekday = session.planWeekday {
                selectedWeekday = existingWeekday
            }
            applySelectedPlanOnSave = (selectedPlanId != nil)
        }
        .onChange(of: session) { _, newValue in
            guard !isEditingPast else { return }
            if newValue.isMeaningfulDraft {
                WorkoutStore.shared.saveFreeSessionDraft(newValue)
            } else {
                WorkoutStore.shared.saveFreeSessionDraft(nil)
            }
        }
    }

    // MARK: Subviews

    private var selectedPlan: WorkoutPlan? {
        guard let id = selectedPlanId else { return nil }
        return plans.first(where: { $0.id == id })
    }

    private var canApplySelectedPlanDay: Bool {
        guard !isEditingPast, applySelectedPlanOnSave, let plan = selectedPlan else { return false }
        return !plan.day(for: selectedWeekday).entries.isEmpty
    }

    private var planAssignmentRow: some View {
        let currentPlan = session.planId.flatMap { id in plans.first(where: { $0.id == id }) }
        let labelText: String = {
            guard let currentPlan else { return "Без плана" }
            if let weekday = session.planWeekday {
                return "\(currentPlan.name) · \(weekday.title)"
            }
            return currentPlan.name
        }()

        return Menu {
            Picker("План", selection: Binding(
                get: { currentPlan?.id },
                set: { newId in
                    session.planId = newId
                    if newId == nil {
                        session.planWeekday = nil
                    } else if session.planWeekday == nil {
                        session.planWeekday = Weekday.today()
                    }
                }
            )) {
                Text("Без плана").tag(String?.none)
                ForEach(plans) { plan in
                    Text(plan.name).tag(Optional(plan.id))
                }
            }
            if currentPlan != nil {
                Divider()
                Picker("День недели", selection: Binding(
                    get: { session.planWeekday ?? Weekday.today() },
                    set: { session.planWeekday = $0 }
                )) {
                    ForEach(Weekday.allCases) { weekday in
                        Text(weekday.title).tag(weekday)
                    }
                }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                    .foregroundStyle(palette.primaryGlow)
                VStack(alignment: .leading, spacing: 2) {
                    Text("План")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                    Text(labelText)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))
        }
    }

    private var planPickerCard: some View {
        let today = Weekday.today()
        return VStack(alignment: .leading, spacing: 12) {
            Menu {
                Picker("План", selection: $selectedPlanId) {
                    Text("Без плана").tag(String?.none)
                    ForEach(plans) { plan in
                        Text(plan.name).tag(Optional(plan.id))
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "calendar")
                        .foregroundStyle(palette.primaryGlow)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("План")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.6))
                        Text(selectedPlan?.name ?? "Без плана")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }

            if let plan = selectedPlan {
                let day = plan.day(for: selectedWeekday)

                HStack(spacing: 5) {
                    ForEach(Weekday.allCases) { weekday in
                        let isSelected = weekday == selectedWeekday
                        let isToday = weekday == today
                        let hasExercises = !plan.day(for: weekday).entries.isEmpty
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                selectedWeekday = weekday
                                applySelectedPlanOnSave = true
                            }
                        } label: {
                            VStack(spacing: 4) {
                                Text(weekday.shortTitle)
                                    .font(.system(size: 12, weight: (isSelected || isToday) ? .semibold : .medium))
                                    .foregroundStyle(
                                        isSelected
                                            ? .white
                                            : (isToday ? palette.primaryGlow : .white.opacity(hasExercises ? 0.82 : 0.45))
                                    )
                                Circle()
                                    .fill(hasExercises ? (isSelected ? Color.white : palette.primaryGlow) : Color.clear)
                                    .frame(width: 4.5, height: 4.5)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(isSelected ? palette.primaryGlow.opacity(0.32) : Color.white.opacity(0.05))
                            )
                            .overlay(
                                Capsule()
                                    .stroke(
                                        isToday
                                            ? palette.primaryGlow
                                            : (isSelected ? Color.white.opacity(0.45) : Color.white.opacity(0.12)),
                                        lineWidth: isToday ? 1.5 : 0.8
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(selectedWeekday.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        if selectedWeekday == today {
                            Text("Сегодня")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(palette.primaryGlow)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(palette.primaryGlow.opacity(0.16), in: Capsule())
                        }
                        Spacer(minLength: 4)
                        if !day.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(day.title)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.72))
                                .lineLimit(1)
                        }
                    }

                    if day.entries.isEmpty {
                        Text("День отдыха — упражнений нет")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.5))
                    } else {
                        Text(day.entries.map(\.displayName).joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.78))
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                        Text("Упражнений: \(day.entries.count)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))
    }

    private var locationPicker: some View {
        Menu {
            Picker("Место", selection: $session.location) {
                Text("Не указано").tag("")
                ForEach(locations, id: \.self) { place in
                    Text(place).tag(place)
                }
            }
            Divider()
            Button("Добавить место…", systemImage: "plus") {
                newLocation = ""
                showAddLocation = true
            }
            if !session.location.isEmpty && locations.contains(session.location) {
                Button("Удалить «\(session.location)» из списка", systemImage: "trash", role: .destructive) {
                    WorkoutStore.shared.deleteLocation(session.location)
                    locations = WorkoutStore.shared.loadLocations()
                    session.location = ""
                }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(palette.primaryGlow)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Место")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                    Text(session.location.isEmpty ? "Не указано" : session.location)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))
        }
    }

    private var dateBinding: Binding<Date> {
        Binding(
            get: { WorkoutDate.parseISO(session.date) ?? Date() },
            set: { session.date = WorkoutDate.isoString(from: $0) }
        )
    }

    private var datePickerRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "calendar")
                .foregroundStyle(palette.primaryGlow)
            Text("Дата")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            DatePicker("Дата тренировки", selection: dateBinding, displayedComponents: .date)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "ru_RU"))
                .tint(palette.primaryGlow)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))
    }

    private var sessionNoteField: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "note.text")
                .foregroundStyle(palette.primaryGlow)
                .padding(.top, 2)
            TextField("Заметка к тренировке", text: $session.note, axis: .vertical)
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

    private var emptyState: some View {
        VStack(spacing: 8) {
            if !isEditingPast && canApplySelectedPlanDay {
                Text("Нажми «Сохранить», чтобы создать тренировку по выбранному дню плана, или +, чтобы добавить упражнения вручную.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.62))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            } else {
                Image(systemName: "dumbbell")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
                Text("Упражнений пока нет")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text("Нажми +, чтобы добавить упражнение.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }

    private func previousEntry(for target: EditorTarget) -> WorkoutEntry? {
        let index = session.entries.firstIndex { $0.key == target.entries.first?.key } ?? session.entries.count
        return index > 0 ? session.entries[index - 1] : nil
    }

    private var addButton: some View {
        Button {
            draggingEntryKey = nil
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

    private func openPendingExercise() {
        guard let picked = pendingExercise else { return }
        pendingExercise = nil

        if let existingGroup = WorkoutEntryHelpers.groups(from: session.entries).first(where: { group in
            group.entries.contains(where: { $0.key == picked.id })
        }) {
            editing = EditorTarget(group: existingGroup)
            return
        }

        // Prefill one set with the last logged weight/reps for this exercise.
        let lastEntry = sessions
            .reverseChronological
            .compactMap { $0.entries.first(where: { $0.key == picked.id }) }
            .first
        let lastSet = lastEntry?.sets.last
        let firstSet = WorkoutSet(weight: lastSet?.weight ?? 0, reps: lastSet?.reps ?? 8)
        let entry = WorkoutEntry(
            key: picked.id,
            name: picked.name,
            sets: [firstSet],
            note: "",
            unit: lastEntry?.unit ?? WeightUnit.kg,
            muscleGroup: picked.muscleGroup
        )
        editing = EditorTarget(entry: entry, isNew: true)
    }

    private func removeEntry(key: String) {
        withAnimation(.spring(duration: 0.22)) {
            if let i = session.entries.firstIndex(where: { $0.key == key }) {
                WorkoutEntryHelpers.removeEntry(at: i, from: &session.entries)
            }
        }
    }

    private var pendingSetCount: Int {
        session.entries.reduce(0) { $0 + $1.sets.filter { $0.copyState == .pending }.count }
    }

    private var dropsAllEntriesIfPendingRemoved: Bool {
        session.entries.allSatisfy { entry in
            !entry.sets.isEmpty && entry.sets.allSatisfy { $0.copyState == .pending }
        }
    }

    private func deleteSessionAndDismiss() {
        if isEditingPast {
            onDeletePast?()
        } else {
            WorkoutStore.shared.saveFreeSessionDraft(nil)
        }
        dismiss()
    }

    private func finish() {
        guard !session.entries.isEmpty || canApplySelectedPlanDay else { return }
        if pendingSetCount > 0 {
            confirmPendingOnFinish = true
            return
        }
        commitFinish(dropPending: false)
    }

    /// Clears copy marks (and optionally drops untouched copied sets), merges plan day if selected, then saves.
    private func commitFinish(dropPending: Bool) {
        var result = session
        result.note = result.note.trimmingCharacters(in: .whitespacesAndNewlines)
        for i in result.entries.indices {
            if dropPending {
                result.entries[i].sets.removeAll { $0.copyState == .pending }
            }
            for j in result.entries[i].sets.indices {
                result.entries[i].sets[j].copyState = nil
            }
        }
        // Keep imported note-only exercises; remove only sets emptied by dropping pending copies.
        for i in result.entries.indices.reversed() where result.entries[i].sets.isEmpty && !session.entries[i].sets.isEmpty {
            WorkoutEntryHelpers.removeEntry(at: i, from: &result.entries)
        }

        if canApplySelectedPlanDay, let plan = selectedPlan {
            let day = plan.day(for: selectedWeekday)
            let manualByKey = Dictionary(result.entries.map { ($0.key, $0) }, uniquingKeysWith: { _, latest in latest })
            var merged = day.entries.map { entry -> WorkoutEntry in
                if var manual = manualByKey[entry.key] {
                    manual.linkedToPrevious = entry.linkedToPrevious
                    return manual
                }
                var copy = entry
                copy.sets = entry.sets.map {
                    var set = $0
                    set.copyState = nil
                    return set
                }
                return copy
            }
            var existingKeys = Set(merged.map(\.key))
            var lastAppendedIndex: Int? = nil
            for (idx, var entry) in result.entries.enumerated() {
                guard !existingKeys.contains(entry.key) else { continue }
                if entry.linkedToPrevious && lastAppendedIndex != idx - 1 {
                    entry.linkedToPrevious = false
                }
                merged.append(entry)
                existingKeys.insert(entry.key)
                lastAppendedIndex = idx
            }
            if !merged.isEmpty {
                merged[0].linkedToPrevious = false
            }
            result.entries = merged
            result.planId = plan.id
            result.planWeekday = selectedWeekday
            let trimmedDayNote = day.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if result.note.isEmpty && !trimmedDayNote.isEmpty {
                result.note = trimmedDayNote
            }
        }

        guard !result.entries.isEmpty else {
            deleteSessionAndDismiss()
            return
        }

        if !isEditingPast {
            WorkoutStore.shared.saveFreeSessionDraft(nil)
        }
        onFinish(result)
        dismiss()
    }
}

// MARK: - Exercise Picker

struct ExercisePickerSheet: View {
    @Binding var library: [LibraryExercise]
    let alreadyAdded: Set<String>
    var onGroupRenamed: ((String, String) -> Void)? = nil
    var onGroupsChanged: (() -> Void)? = nil
    let onPick: (LibraryExercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var showCreateForm = false

    var body: some View {
        NavigationStack {
            ExerciseLibraryList(
                library: $library,
                query: $query,
                showCreateForm: $showCreateForm,
                onGroupRenamed: onGroupRenamed,
                onGroupsChanged: onGroupsChanged,
                onSelect: { ex in
                    onPick(ex)
                }
            ) { ex in
                if alreadyAdded.contains(ex.id) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Добавить упражнение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showCreateForm = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Новое упражнение")
                }
            }
        }
    }
}

// MARK: - Exercise Entry Editor

struct EditorTarget: Identifiable {
    var id: String { entries.first?.key ?? "" }
    let entries: [WorkoutEntry]
    let isNew: Bool

    init(entry: WorkoutEntry, isNew: Bool) {
        self.entries = [entry]
        self.isNew = isNew
    }

    init(group: WorkoutEntryGroup) {
        self.entries = group.entries
        self.isNew = false
    }
}

private struct EditableSet: Identifiable {
    let id = UUID()
    var value: WorkoutSet
}

private struct EditableEntry: Identifiable {
    var id: String { original.key }
    let original: WorkoutEntry
    let libraryNote: String
    var sets: [EditableSet]
    var note: String
    var unit: String
    var linkedToPrevious: Bool

    init(entry: WorkoutEntry, libraryNote: String) {
        self.original = entry
        self.libraryNote = libraryNote
        self.sets = entry.sets.map { EditableSet(value: $0) }
        self.note = entry.note
        self.unit = entry.unit
        self.linkedToPrevious = entry.linkedToPrevious
    }
}

struct SetTableRow: View {
    let number, weight, reps, rir: String
    var dimWeight: Bool = false

    var body: some View {
        HStack(spacing: 3) {
            Text(number).frame(width: 24)
            Text(weight)
                .frame(maxWidth: .infinity)
                .opacity(dimWeight ? 0.32 : 1.0)
            Text(reps).frame(maxWidth: .infinity)
            Text(rir).frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 4)
    }
}

struct ExerciseEntryEditor: View {
    let previousName: String?
    let target: EditorTarget
    let isPlanMode: Bool
    let onSave: ([WorkoutEntry], [String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var items: [EditableEntry]
    @State private var removedKeys: [String] = []
    @State private var confirmingRemovalItem: EditableEntry?
    @FocusState private var focused: Bool

    init(
        target: EditorTarget,
        previousName: String?,
        isPlanMode: Bool = false,
        libraryNotes: [String: String] = [:],
        onSave: @escaping ([WorkoutEntry], [String]) -> Void
    ) {
        self.previousName = previousName
        self.target = target
        self.isPlanMode = isPlanMode
        self.onSave = onSave
        _items = State(initialValue: target.entries.map { entry in
            EditableEntry(entry: entry, libraryNote: libraryNotes[entry.key] ?? "")
        })
    }

    private var canSave: Bool {
        if isPlanMode { return true }
        guard !items.isEmpty else { return !removedKeys.isEmpty }
        return items.allSatisfy { !$0.sets.isEmpty || !$0.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var body: some View {
        NavigationStack {
            Form {
                ForEach($items) { $item in
                    let idx = items.firstIndex(where: { $0.id == item.id }) ?? 0
                    let isMulti = items.count > 1
                    let isLast = idx == items.count - 1
                    let linkTargetName = idx == 0 ? previousName : items[idx - 1].original.displayName
                    let trimmedNote = item.note.trimmingCharacters(in: .whitespacesAndNewlines)

                    Section {
                        Picker("Единицы", selection: $item.unit) {
                            ForEach(WeightUnit.all, id: \.self) { u in
                                Text(u).tag(u)
                            }
                        }
                        .pickerStyle(.segmented)
                        .disabled(isPlanMode)
                        .opacity(isPlanMode ? 0.32 : 1.0)
                        .blur(radius: isPlanMode ? 1.0 : 0)
                    } header: {
                        if isMulti {
                            HStack(spacing: 8) {
                                Text("\(idx + 1)")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .frame(width: 22, height: 22)
                                    .background(Color.white.opacity(0.16), in: Circle())
                                Text(item.original.displayName)
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                                HStack(spacing: 6) {
                                    Button {
                                        moveItem(from: idx, offset: -1)
                                    } label: {
                                        Image(systemName: "chevron.up")
                                            .font(.caption.weight(.semibold))
                                            .frame(width: 28, height: 28)
                                            .background(Color.white.opacity(idx == 0 ? 0.04 : 0.12), in: Circle())
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(idx == 0)
                                    .accessibilityLabel("Переместить выше")

                                    Button {
                                        moveItem(from: idx, offset: 1)
                                    } label: {
                                        Image(systemName: "chevron.down")
                                            .font(.caption.weight(.semibold))
                                            .frame(width: 28, height: 28)
                                            .background(Color.white.opacity(isLast ? 0.04 : 0.12), in: Circle())
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(isLast)
                                    .accessibilityLabel("Переместить ниже")
                                }
                            }
                            .textCase(nil)
                            .padding(.top, idx == 0 ? 0 : 12)
                            .padding(.bottom, 2)
                        }
                    }

                    Section {
                        ForEach(Array(zip(item.sets.indices, $item.sets)), id: \.1.id) { setIdx, binding in
                            SetRow(number: setIdx + 1, set: binding.value, isPlanMode: isPlanMode, focused: $focused)
                        }
                        .onDelete { item.sets.remove(atOffsets: $0) }

                        Button {
                            if isPlanMode {
                                if let last = item.sets.last?.value {
                                    item.sets.append(EditableSet(value: WorkoutSet(weight: 0, reps: last.reps, partialReps: 0, rir: last.rir)))
                                } else {
                                    item.sets.append(EditableSet(value: WorkoutSet(weight: 0, reps: 0, partialReps: 0, rir: nil)))
                                }
                            } else {
                                let copy = item.sets.last?.value ?? WorkoutSet(weight: 0, reps: 8)
                                item.sets.append(EditableSet(value: WorkoutSet(weight: copy.weight, reps: copy.reps, partialReps: 0, rir: copy.rir)))
                            }
                        } label: {
                            Label("Добавить подход", systemImage: "plus")
                        }
                    } header: {
                        SetColumnsHeader(unit: item.unit, isPlanMode: isPlanMode)
                    } footer: {
                        if isLast {
                            VStack(alignment: .leading, spacing: 6) {
                                if isPlanMode {
                                    Text("Вес в плане не задаётся. Подходы, повторения, RIR и комментарий — по желанию. Свайп влево по подходу удаляет его.")
                                } else {
                                    if items.contains(where: { $0.sets.contains(where: { $0.value.copyState != nil }) }) {
                                        Text("Красная обводка: скопированный подход, который ты ещё не трогал. Зелёная: уже отредактирован. Если подход сделан без изменений, нажми на его номер.")
                                    }
                                    Text("Повт.: полные повторения. Парт.: неполные (0, если не было). RIR: повторений в запасе. Свайп влево по подходу удаляет его.")
                                }
                            }
                        }
                    }

                    if let linkTargetName {
                        Section {
                            Toggle("Вместе с предыдущим", isOn: $item.linkedToPrevious)
                        } footer: {
                            Text(linkTargetName)
                        }
                    }

                    Section {
                        TextField("Заметки к упражнению", text: $item.note, axis: .vertical)
                            .textInputAutocapitalization(.never)
                            .lineLimit(2...6)
                            .focused($focused)
                    } header: {
                        Text("Комментарий")
                    } footer: {
                        if !item.libraryNote.isEmpty && trimmedNote != item.libraryNote {
                            Text("Из справочника: \(item.libraryNote)")
                        }
                    }

                    if !target.isNew {
                        Section {
                            Button("Убрать упражнение", role: .destructive) {
                                removeItem(id: item.id)
                            }
                        }
                    }
                }
            }
            .navigationTitle(items.count == 1 ? items[0].original.displayName : "Выполнялись вместе")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(target.isNew ? "Добавить" : "Сохранить") {
                        save()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") { focused = false }
                        .fontWeight(.semibold)
                }
            }
            .confirmationDialog(
                "Убрать «\(confirmingRemovalItem?.original.displayName ?? "")»?",
                isPresented: Binding(
                    get: { confirmingRemovalItem != nil },
                    set: { if !$0 { confirmingRemovalItem = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Убрать", role: .destructive) {
                    if let targetItem = confirmingRemovalItem {
                        removedKeys.append(targetItem.id)
                        confirmingRemovalItem = nil
                        onSave([], removedKeys)
                        dismiss()
                    }
                }
            }
        }
    }

    private func moveItem(from idx: Int, offset: Int) {
        let dest = idx + offset
        guard items.indices.contains(idx), items.indices.contains(dest) else { return }
        withAnimation(.spring(duration: 0.24)) {
            let headLink = items[0].linkedToPrevious
            items.swapAt(idx, dest)
            for i in items.indices {
                items[i].linkedToPrevious = (i == 0) ? headLink : true
            }
        }
    }

    private func removeItem(id: String) {
        if items.count <= 1 {
            confirmingRemovalItem = items.first(where: { $0.id == id })
            return
        }
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.spring(duration: 0.22)) {
            removedKeys.append(id)
            items.remove(at: idx)
            if idx == 0 && !items.isEmpty {
                items[0].linkedToPrevious = false
            }
        }
    }

    private func save() {
        focused = false
        var savedEntries: [WorkoutEntry] = []
        for (idx, item) in items.enumerated() {
            var entry = item.original
            entry.sets = item.sets.map {
                var s = $0.value
                if isPlanMode {
                    s.weight = 0
                } else {
                    let clamped = s.weight.isFinite ? min(SetRow.maxWeight, max(0, s.weight)) : 0
                    s.weight = (clamped * 100).rounded() / 100
                }
                s.reps = min(SetRow.maxReps, max(0, s.reps))
                s.partialReps = min(SetRow.maxReps, max(0, s.partialReps))
                return s
            }
            entry.note = item.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if idx == 0 {
                entry.linkedToPrevious = previousName != nil && item.linkedToPrevious
            } else {
                entry.linkedToPrevious = item.linkedToPrevious
            }
            entry.unit = item.unit
            savedEntries.append(entry)
        }
        onSave(savedEntries, removedKeys)
        dismiss()
    }
}

private struct SetColumnsHeader: View {
    let unit: String
    var isPlanMode: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            Text("#").frame(width: 18)
            Text(isPlanMode ? "Вес" : unit)
                .frame(maxWidth: .infinity)
                .opacity(isPlanMode ? 0.35 : 1.0)
            Text("Повт.").frame(maxWidth: .infinity)
            Text("Парт.").frame(maxWidth: .infinity)
            Text("RIR").frame(width: 64)
        }
        .font(.caption2.weight(.semibold))
        .textCase(nil)
    }
}

private struct SetRow: View {
    static let rirOptions: [Double] = [-1, -0.5, 0, 0.5, 1, 1.5, 2, 3]
    static let maxWeight: Double = 10_000
    static let maxReps: Int = 10_000

    let number: Int
    @Binding var set: WorkoutSet
    var isPlanMode: Bool = false
    var focused: FocusState<Bool>.Binding

    /// Any real change to a copied, untouched set marks it as edited.
    private var tracked: Binding<WorkoutSet> {
        Binding(
            get: { set },
            set: { newValue in
                guard newValue != set else { return }
                var v = newValue
                if v.copyState == .pending { v.copyState = .edited }
                set = v
            }
        )
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                switch set.copyState {
                case .pending: set.copyState = .edited
                case .edited: set.copyState = .pending
                case nil: break
                }
            } label: {
                Text("\(number)")
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(set.copyState?.outlineColor ?? .secondary)
                    .frame(width: 18, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(set.copyState == nil)

            if isPlanMode {
                Text("—")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .opacity(0.32)
                    .blur(radius: 1.5)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            } else {
                NumberField(value: tracked.weight, allowsDecimal: true, maxValue: Self.maxWeight, focused: focused)
            }

            NumberField(
                value: Binding(
                    get: { Double(set.reps) },
                    set: { tracked.wrappedValue.reps = Self.clampReps($0) }
                ),
                allowsDecimal: false,
                maxValue: Double(Self.maxReps),
                focused: focused
            )

            NumberField(
                value: Binding(
                    get: { Double(set.partialReps) },
                    set: { tracked.wrappedValue.partialReps = Self.clampReps($0) }
                ),
                allowsDecimal: false,
                maxValue: Double(Self.maxReps),
                focused: focused
            )

            Menu {
                Picker("RIR", selection: tracked.rir) {
                    Text("—").tag(Double?.none)
                    ForEach(Self.rirOptions, id: \.self) { r in
                        Text(WorkoutStore.formatWeight(r)).tag(Double?.some(r))
                    }
                }
            } label: {
                Text(set.rir.map { WorkoutStore.formatWeight($0) } ?? "—")
                    .font(.body.monospacedDigit())
                    .frame(width: 64, height: 34)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
        .padding(4)
        .overlay {
            if let state = set.copyState {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(state.outlineColor, lineWidth: 1.6)
            }
        }
    }

    private static func clampReps(_ raw: Double) -> Int {
        guard raw.isFinite else { return 0 }
        return Int(min(Double(maxReps), max(0, raw.rounded(.towardZero))))
    }
}

/// Text field bound to a non-negative number; sanitizes and clamps input as you type so values are never lost or crash.
private struct NumberField: View {
    @Binding var value: Double
    let allowsDecimal: Bool
    let maxValue: Double
    var focused: FocusState<Bool>.Binding

    @State private var text = ""

    var body: some View {
        TextField("0", text: $text)
            .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
            .multilineTextAlignment(.center)
            .font(.body.monospacedDigit())
            .focused(focused)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .onAppear {
                text = format(value)
            }
            .onChange(of: text) { _, newValue in
                let sanitized = sanitize(newValue)
                let normalized = sanitized.replacingOccurrences(of: ",", with: ".")
                let parsed = normalized.isEmpty ? 0 : (Double(normalized) ?? 0)
                if parsed > maxValue {
                    if value != maxValue { value = maxValue }
                    let cappedText = WorkoutStore.formatWeight(maxValue)
                    if text != cappedText { text = cappedText }
                } else {
                    if sanitized != newValue { text = sanitized }
                    if parsed != value { value = parsed }
                }
            }
            .onChange(of: value) { _, newValue in
                let normalized = text.replacingOccurrences(of: ",", with: ".")
                let currentParsed = normalized.isEmpty ? 0 : (Double(normalized) ?? 0)
                if currentParsed != newValue {
                    text = format(newValue)
                }
            }
    }

    private func format(_ number: Double) -> String {
        guard number.isFinite, number > 0 else { return "" }
        return WorkoutStore.formatWeight(min(maxValue, number))
    }

    private func sanitize(_ raw: String) -> String {
        var result = ""
        var hasSeparator = false
        for ch in raw {
            if ch.isASCII && ch.isNumber {
                result.append(ch)
            } else if allowsDecimal && !hasSeparator && (ch == "." || ch == ",") {
                hasSeparator = true
                result.append(ch)
            }
        }
        return result
    }
}
