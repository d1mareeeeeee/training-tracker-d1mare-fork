import SwiftUI

extension SetCopyState {
    var outlineColor: Color {
        switch self {
        case .pending: return .red
        case .edited: return .green
        }
    }
}

// MARK: - Free Session Screen

struct FreeSessionView: View {
    static let dayId = "free"
    static let dayTitle = "Тренировка"

    let sessions: [WorkoutSession]
    let palette: ThemePalette
    let style: DesignStyle
    let onFinish: (WorkoutSession) -> Void
    /// Set when editing a saved past workout instead of a new one.
    let isEditingPast: Bool
    let onCopyPast: ((WorkoutSession) -> Void)?
    let onDeletePast: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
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

    init(
        sessions: [WorkoutSession],
        palette: ThemePalette,
        style: DesignStyle,
        editing existing: WorkoutSession? = nil,
        onDeletePast: (() -> Void)? = nil,
        onCopyPast: ((WorkoutSession) -> Void)? = nil,
        onFinish: @escaping (WorkoutSession) -> Void
    ) {
        self.isEditingPast = existing != nil
        self.onCopyPast = onCopyPast
        self.onDeletePast = onDeletePast
        self.sessions = sessions
        self.palette = palette
        self.style = style
        self.onFinish = onFinish

        let initial = existing ?? WorkoutStore.shared.loadFreeSessionDraft() ?? WorkoutSession(
            id: UUID().uuidString,
            date: WorkoutDate.isoString(),
            dayId: Self.dayId,
            dayTitle: Self.dayTitle,
            note: "",
            entries: []
        )
        _session = State(initialValue: initial)
    }


    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                AtmosphericBackdrop(activeTab: .today, palette: palette, style: style)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        locationPicker
                        datePickerRow
                        sessionNoteField

                        if session.entries.isEmpty {
                            emptyState
                        } else {
                            ForEach(entryGroups, id: \.startIndex) { group in
                                groupCard(group)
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
                    Button(isEditingPast ? "Сохранить" : "Завершить", action: finish)
                        .disabled(session.entries.isEmpty)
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
        .sheet(isPresented: $showPicker, onDismiss: openPendingExercise) {
            ExercisePickerSheet(library: $library, alreadyAdded: Set(session.entries.map(\.key))) { picked in
                pendingExercise = picked
                showPicker = false
            }
            .preferredColorScheme(.dark)
        }
        .sheet(item: $editing) { target in
            ExerciseEntryEditor(
                target: target,
                previousName: previousEntry(for: target)?.displayName,
                onSave: { saveEntry($0) },
                onDelete: target.isNew ? nil : { removeEntry(key: target.entry.key) }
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
        .onChange(of: session) { _, newValue in
            guard !isEditingPast else { return }
            WorkoutStore.shared.saveFreeSessionDraft(newValue)
        }
    }

    // MARK: Subviews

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
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private var entryGroups: [ArraySlice<WorkoutEntry>] {
        let entries = session.entries
        let starts = entries.indices.filter { $0 == 0 || !entries[$0].linkedToPrevious }
        return zip(starts, starts.dropFirst() + [entries.endIndex]).map { entries[$0..<$1] }
    }

    private func groupCard(_ group: ArraySlice<WorkoutEntry>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if group.count > 1 {
                Label("Выполнялись вместе", systemImage: "link")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.primaryGlow)
            }
            ForEach(group, id: \.key) { entry in
                if entry.key != group.first?.key { Divider() }
                entryCard(entry)
            }
        }
        .padding(16)
        .background(GlassCardSurface(cornerRadius: 22, palette: palette, style: style,
                                     accentTop: palette.primaryGlow, accentBottom: palette.tertiaryGlow,
                                     useLiveGlass: false))
    }

    private func previousEntry(for target: EditorTarget) -> WorkoutEntry? {
        let index = session.entries.firstIndex { $0.key == target.entry.key } ?? session.entries.count
        return index > 0 ? session.entries[index - 1] : nil
    }

    private func entryCard(_ entry: WorkoutEntry) -> some View {
        Button {
            editing = EditorTarget(entry: entry, isNew: false)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(entry.displayName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("подходов: \(entry.sets.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.55))
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.4))
                }

                if !entry.sets.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        SetTableRow(number: "№", weight: "Вес", reps: "Повт.", rir: "RIR")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                        ForEach(Array(entry.sets.enumerated()), id: \.offset) { idx, set in
                            SetTableRow(number: String(idx + 1),
                                        weight: set.weight > 0 ? "\(WorkoutStore.formatWeight(set.weight)) \(entry.unit)" : "—",
                                        reps: set.partialReps > 0 ? "\(set.reps):\(set.partialReps)" : String(set.reps),
                                        rir: set.rir.map(WorkoutStore.formatWeight) ?? "")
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
        .contextMenu {
            Button("Убрать", systemImage: "trash", role: .destructive) {
                removeEntry(key: entry.key)
            }
        }
    }

    private var addButton: some View {
        Button {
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

        if let existing = session.entries.first(where: { $0.key == picked.id }) {
            editing = EditorTarget(entry: existing, isNew: false)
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

    private func saveEntry(_ entry: WorkoutEntry) {
        if let idx = session.entries.firstIndex(where: { $0.key == entry.key }) {
            session.entries[idx] = entry
        } else {
            session.entries.append(entry)
        }
    }

    private func removeEntry(key: String) {
        withAnimation(.spring(duration: 0.22)) {
            if let i = session.entries.firstIndex(where: { $0.key == key }) {
                Self.removeEntry(at: i, from: &session.entries)
            }
        }
    }

    private static func removeEntry(at i: Int, from entries: inout [WorkoutEntry]) {
        if i + 1 < entries.count && !entries[i].linkedToPrevious {
            entries[i + 1].linkedToPrevious = false
        }
        entries.remove(at: i)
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
        guard !session.entries.isEmpty else { return }
        if pendingSetCount > 0 {
            confirmPendingOnFinish = true
            return
        }
        commitFinish(dropPending: false)
    }

    /// Clears copy marks (and optionally drops untouched copied sets), then saves.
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
            Self.removeEntry(at: i, from: &result.entries)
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

private struct ExercisePickerSheet: View {
    @Binding var library: [LibraryExercise]
    let alreadyAdded: Set<String>
    let onPick: (LibraryExercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            ExerciseLibraryList(library: $library, query: $query, onSelect: { ex in
                onPick(ex)
            }) { ex in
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
            }
        }
    }
}

// MARK: - Exercise Entry Editor

struct EditorTarget: Identifiable {
    var id: String { entry.key }
    let entry: WorkoutEntry
    let isNew: Bool
}

private struct EditableSet: Identifiable {
    let id = UUID()
    var value: WorkoutSet
}

private struct SetTableRow: View {
    let number, weight, reps, rir: String

    var body: some View {
        HStack(spacing: 3) {
            Text(number).frame(width: 24)
            Text(weight).frame(maxWidth: .infinity)
            Text(reps).frame(maxWidth: .infinity)
            Text(rir).frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 4)
    }
}

private struct ExerciseEntryEditor: View {
    let previousName: String?
    @State private var linkedToPrevious: Bool
    let target: EditorTarget
    let onSave: (WorkoutEntry) -> Void
    let onDelete: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var sets: [EditableSet]
    @State private var note: String
    @State private var unit: String
    @FocusState private var focused: Bool

    init(target: EditorTarget, previousName: String?, onSave: @escaping (WorkoutEntry) -> Void, onDelete: (() -> Void)?) {
        self.previousName = previousName
        _linkedToPrevious = State(initialValue: target.entry.linkedToPrevious)
        self.target = target
        self.onSave = onSave
        self.onDelete = onDelete
        _sets = State(initialValue: target.entry.sets.map { EditableSet(value: $0) })
        _note = State(initialValue: target.entry.note)
        _unit = State(initialValue: target.entry.unit)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Единицы", selection: $unit) {
                        ForEach(WeightUnit.all, id: \.self) { u in
                            Text(u).tag(u)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    ForEach(Array(zip(sets.indices, $sets)), id: \.1.id) { idx, binding in
                        SetRow(number: idx + 1, set: binding.value, focused: $focused)
                    }
                    .onDelete { sets.remove(atOffsets: $0) }

                    Button {
                        let copy = sets.last?.value ?? WorkoutSet(weight: 0, reps: 8)
                        sets.append(EditableSet(value: WorkoutSet(weight: copy.weight, reps: copy.reps, partialReps: 0, rir: copy.rir)))
                    } label: {
                        Label("Добавить подход", systemImage: "plus")
                    }
                } header: {
                    SetColumnsHeader(unit: unit)
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        if sets.contains(where: { $0.value.copyState != nil }) {
                            Text("Красная обводка: скопированный подход, который ты ещё не трогал. Зелёная: уже отредактирован. Если подход сделан без изменений, нажми на его номер.")
                        }
                        Text("Повт.: слева полные повторения, справа неполные (0, если не было). RIR: повторений в запасе. Свайп влево по подходу удаляет его.")
                    }
                }

                if let previousName {
                    Section {
                        Toggle("Вместе с предыдущим", isOn: $linkedToPrevious)
                    } footer: {
                        Text(previousName)
                    }
                }

                Section("Комментарий") {
                    TextField("Заметки к упражнению", text: $note, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .lineLimit(2...6)
                        .focused($focused)
                }

                if let onDelete {
                    Section {
                        Button("Убрать упражнение", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(target.entry.displayName)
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
                    .disabled(sets.isEmpty && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") { focused = false }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func save() {
        focused = false
        var entry = target.entry
        entry.sets = sets.map {
            var s = $0.value
            let clamped = s.weight.isFinite ? min(SetRow.maxWeight, max(0, s.weight)) : 0
            s.weight = (clamped * 100).rounded() / 100
            s.reps = min(SetRow.maxReps, max(0, s.reps))
            s.partialReps = min(SetRow.maxReps, max(0, s.partialReps))
            return s
        }
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.linkedToPrevious = previousName != nil && linkedToPrevious
        entry.unit = unit
        onSave(entry)
        dismiss()
    }
}

private struct SetColumnsHeader: View {
    let unit: String

    var body: some View {
        HStack(spacing: 8) {
            Text("#").frame(width: 18)
            Text(unit).frame(maxWidth: .infinity)
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            Text("Повт.").fixedSize().frame(width: 0).padding(.horizontal, -4)
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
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

            NumberField(value: tracked.weight, allowsDecimal: true, maxValue: Self.maxWeight, focused: focused)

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
