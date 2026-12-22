import SwiftUI

// MARK: - Shared searchable library list

/// Searchable list of library exercises. Typing a name that doesn't exist
/// shows an "Add" row that saves the new exercise to the library.
struct ExerciseLibraryList<Trailing: View>: View {
    @Binding var library: [LibraryExercise]
    @Binding var query: String
    @State private var showNewExercise = false
    @State private var created: LibraryExercise?
    let onSelect: ((LibraryExercise) -> Void)?
    @ViewBuilder let trailing: (LibraryExercise) -> Trailing

    init(
        library: Binding<[LibraryExercise]>,
        query: Binding<String>,
        onSelect: ((LibraryExercise) -> Void)? = nil,
        @ViewBuilder trailing: @escaping (LibraryExercise) -> Trailing
    ) {
        _library = library
        _query = query
        self.onSelect = onSelect
        self.trailing = trailing
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var sorted: [LibraryExercise] {
        library.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    private var filtered: [LibraryExercise] {
        guard !trimmedQuery.isEmpty else { return sorted }
        return sorted.filter { $0.displayName.localizedCaseInsensitiveContains(trimmedQuery) }
    }

    private var hasExactMatch: Bool {
        library.contains { $0.displayName.compare(trimmedQuery, options: .caseInsensitive) == .orderedSame }
    }

    var body: some View {
        List {
            if !trimmedQuery.isEmpty && !hasExactMatch {
                Button {
                    showNewExercise = true
                } label: {
                    Label("Добавить «\(trimmedQuery)»", systemImage: "plus.circle.fill")
                }
            }

            if library.isEmpty && trimmedQuery.isEmpty {
                Text("Упражнений пока нет. Введи название в поиске, чтобы добавить.")
                    .foregroundStyle(.secondary)
            }

            ForEach(filtered) { ex in
                if let onSelect {
                    Button {
                        onSelect(ex)
                    } label: {
                        row(ex)
                    }
                } else {
                    row(ex)
                }
            }
        }
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Найти или добавить упражнение"
        )
        .textInputAutocapitalization(.never)
        .sheet(isPresented: $showNewExercise, onDismiss: {
            if let exercise = created {
                created = nil
                library = WorkoutStore.shared.loadLibrary()
                query = ""
                onSelect?(exercise)
            }
        }) {
            ExerciseForm(name: trimmedQuery) { created = $0 }
                .preferredColorScheme(.dark)
        }
    }

    private func row(_ ex: LibraryExercise) -> some View {
        HStack {
            Text(ex.displayName)
                .foregroundStyle(.primary)
            Spacer()
            trailing(ex)
        }
    }
}

// MARK: - Exercises Tab

struct ExercisesView: View {
    private enum ExerciseFormTarget: Identifiable {
        case create(String)
        case edit(LibraryExercise)

        var id: String {
            switch self {
            case .create(let initialName): return "create:\(initialName)"
            case .edit(let ex): return "edit:\(ex.id)"
            }
        }
    }

    let palette: ThemePalette
    let style: DesignStyle
    let libraryVersion: Int
    /// Called after a rename or group change so the caller can reload sessions and widgets.
    let onLibraryChanged: () -> Void

    @State private var library: [LibraryExercise] = WorkoutStore.shared.loadLibrary()
    @State private var query = ""
    @State private var formTarget: ExerciseFormTarget?
    @State private var deleting: LibraryExercise?
    @State private var showGroupsSheet = false
    @FocusState private var searchFocused: Bool

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filtered: [LibraryExercise] {
        let sorted = library.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        guard !trimmedQuery.isEmpty else { return sorted }
        return sorted.filter { $0.displayName.localizedCaseInsensitiveContains(trimmedQuery) }
    }

    private var hasExactMatch: Bool {
        library.contains { $0.displayName.compare(trimmedQuery, options: .caseInsensitive) == .orderedSame }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                searchBar

                if !trimmedQuery.isEmpty && !hasExactMatch {
                    Button {
                        formTarget = .create(trimmedQuery)
                    } label: {
                        Label("Добавить «\(trimmedQuery)»", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.primaryGlow)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if library.isEmpty {
                    Text("Упражнений пока нет. Нажми + или введи название в поиске.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                        .padding(.top, 6)
                }

                ForEach(filtered) { ex in
                    row(ex)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $formTarget) { target in
            switch target {
            case .create(let initialName):
                ExerciseForm(name: initialName, onGroupsChanged: reloadAll) { _ in
                    library = WorkoutStore.shared.loadLibrary()
                    if !initialName.isEmpty { query = "" }
                    onLibraryChanged()
                }
                .preferredColorScheme(.dark)
            case .edit(let ex):
                ExerciseForm(name: ex.name, exercise: ex, onGroupsChanged: reloadAll) { _ in
                    library = WorkoutStore.shared.loadLibrary()
                    onLibraryChanged()
                }
                .preferredColorScheme(.dark)
            }
        }
        .sheet(isPresented: $showGroupsSheet) {
            MuscleGroupsSheet {
                reloadAll()
            }
            .preferredColorScheme(.dark)
        }
        .confirmationDialog(
            "Удалить «\(deleting?.displayName ?? "")»?",
            isPresented: Binding(
                get: { deleting != nil },
                set: { if !$0 { deleting = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Удалить", role: .destructive) {
                if let ex = deleting {
                    WorkoutStore.shared.deleteLibraryExercise(id: ex.id)
                    library = WorkoutStore.shared.loadLibrary()
                }
                deleting = nil
            }
        } message: {
            Text("Записи в прошлых тренировках сохранятся.")
        }
        .onAppear {
            library = WorkoutStore.shared.loadLibrary()
        }
        .onChange(of: libraryVersion) { _, _ in
            library = WorkoutStore.shared.loadLibrary()
        }
    }

    private func reloadAll() {
        library = WorkoutStore.shared.loadLibrary()
        onLibraryChanged()
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.white.opacity(0.55))
                TextField("Найти или добавить упражнение", text: $query)
                    .textInputAutocapitalization(.never)
                    .foregroundStyle(.white)
                    .focused($searchFocused)
                    .submitLabel(.done)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))

            Button {
                showGroupsSheet = true
            } label: {
                Image(systemName: "tag")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.08), in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 0.85))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Группы мышц")

            Button {
                formTarget = .create("")
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.12), in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.26), lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Добавить упражнение")
        }
    }

    private func row(_ ex: LibraryExercise) -> some View {
        HStack(spacing: 10) {
            Text(ex.displayName)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
            Spacer(minLength: 8)
            Menu {
                Button("Изменить", systemImage: "pencil") {
                    formTarget = .edit(ex)
                }
                Button("Удалить", systemImage: "trash", role: .destructive) {
                    deleting = ex
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(
            GlassCardSurface(
                cornerRadius: 18,
                palette: palette,
                style: style,
                accentTop: palette.primaryGlow,
                accentBottom: palette.tertiaryGlow,
                useLiveGlass: false
            )
        )
    }
}

private struct ExerciseForm: View {
    let exercise: LibraryExercise?
    let onGroupsChanged: (() -> Void)?
    let onSave: (LibraryExercise) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var group: String?
    @State private var groups = WorkoutStore.shared.loadMuscleGroups()
    @State private var addingGroup = false
    @State private var newGroup = ""
    @State private var showManageGroups = false
    @State private var duplicateAlert = false

    init(
        name: String,
        exercise: LibraryExercise? = nil,
        onGroupsChanged: (() -> Void)? = nil,
        onSave: @escaping (LibraryExercise) -> Void
    ) {
        self.exercise = exercise
        self.onGroupsChanged = onGroupsChanged
        self.onSave = onSave
        _name = State(initialValue: exercise?.name ?? name)
        _group = State(initialValue: exercise?.muscleGroup)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Название упражнения", text: $name)
                    .textInputAutocapitalization(.never)
                Menu {
                    Picker("Группа мышц", selection: $group) {
                        Text("Не указана").tag(String?.none)
                        ForEach(groups, id: \.self) { value in
                            Text(value).tag(Optional(value))
                        }
                    }
                    Divider()
                    Button("Добавить группу…", systemImage: "plus") {
                        newGroup = ""
                        addingGroup = true
                    }
                    if !groups.isEmpty {
                        Button("Управление группами…", systemImage: "slider.horizontal.3") {
                            showManageGroups = true
                        }
                    }
                } label: {
                    LabeledContent("Группа мышц", value: group ?? "Не указана")
                }
            }
            .navigationTitle(exercise == nil ? "Новое упражнение" : "Изменить упражнение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(exercise == nil ? "Добавить" : "Сохранить", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("Новая группа мышц", isPresented: $addingGroup) {
                TextField("Например, грудь", text: $newGroup)
                    .textInputAutocapitalization(.never)
                Button("Отмена", role: .cancel) {}
                Button("Добавить") {
                    if let added = WorkoutStore.shared.addMuscleGroup(newGroup) {
                        groups = WorkoutStore.shared.loadMuscleGroups()
                        group = added
                    }
                }
                .disabled(newGroup.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .alert("Дубликат упражнения", isPresented: $duplicateAlert) {
                Button("ОК", role: .cancel) {}
            } message: {
                Text("Упражнение с таким названием и группой мышц уже существует.")
            }
            .sheet(isPresented: $showManageGroups) {
                MuscleGroupsSheet {
                    groups = WorkoutStore.shared.loadMuscleGroups()
                    if let current = group, !groups.contains(current) {
                        group = WorkoutStore.shared.loadLibrary()
                            .first(where: { $0.id == exercise?.id })?.muscleGroup
                    }
                    onGroupsChanged?()
                }
                .preferredColorScheme(.dark)
            }
        }
    }

    private func save() {
        let store = WorkoutStore.shared
        if let exercise {
            guard store.renameLibraryExercise(id: exercise.id, to: name, muscleGroup: group) else {
                duplicateAlert = true
                return
            }
            guard let updated = store.loadLibrary().first(where: { $0.id == exercise.id }) else { return }
            onSave(updated)
        } else if let created = store.addLibraryExercise(named: name, muscleGroup: group) {
            onSave(created)
        }
        dismiss()
    }
}

private struct MuscleGroupsSheet: View {
    let onChange: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var groups: [String] = WorkoutStore.shared.loadMuscleGroups()
    @State private var adding = false
    @State private var newName = ""
    @State private var renamingGroup: String?
    @State private var renameText = ""
    @State private var deletingGroup: String?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if groups.isEmpty {
                    Text("Групп мышц пока нет.")
                        .foregroundStyle(.secondary)
                }
                ForEach(groups, id: \.self) { group in
                    HStack {
                        Text(group)
                        Spacer()
                        Menu {
                            Button("Переименовать", systemImage: "pencil") {
                                renameText = group
                                renamingGroup = group
                            }
                            Button("Удалить", systemImage: "trash", role: .destructive) {
                                deletingGroup = group
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Группы мышц")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Добавить", systemImage: "plus") {
                        newName = ""
                        adding = true
                    }
                }
            }
            .alert("Новая группа мышц", isPresented: $adding) {
                TextField("Например, грудь", text: $newName)
                    .textInputAutocapitalization(.never)
                Button("Отмена", role: .cancel) {}
                Button("Добавить") {
                    if WorkoutStore.shared.addMuscleGroup(newName) != nil {
                        groups = WorkoutStore.shared.loadMuscleGroups()
                        onChange()
                    }
                }
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .alert("Переименовать группу", isPresented: Binding(
                get: { renamingGroup != nil },
                set: { if !$0 { renamingGroup = nil } }
            )) {
                TextField("Новое название", text: $renameText)
                    .textInputAutocapitalization(.never)
                Button("Отмена", role: .cancel) { renamingGroup = nil }
                Button("Сохранить") {
                    if let old = renamingGroup {
                        if WorkoutStore.shared.renameMuscleGroup(from: old, to: renameText) {
                            groups = WorkoutStore.shared.loadMuscleGroups()
                            onChange()
                        } else {
                            errorMessage = "Группа с таким названием уже существует или имя пустое."
                        }
                    }
                    renamingGroup = nil
                }
                .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .confirmationDialog(
                "Удалить группу «\(deletingGroup ?? "")»?",
                isPresented: Binding(
                    get: { deletingGroup != nil },
                    set: { if !$0 { deletingGroup = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Удалить", role: .destructive) {
                    if let group = deletingGroup {
                        WorkoutStore.shared.deleteMuscleGroup(group)
                        groups = WorkoutStore.shared.loadMuscleGroups()
                        onChange()
                    }
                    deletingGroup = nil
                }
            } message: {
                Text("Группа будет убрана у упражнений в библиотеке. Записи в прошлых тренировках сохранятся.")
            }
            .alert("Группы мышц", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("ОК", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }
}
