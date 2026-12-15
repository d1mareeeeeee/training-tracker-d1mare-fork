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
    let palette: ThemePalette
    let style: DesignStyle
    /// Called after a rename so the caller can reload sessions (names change there too).
    let onLibraryChanged: () -> Void

    @State private var library: [LibraryExercise] = WorkoutStore.shared.loadLibrary()
    @State private var query = ""
    @State private var showForm = false
    @State private var editing: LibraryExercise?
    @State private var deleting: LibraryExercise?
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
                        editing = nil
                        showForm = true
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
        .sheet(isPresented: $showForm) {
            ExerciseForm(name: trimmedQuery, exercise: editing) { _ in
                library = WorkoutStore.shared.loadLibrary()
                if editing == nil { query = "" }
                onLibraryChanged()
            }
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
                editing = nil
                showForm = true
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
                    editing = ex
                    showForm = true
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
    let onSave: (LibraryExercise) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var group: String?
    @State private var groups = WorkoutStore.shared.loadMuscleGroups()
    @State private var addingGroup = false
    @State private var newGroup = ""

    init(name: String, exercise: LibraryExercise? = nil, onSave: @escaping (LibraryExercise) -> Void) {
        self.exercise = exercise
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
        }
    }

    private func save() {
        let store = WorkoutStore.shared
        if let exercise {
            store.renameLibraryExercise(id: exercise.id, to: name, muscleGroup: group)
            guard let updated = store.loadLibrary().first(where: { $0.id == exercise.id }) else { return }
            onSave(updated)
        } else if let created = store.addLibraryExercise(named: name, muscleGroup: group) {
            onSave(created)
        }
        dismiss()
    }
}
