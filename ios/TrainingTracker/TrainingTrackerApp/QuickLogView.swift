import SwiftUI

struct QuickLogView: View {
    let day: WorkoutDay
    let plan: [ExercisePlan]
    let palette: ThemePalette
    let style: DesignStyle
    let timerManager: RestTimerManager
    @Binding var restDuration: Int
    @Binding var selectedExerciseId: String
    @Binding var weightInput: Double
    @Binding var repsInput: Int
    @Binding var selectedNoteTag: String
    @Binding var draftEntries: [WorkoutEntry]
    let onAddCustomWeight: (Double, String) -> Void
    let onRemoveCustomWeight: (Double, String) -> Void
    let onSaveDraft: () -> Void
    let onSaveSession: () -> Void

    @State private var compactText: String = ""
    @State private var showTimerDrum: Bool = false
    @State private var isEditingWeight: Bool = false
    @State private var weightEditText: String = ""

    @FocusState private var isWeightFieldFocused: Bool
    @FocusState private var isCompactFieldFocused: Bool

    private let noteTags = ["clean", "shallow", "cheating", "deloaded", "poor sleep"]
    private let quickReps = [6, 7, 8, 10, 12]

    private var currentExercise: ExercisePlan? {
        plan.first(where: { $0.id == selectedExerciseId }) ?? plan.first
    }

    var body: some View {
        let current = currentExercise

        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                mainComposerCard(current: current)
                currentSessionSection
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 112)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                if isEditingWeight {
                    Button("Done") {
                        commitWeightEdit(for: current)
                    }
                    .fontWeight(.semibold)
                } else {
                    Button("Done") {
                        isWeightFieldFocused = false
                        isCompactFieldFocused = false
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .onChange(of: restDuration) { _, newValue in
            WorkoutStore.shared.saveRestSeconds(newValue)
            if !timerManager.isRunning {
                timerManager.totalDuration = newValue
                timerManager.remainingSeconds = newValue
            }
        }
        .onChange(of: selectedExerciseId) { _, _ in
            if isEditingWeight {
                isEditingWeight = false
                isWeightFieldFocused = false
            }
        }
    }

    // MARK: - Main Composer Card

    private func mainComposerCard(current: ExercisePlan?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            headerRow(current: current)

            if showTimerDrum {
                restDurationPicker
            }

            exerciseMenu(current: current)

            if let cur = current {
                targetProgressionLine(cur)
            }

            weightStackCard(current: current)
            repsCard

            logSetButton(current: current)
            quickLineRow(current: current)
            noteTagsStrip
        }
        .padding(18)
        .background(
            GlassCardSurface(
                cornerRadius: 30,
                palette: palette,
                style: style,
                accentTop: palette.tertiaryGlow,
                accentBottom: palette.primaryGlow
            )
        )
    }

    // MARK: - Header & Rest Timer Controls

    private func headerRow(current: ExercisePlan?) -> some View {
        HStack(spacing: 8) {
            Text("Exercise")
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.68))

            Spacer()

            RestTimerHeaderControls(
                timerManager: timerManager,
                palette: palette,
                restDuration: restDuration,
                showTimerDrum: $showTimerDrum,
                onStart: { startRestTimer(for: current) }
            )
        }
    }

    private var restDurationPicker: some View {
        VStack(spacing: 4) {
            Text("Rest Timer Duration")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.65))
            Picker("Rest Seconds", selection: $restDuration) {
                ForEach(Array(stride(from: 30, through: 240, by: 15)), id: \.self) { sec in
                    Text("\(sec) sec").tag(sec)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 104)
        }
        .padding(10)
        .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 0.85))
    }

    // MARK: - Exercise Menu & Target

    private func exerciseMenu(current: ExercisePlan?) -> some View {
        Menu {
            ForEach(plan) { ex in
                Button {
                    selectedExerciseId = ex.id
                    withAnimation(.spring(duration: 0.22)) {
                        weightInput = ex.targetWeight
                        repsInput = ex.targetReps
                    }
                } label: {
                    if ex.id == current?.id {
                        Label(ex.name, systemImage: "checkmark")
                    } else {
                        Text(ex.name)
                    }
                }
            }
        } label: {
            HStack(spacing: 10) {
                Text(current?.name ?? "Select Exercise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.68))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.20), lineWidth: 0.85))
        }
    }

    private func targetProgressionLine(_ cur: ExercisePlan) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Target: \(WorkoutStore.formatWeight(cur.targetWeight)) \(cur.unit) × \(cur.targetReps) (\(cur.targetSets) sets) · \(cur.rationale)")
                .font(.caption.weight(.medium))
                .foregroundStyle(palette.primaryGlow)
                .fixedSize(horizontal: false, vertical: true)

            if cur.prevSummary != "No prior log" {
                Text("Last: \(cur.prevSummary)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.54))
                    .lineLimit(1)
            }
        }
    }

    // MARK: - Weight Stack Card

    private func weightStackCard(current: ExercisePlan?) -> some View {
        let unit = current?.unit ?? "kg"
        let savedWeights = (current?.savedWeights ?? []).sorted()

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Weight (\(unit))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.68))
                Spacer()
                Text(isEditingWeight ? "Enter exact weight" : "Tap value")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.46))
            }

            HStack(spacing: 12) {
                Button {
                    stepWeightDown(current: current)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.10), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.85))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                if isEditingWeight {
                    HStack(spacing: 6) {
                        TextField("0", text: $weightEditText)
                            .keyboardType(.decimalPad)
                            .focused($isWeightFieldFocused)
                            .multilineTextAlignment(.center)
                            .font(.system(size: 22, weight: .medium).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(minWidth: 72, maxWidth: 105)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(palette.primaryGlow.opacity(0.65), lineWidth: 1.0))

                        Button("OK") {
                            commitWeightEdit(for: current)
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.white, in: Capsule())
                        .buttonStyle(.plain)
                    }
                } else {
                    Button {
                        beginWeightEdit()
                    } label: {
                        Text(WorkoutStore.formatWeight(weightInput))
                            .font(.system(size: 26, weight: .regular).monospacedDigit())
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 4)

                Button {
                    stepWeightUp(current: current)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.10), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.85))
                }
                .buttonStyle(.plain)
            }

            HorizontalEdgeFadeScrollView(showsChevron: savedWeights.count > 4) {
                HStack(spacing: 6) {
                    ForEach(savedWeights, id: \.self) { w in
                        let active = abs(w - weightInput) < 0.05
                        Button {
                            withAnimation(.spring(duration: 0.18)) {
                                weightInput = w
                                isEditingWeight = false
                                isWeightFieldFocused = false
                            }
                        } label: {
                            Text(WorkoutStore.formatWeight(w))
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(active ? Color.black : .white.opacity(0.84))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(active ? Color.white : Color.white.opacity(0.08)))
                                .overlay(Capsule().stroke(Color.white.opacity(active ? 0 : 0.16), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if let ex = current {
                                Button(role: .destructive) {
                                    onRemoveCustomWeight(w, ex.id)
                                } label: {
                                    Label("Remove \(WorkoutStore.formatWeight(w)) \(unit)", systemImage: "trash")
                                }
                            }
                        }
                    }

                    Button {
                        beginWeightEdit()
                    } label: {
                        Image(systemName: "plus")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.20), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 1)
            }
        }
        .padding(13)
        .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 0.85))
    }

    // MARK: - Reps Card

    private var repsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text("Reps")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.68))

                Spacer()

                HStack(spacing: 14) {
                    Button {
                        withAnimation(.spring(duration: 0.18)) {
                            repsInput = max(1, repsInput - 1)
                        }
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.10), in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.85))
                    }
                    .buttonStyle(.plain)

                    Text("\(repsInput)")
                        .font(.system(size: 20, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(minWidth: 28)
                        .contentTransition(.numericText())

                    Button {
                        withAnimation(.spring(duration: 0.18)) {
                            repsInput += 1
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.10), in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.85))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                ForEach(quickReps, id: \.self) { r in
                    let active = repsInput == r
                    Button {
                        withAnimation(.spring(duration: 0.18)) {
                            repsInput = r
                        }
                    } label: {
                        Text("\(r)")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(active ? Color.black : .white.opacity(0.78))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7.5)
                            .background(Capsule().fill(active ? Color.white : Color.white.opacity(0.08)))
                            .overlay(Capsule().stroke(Color.white.opacity(active ? 0 : 0.15), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(13)
        .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 0.85))
    }

    // MARK: - Log Set & Quick Line & Note Tags

    private func logSetButton(current: ExercisePlan?) -> some View {
        Button {
            if isEditingWeight {
                commitWeightEdit(for: current)
            }
            guard let ex = current else { return }
            let roundedW = ((weightInput * 10).rounded() / 10)
            appendSet(ex: ex, w: roundedW, r: repsInput)

            if roundedW > 0, !ex.savedWeights.contains(where: { abs($0 - roundedW) < 0.05 }) {
                onAddCustomWeight(roundedW, ex.id)
            }
            onSaveDraft()
            startRestTimer(for: ex)
        } label: {
            Text("Log Set")
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13.5)
                .background(
                    LinearGradient(
                        colors: [palette.primaryGlow.opacity(0.46), palette.secondaryGlow.opacity(0.38)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .overlay(Capsule().stroke(Color.white.opacity(0.42), lineWidth: 0.95))
        }
        .buttonStyle(.plain)
    }

    private func quickLineRow(current: ExercisePlan?) -> some View {
        HStack(spacing: 8) {
            TextField("Quick line: 68 8 8 8 8", text: $compactText)
                .font(.subheadline.monospaced())
                .foregroundStyle(.white)
                .focused($isCompactFieldFocused)
                .submitLabel(.done)
                .onSubmit {
                    submitCompactLine(current: current)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))

            Button("Add") {
                submitCompactLine(current: current)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.24), lineWidth: 0.85))
            .buttonStyle(.plain)
        }
    }

    private var noteTagsStrip: some View {
        HorizontalEdgeFadeScrollView(showsChevron: true) {
            HStack(spacing: 6) {
                ForEach(noteTags, id: \.self) { tag in
                    let active = selectedNoteTag == tag
                    Button {
                        withAnimation(.spring(duration: 0.18)) {
                            selectedNoteTag = active ? "" : tag
                        }
                    } label: {
                        Text(tag)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(active ? Color.black : .white.opacity(0.78))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(active ? Color.white : Color.white.opacity(0.07)))
                            .overlay(Capsule().stroke(Color.white.opacity(active ? 0 : 0.16), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 1)
        }
    }

    // MARK: - Current Session Section

    @ViewBuilder
    private var currentSessionSection: some View {
        HStack {
            Text("Current Session")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.74))
            Spacer()
            if !draftEntries.isEmpty {
                let totalSets = draftEntries.reduce(0) { $0 + $1.sets.count }
                Text("\(totalSets) sets")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(.horizontal, 4)

        if draftEntries.isEmpty {
            Text("No sets logged yet.")
                .font(.caption.monospaced())
                .foregroundStyle(.white.opacity(0.52))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
        } else {
            ForEach(draftEntries, id: \.key) { entry in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text(
                            entry.sets
                                .map { "\(WorkoutStore.formatWeight($0.weight))×\($0.reps)" }
                                .joined(separator: "  ")
                            + (entry.note.isEmpty ? "" : " (\(entry.note))")
                        )
                        .font(.caption.monospaced())
                        .foregroundStyle(palette.primaryGlow)
                    }

                    Spacer()

                    Button {
                        removeLastSet(for: entry.key)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white.opacity(0.82))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.09), in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Undo last set for \(entry.name)")
                }
                .padding(14)
                .background(
                    GlassCardSurface(
                        cornerRadius: 20,
                        palette: palette,
                        style: style,
                        accentTop: palette.primaryGlow,
                        accentBottom: palette.secondaryGlow,
                        useLiveGlass: false
                    )
                )
            }

            Button(action: onSaveSession) {
                Text("Save Workout")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13.5)
                    .background(Color(red: 0.20, green: 0.83, blue: 0.60).opacity(0.28), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.38), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Helpers

    private func setsLoggedCount(for exerciseId: String) -> Int {
        draftEntries.first(where: { $0.key == exerciseId })?.sets.count ?? 0
    }

    private func startRestTimer(for ex: ExercisePlan?) {
        let exerciseId = ex?.id ?? selectedExerciseId
        let exerciseName = ex?.name ?? day.title
        let unit = ex?.unit ?? "kg"
        let targetSets = ex?.targetSets ?? 3
        let logged = setsLoggedCount(for: exerciseId)

        timerManager.start(
            duration: restDuration,
            dayId: day.id,
            dayTitle: day.title,
            exerciseId: exerciseId,
            exerciseName: exerciseName,
            weight: weightInput,
            unit: unit,
            reps: repsInput,
            setsLogged: logged,
            targetSets: targetSets
        )
    }

    private func stepWeightDown(current: ExercisePlan?) {
        let sorted = (current?.savedWeights ?? []).sorted()
        let currentRounded = (weightInput * 10).rounded() / 10
        let step = current?.step ?? 2.5

        withAnimation(.spring(duration: 0.2)) {
            if let prev = sorted.last(where: { $0 < currentRounded - 0.05 }) {
                weightInput = prev
            } else {
                weightInput = max(0, ((currentRounded - step) * 10).rounded() / 10)
            }
        }
    }

    private func stepWeightUp(current: ExercisePlan?) {
        let sorted = (current?.savedWeights ?? []).sorted()
        let currentRounded = (weightInput * 10).rounded() / 10
        let step = current?.step ?? 2.5

        withAnimation(.spring(duration: 0.2)) {
            if let next = sorted.first(where: { $0 > currentRounded + 0.05 }) {
                weightInput = next
            } else {
                weightInput = ((currentRounded + step) * 10).rounded() / 10
            }
        }
    }

    private func beginWeightEdit() {
        weightEditText = weightInput > 0 ? WorkoutStore.formatWeight(weightInput) : ""
        withAnimation(.spring(duration: 0.2)) {
            isEditingWeight = true
        }
        DispatchQueue.main.async {
            isWeightFieldFocused = true
        }
    }

    private func commitWeightEdit(for current: ExercisePlan?) {
        let normalized = weightEditText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")

        if let parsed = Double(normalized), parsed > 0 {
            let rounded = (parsed * 10).rounded() / 10
            withAnimation(.spring(duration: 0.2)) {
                weightInput = rounded
            }
            if let ex = current {
                onAddCustomWeight(rounded, ex.id)
            }
        }

        withAnimation(.spring(duration: 0.2)) {
            isEditingWeight = false
        }
        isWeightFieldFocused = false
    }

    private func submitCompactLine(current: ExercisePlan?) {
        guard let ex = current else { return }
        let parsed = parseCompactLine(compactText)
        guard !parsed.isEmpty else { return }

        var addedWeights: [Double] = []
        for s in parsed {
            let roundedW = (s.weight * 10).rounded() / 10
            appendSet(ex: ex, w: roundedW, r: s.reps)
            if roundedW > 0 && !ex.savedWeights.contains(where: { abs($0 - roundedW) < 0.05 }) && !addedWeights.contains(where: { abs($0 - roundedW) < 0.05 }) {
                addedWeights.append(roundedW)
            }
        }
        for w in addedWeights {
            onAddCustomWeight(w, ex.id)
        }
        onSaveDraft()
        compactText = ""
        isCompactFieldFocused = false
    }

    private func removeLastSet(for exerciseKey: String) {
        guard let idx = draftEntries.firstIndex(where: { $0.key == exerciseKey }) else { return }
        withAnimation(.spring(duration: 0.22)) {
            if !draftEntries[idx].sets.isEmpty {
                draftEntries[idx].sets.removeLast()
            }
            if draftEntries[idx].sets.isEmpty {
                draftEntries.remove(at: idx)
            }
        }
        onSaveDraft()
    }

    private func appendSet(ex: ExercisePlan, w: Double, r: Int) {
        if let idx = draftEntries.firstIndex(where: { $0.key == ex.id }) {
            draftEntries[idx].sets.append(WorkoutSet(weight: w, reps: r))
            if !selectedNoteTag.isEmpty && selectedNoteTag != "clean" {
                draftEntries[idx].note = selectedNoteTag
            }
        } else {
            let note = (selectedNoteTag.isEmpty || selectedNoteTag == "clean") ? "" : selectedNoteTag
            draftEntries.append(WorkoutEntry(key: ex.id, name: ex.name, sets: [WorkoutSet(weight: w, reps: r)], note: note))
        }
    }

    private func parseCompactLine(_ raw: String) -> [WorkoutSet] {
        let tokens = raw.replacingOccurrences(of: ",", with: " ").split(separator: " ").map(String.init)
        var sets: [WorkoutSet] = []
        var curW: Double?
        for tok in tokens {
            if let num = Double(tok) {
                if curW == nil || tok.contains(".") || num > 25 {
                    curW = num
                } else if let w = curW {
                    sets.append(WorkoutSet(weight: w, reps: Int(num)))
                }
            }
        }
        return sets
    }
}

private struct RestTimerHeaderControls: View {
    @ObservedObject var timerManager: RestTimerManager
    let palette: ThemePalette
    let restDuration: Int
    @Binding var showTimerDrum: Bool
    let onStart: () -> Void

    private func formattedCountdown(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%d:%02d", mins, secs)
    }

    var body: some View {
        HStack(spacing: 6) {
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    showTimerDrum.toggle()
                }
            } label: {
                Image(systemName: "dial.medium")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(showTimerDrum ? .white : .white.opacity(0.80))
                    .frame(width: 28, height: 28)
                    .background(
                        (showTimerDrum ? palette.primaryGlow.opacity(0.28) : Color.white.opacity(0.09)),
                        in: Circle()
                    )
                    .overlay(Circle().stroke(Color.white.opacity(showTimerDrum ? 0.36 : 0.18), lineWidth: 0.85))
            }
            .buttonStyle(.plain)

            if timerManager.isRunning {
                Text(formattedCountdown(timerManager.remainingSeconds))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(palette.primaryGlow.opacity(0.26), in: Capsule())
                    .overlay(Capsule().stroke(palette.primaryGlow.opacity(0.60), lineWidth: 0.9))
                    .contentTransition(.numericText())

                Button {
                    timerManager.addTime(15)
                } label: {
                    Text("+15s")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.12), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.85))
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.spring(duration: 0.2)) {
                        timerManager.stop()
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.white.opacity(0.88))
                        .frame(width: 26, height: 26)
                        .background(Color.white.opacity(0.11), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.85))
                }
                .buttonStyle(.plain)
            } else {
                Button(action: onStart) {
                    HStack(spacing: 4) {
                        Image(systemName: "timer")
                            .font(.system(size: 11, weight: .semibold))
                        Text("\(restDuration)s")
                            .font(.caption.monospacedDigit().weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.12), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.26), lineWidth: 0.9))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
