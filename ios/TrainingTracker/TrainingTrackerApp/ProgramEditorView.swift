import SwiftUI

struct ProgramEditorView: View {
    @Binding var program: [WorkoutDay]
    let palette: ThemePalette
    let style: DesignStyle
    let onSaveProgram: ([WorkoutDay]) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(program) { day in
                        NavigationLink {
                            if let dayBinding = bindingForDay(id: day.id) {
                                DayDetailEditorView(
                                    day: dayBinding,
                                    palette: palette,
                                    style: style
                                )
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(day.title.isEmpty ? "Untitled Day" : day.title)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("\(day.exercises.count) exercises" + (day.shortNote.isEmpty ? "" : " · \(day.shortNote)"))
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.62))
                                    .lineLimit(1)
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowBackground(editorRowBackground)
                    }
                    .onMove(perform: moveDays)
                    .onDelete(perform: deleteDays)
                    .deleteDisabled(program.count <= 1)
                } header: {
                    Text("Workout Days")
                        .foregroundStyle(.white.opacity(0.68))
                } footer: {
                    Text("Tap a day to edit exercises and weight stacks. Drag handles to reorder.")
                        .foregroundStyle(.white.opacity(0.50))
                }

                Section {
                    Button {
                        addDay()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(palette.primaryGlow)
                            Text("Add Day")
                                .fontWeight(.semibold)
                                .foregroundStyle(.white)
                        }
                    }
                    .listRowBackground(editorRowBackground)
                }
            }
            .scrollContentBackground(.hidden)
            .background(editorBackground)
            .navigationTitle("Program")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        onSaveProgram(program)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItem(placement: .primaryAction) {
                    EditButton()
                }
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: program) { _, updated in
            onSaveProgram(updated)
        }
        .onDisappear {
            onSaveProgram(program)
        }
    }

    private var editorBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.025, green: 0.035, blue: 0.065),
                    Color(red: 0.010, green: 0.015, blue: 0.030)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(palette.primaryGlow.opacity(style == .obsidianLens ? 0.08 : 0.16))
                .frame(width: 280, height: 280)
                .blur(radius: 60)
                .offset(x: -90, y: -240)
                .ignoresSafeArea()
        }
    }

    private var editorRowBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.06))
    }

    private func bindingForDay(id: String) -> Binding<WorkoutDay>? {
        guard let idx = program.firstIndex(where: { $0.id == id }) else { return nil }
        return Binding(
            get: {
                guard program.indices.contains(idx), program[idx].id == id else {
                    return program.first(where: { $0.id == id }) ?? WorkoutDay(id: id, title: "", shortNote: "", exercises: [])
                }
                return program[idx]
            },
            set: { updated in
                if let currentIdx = program.firstIndex(where: { $0.id == id }) {
                    program[currentIdx] = updated
                }
            }
        )
    }

    private func moveDays(from source: IndexSet, to destination: Int) {
        program.move(fromOffsets: source, toOffset: destination)
    }

    private func deleteDays(at offsets: IndexSet) {
        guard program.count > 1 else { return }
        let remainingCount = program.count - offsets.count
        guard remainingCount >= 1 else { return }
        program.remove(atOffsets: offsets)
    }

    private func addDay() {
        let nextIndex = program.count + 1
        let slug = UUID().uuidString.prefix(6).lowercased()
        let newDay = WorkoutDay(
            id: "day_\(slug)",
            title: "Day \(nextIndex)",
            shortNote: "4×8 compounds · 3×8 accessories",
            exercises: []
        )
        withAnimation(.spring(duration: 0.25)) {
            program.append(newDay)
        }
    }
}

// MARK: - Day Detail Editor

struct DayDetailEditorView: View {
    @Binding var day: WorkoutDay
    let palette: ThemePalette
    let style: DesignStyle

    @State private var showAddExerciseSheet: Bool = false

    var body: some View {
        List {
            Section {
                TextField("Day Title", text: $day.title)
                    .foregroundStyle(.white)
                    .listRowBackground(rowBackground)

                TextField("Session Note", text: $day.shortNote, axis: .vertical)
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(2...4)
                    .listRowBackground(rowBackground)
            } header: {
                Text("Day Details")
                    .foregroundStyle(.white.opacity(0.68))
            }

            Section {
                if day.exercises.isEmpty {
                    Text("No exercises yet. Tap Add Exercise below.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                        .listRowBackground(rowBackground)
                } else {
                    ForEach(day.exercises) { exercise in
                        NavigationLink {
                            if let exerciseBinding = bindingForExercise(id: exercise.id) {
                                ExerciseEditorView(
                                    exercise: exerciseBinding,
                                    palette: palette
                                )
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(exercise.name)
                                    .font(.system(size: 15.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("\(exercise.targetSets)×\(exercise.targetReps) · +\(WorkoutStore.formatWeight(exercise.step)) \(exercise.unit) · \(exercise.savedWeights.count) tiles")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(palette.primaryGlow)
                            }
                            .padding(.vertical, 3)
                        }
                        .listRowBackground(rowBackground)
                    }
                    .onMove(perform: moveExercises)
                    .onDelete(perform: deleteExercises)
                }
            } header: {
                Text("Exercises")
                    .foregroundStyle(.white.opacity(0.68))
            }

            Section {
                Button {
                    showAddExerciseSheet = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(palette.primaryGlow)
                        Text("Add Exercise")
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                    }
                }
                .listRowBackground(rowBackground)
            }
        }
        .scrollContentBackground(.hidden)
        .background(detailBackground)
        .navigationTitle(day.title.isEmpty ? "Edit Day" : day.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                EditButton()
            }
        }
        .sheet(isPresented: $showAddExerciseSheet) {
            AddExerciseSheet(palette: palette) { newExercise in
                withAnimation(.spring(duration: 0.25)) {
                    day.exercises.append(newExercise)
                }
            }
        }
    }

    private var detailBackground: some View {
        LinearGradient(
            colors: [
                Color(red: 0.025, green: 0.035, blue: 0.065),
                Color(red: 0.010, green: 0.015, blue: 0.030)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var rowBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.06))
    }

    private func bindingForExercise(id: String) -> Binding<ExerciseTemplate>? {
        guard let idx = day.exercises.firstIndex(where: { $0.id == id }) else { return nil }
        return Binding(
            get: {
                guard day.exercises.indices.contains(idx), day.exercises[idx].id == id else {
                    return day.exercises.first(where: { $0.id == id })
                        ?? ExerciseTemplate(id: id, name: "", targetSets: 3, targetReps: 8, step: 2.5, unit: "kg", savedWeights: [])
                }
                return day.exercises[idx]
            },
            set: { updated in
                if let currentIdx = day.exercises.firstIndex(where: { $0.id == id }) {
                    day.exercises[currentIdx] = updated
                }
            }
        )
    }

    private func moveExercises(from source: IndexSet, to destination: Int) {
        day.exercises.move(fromOffsets: source, toOffset: destination)
    }

    private func deleteExercises(at offsets: IndexSet) {
        day.exercises.remove(atOffsets: offsets)
    }
}

// MARK: - Existing Exercise Editor

struct ExerciseEditorView: View {
    @Binding var exercise: ExerciseTemplate
    let palette: ThemePalette

    @State private var stepText: String = ""
    @State private var newWeightText: String = ""

    var body: some View {
        List {
            Section {
                TextField("Exercise Name", text: $exercise.name)
                    .foregroundStyle(.white)
                    .listRowBackground(rowBackground)

                Stepper("Target Sets: \(exercise.targetSets)", value: $exercise.targetSets, in: 1...12)
                    .foregroundStyle(.white)
                    .listRowBackground(rowBackground)

                Stepper("Target Reps: \(exercise.targetReps)", value: $exercise.targetReps, in: 1...30)
                    .foregroundStyle(.white)
                    .listRowBackground(rowBackground)

                Picker("Unit", selection: $exercise.unit) {
                    Text("kg").tag("kg")
                    Text("lb").tag("lb")
                }
                .pickerStyle(.segmented)
                .listRowBackground(rowBackground)

                HStack {
                    Text("Progression Step (\(exercise.unit))")
                        .foregroundStyle(.white)
                    Spacer()
                    TextField("2.5", text: $stepText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(palette.primaryGlow)
                        .frame(width: 80)
                        .onChange(of: stepText) { _, val in
                            let normalized = val.replacingOccurrences(of: ",", with: ".")
                            if let parsed = Double(normalized), parsed > 0 {
                                exercise.step = (parsed * 10).rounded() / 10
                            }
                        }
                }
                .listRowBackground(rowBackground)
            } header: {
                Text("Parameters")
                    .foregroundStyle(.white.opacity(0.68))
            }

            Section {
                HStack(spacing: 10) {
                    TextField("Add weight (\(exercise.unit))", text: $newWeightText)
                        .keyboardType(.decimalPad)
                        .foregroundStyle(.white)

                    Button("Add") {
                        addWeightTile()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white, in: Capsule())
                    .buttonStyle(.plain)
                }
                .listRowBackground(rowBackground)

                if exercise.savedWeights.isEmpty {
                    Text("No weight tiles saved yet.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                        .listRowBackground(rowBackground)
                } else {
                    ForEach(exercise.savedWeights.sorted(), id: \.self) { weight in
                        HStack {
                            Text("\(WorkoutStore.formatWeight(weight)) \(exercise.unit)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.white)
                            Spacer()
                            Button(role: .destructive) {
                                removeWeightTile(weight)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                                    .foregroundStyle(.red.opacity(0.85))
                            }
                            .buttonStyle(.plain)
                        }
                        .listRowBackground(rowBackground)
                    }
                }
            } header: {
                Text("Saved Weight Stack")
                    .foregroundStyle(.white.opacity(0.68))
            }
        }
        .scrollContentBackground(.hidden)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.025, green: 0.035, blue: 0.065),
                    Color(red: 0.010, green: 0.015, blue: 0.030)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .navigationTitle(exercise.name.isEmpty ? "Edit Exercise" : exercise.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            stepText = WorkoutStore.formatWeight(exercise.step)
        }
    }

    private var rowBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.06))
    }

    private func addWeightTile() {
        let normalized = newWeightText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let parsed = Double(normalized), parsed > 0 else { return }
        let rounded = (parsed * 10).rounded() / 10
        if !exercise.savedWeights.contains(where: { abs($0 - rounded) < 0.05 }) {
            exercise.savedWeights = (exercise.savedWeights + [rounded]).sorted()
        }
        newWeightText = ""
    }

    private func removeWeightTile(_ weight: Double) {
        exercise.savedWeights.removeAll { abs($0 - weight) < 0.05 }
    }
}

// MARK: - Add Exercise Sheet

private struct AddExerciseSheet: View {
    let palette: ThemePalette
    let onAdd: (ExerciseTemplate) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var targetSets: Int = 4
    @State private var targetReps: Int = 8
    @State private var unit: String = "kg"
    @State private var stepText: String = "2.5"
    @State private var initialWeightsText: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Exercise") {
                    TextField("Name (e.g. Cable Fly)", text: $name)
                        .foregroundStyle(.white)

                    Stepper("Target Sets: \(targetSets)", value: $targetSets, in: 1...12)
                        .foregroundStyle(.white)

                    Stepper("Target Reps: \(targetReps)", value: $targetReps, in: 1...30)
                        .foregroundStyle(.white)

                    Picker("Unit", selection: $unit) {
                        Text("kg").tag("kg")
                        Text("lb").tag("lb")
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("Step (\(unit))")
                            .foregroundStyle(.white)
                        Spacer()
                        TextField("2.5", text: $stepText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(palette.primaryGlow)
                            .frame(width: 80)
                    }
                }
                .listRowBackground(Color.white.opacity(0.06))

                Section {
                    TextField("Optional: 40, 42.5, 45", text: $initialWeightsText)
                        .keyboardType(.numbersAndPunctuation)
                        .foregroundStyle(.white)
                } header: {
                    Text("Initial Weight Stack")
                } footer: {
                    Text("Comma-separated machine plate weights (optional).")
                }
                .listRowBackground(Color.white.opacity(0.06))
            }
            .scrollContentBackground(.hidden)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.025, green: 0.035, blue: 0.065),
                        Color(red: 0.010, green: 0.015, blue: 0.030)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        saveNewExercise()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func saveNewExercise() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let slugBase = trimmedName
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .prefix(3)
            .joined(separator: "_")
        let suffix = UUID().uuidString.prefix(4).lowercased()
        let id = slugBase.isEmpty ? "ex_\(suffix)" : "\(slugBase)_\(suffix)"

        let normalizedStep = stepText.replacingOccurrences(of: ",", with: ".")
        let step = max(0.5, ((Double(normalizedStep) ?? 2.5) * 10).rounded() / 10)

        let parsedWeights = parseInitialWeights(initialWeightsText)

        let template = ExerciseTemplate(
            id: id,
            name: trimmedName,
            targetSets: targetSets,
            targetReps: targetReps,
            step: step,
            unit: unit,
            savedWeights: parsedWeights
        )
        onAdd(template)
        dismiss()
    }

    private func parseInitialWeights(_ raw: String) -> [Double] {
        let tokens = raw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        var unique: [Double] = []
        for token in tokens {
            if let val = Double(token), val > 0 {
                let rounded = (val * 10).rounded() / 10
                if !unique.contains(where: { abs($0 - rounded) < 0.05 }) {
                    unique.append(rounded)
                }
            }
        }
        return unique.sorted()
    }
}
