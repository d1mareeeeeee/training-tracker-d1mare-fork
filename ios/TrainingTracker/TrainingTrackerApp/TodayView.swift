import SwiftUI

struct TodayView: View {
    let program: [WorkoutDay]
    let sessions: [WorkoutSession]
    @Binding var selectedDayId: String
    let palette: ThemePalette
    let style: DesignStyle
    let onStartWorkout: () -> Void
    let onSelectExercise: (ExercisePlan) -> Void
    let onEditProgram: () -> Void

    private var activeDay: WorkoutDay {
        program.first(where: { $0.id == selectedDayId })
            ?? program.first
            ?? WorkoutStore.defaultProgram[0]
    }

    private var daysSinceLast: Int {
        guard let last = sessions.sorted(by: { $0.date > $1.date }).first else { return 0 }
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        guard let date = df.date(from: last.date) else { return 0 }
        let cal = Calendar.current
        let startLast = cal.startOfDay(for: date)
        let startNow = cal.startOfDay(for: Date())
        return max(0, cal.dateComponents([.day], from: startLast, to: startNow).day ?? 0)
    }

    var body: some View {
        let day = activeDay
        let plan = WorkoutStore.shared.buildPlan(for: day, sessions: sessions)

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                heroCard(day: day)

                HStack {
                    Text("Plan & Target Weights")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.68))
                    Spacer()
                    Text("\(plan.count) exercises")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.48))
                }
                .padding(.horizontal, 4)
                .padding(.top, 2)

                ForEach(plan) { ex in
                    exerciseRow(ex)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
    }

    private func heroCard(day: WorkoutDay) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Next Split")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.68))
                    Text(day.title)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Text(daysSinceLast == 0 ? "Trained today" : "\(daysSinceLast)d rest")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.14), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.30), lineWidth: 0.9))

                    Button(action: onEditProgram) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.90))
                            .frame(width: 28, height: 28)
                            .background(Color.white.opacity(0.12), in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.28), lineWidth: 0.85))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Edit Days")
                }
            }

            if !day.shortNote.isEmpty {
                Text(day.shortNote)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.74))
            }

            daySelectorPills

            Button(action: onStartWorkout) {
                Text("Start Workout")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(ctaGradient, in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(style == .obsidianLens ? 0.30 : 0.42), lineWidth: 1))
            }
            .buttonStyle(.plain)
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

    @ViewBuilder
    private var daySelectorPills: some View {
        if program.count <= 3 {
            HStack(spacing: 6) {
                ForEach(program) { item in
                    dayPillButton(item, compactTitle: item.title.replacingOccurrences(of: " + ", with: "+"), stretch: true)
                }
            }
        } else {
            HorizontalEdgeFadeScrollView {
                HStack(spacing: 8) {
                    ForEach(program) { item in
                        dayPillButton(item, compactTitle: item.title, stretch: false)
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }

    private func dayPillButton(_ item: WorkoutDay, compactTitle: String, stretch: Bool) -> some View {
        let active = activeDay.id == item.id
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                selectedDayId = item.id
            }
        } label: {
            Text(compactTitle)
                .font(.system(size: 11.5, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(stretch ? 0.82 : 1.0)
                .fixedSize(horizontal: !stretch, vertical: false)
                .foregroundStyle(active ? Color.black : .white.opacity(0.76))
                .frame(maxWidth: stretch ? .infinity : nil)
                .padding(.horizontal, stretch ? 8 : 13)
                .padding(.vertical, 8)
                .background(Capsule().fill(active ? Color.white : Color.white.opacity(style == .obsidianLens ? 0.06 : 0.09)))
                .overlay(Capsule().stroke(Color.white.opacity(active ? 0 : 0.18), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func exerciseRow(_ ex: ExercisePlan) -> some View {
        Button {
            onSelectExercise(ex)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(ex.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white)
                    Text(ex.prevSummary)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.56))
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(WorkoutStore.formatWeight(ex.targetWeight)) \(ex.unit)")
                        .font(.system(size: 16, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white)
                    Text("\(ex.targetSets)×\(ex.targetReps) · \(ex.rationale)")
                        .font(.caption)
                        .foregroundStyle(palette.primaryGlow)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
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
        .buttonStyle(.plain)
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
}
