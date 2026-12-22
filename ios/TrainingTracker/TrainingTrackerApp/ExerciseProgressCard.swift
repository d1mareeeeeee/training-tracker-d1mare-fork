import SwiftUI
import Charts

enum ProgressPeriod: Int, CaseIterable, Identifiable {
    case month1 = 1, month2 = 2, month3 = 3, month6 = 6, year = 12

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .month1: return "1 мес"
        case .month2: return "2 мес"
        case .month3: return "3 мес"
        case .month6: return "6 мес"
        case .year: return "Год"
        }
    }

    var startDate: Date {
        WorkoutDate.startOfPeriod(monthsBack: rawValue)
    }
}

/// One point per workout: the heaviest set (or highest reps for bodyweight) of the chosen exercise that day.
private struct ExercisePoint: Identifiable {
    let id: String
    let date: Date
    let weight: Double
    let reps: Int
    let partialReps: Int
    let unit: String

    var repsText: String {
        partialReps > 0 ? "\(reps):\(partialReps)" : "\(reps)"
    }
}

struct ExerciseProgressCard: View {
    let sessions: [WorkoutSession]
    let palette: ThemePalette
    let style: DesignStyle

    @State private var selectedKey: String = ""
    @State private var period: ProgressPeriod = .month3
    @State private var selectedPoint: ExercisePoint?

    /// Exercises that appear in at least one workout with non-empty sets, most recently trained first.
    private var exercises: [(key: String, name: String)] {
        var seen = Set<String>()
        var raw: [(key: String, name: String, unit: String)] = []
        for session in sessions.reverseChronological {
            for entry in session.entries where Self.hasLoggedSet(entry) && seen.insert(entry.key).inserted {
                raw.append((entry.key, entry.displayName, entry.unit))
            }
        }
        var nameCounts: [String: Int] = [:]
        for item in raw {
            nameCounts[item.name, default: 0] += 1
        }
        return raw.map { item in
            if (nameCounts[item.name] ?? 0) > 1 {
                return (item.key, "\(item.name) (\(item.unit))")
            }
            return (item.key, item.name)
        }
    }

    private static func hasLoggedSet(_ entry: WorkoutEntry) -> Bool {
        entry.sets.contains { $0.weight > 0 || $0.reps > 0 || $0.partialReps > 0 }
    }

    private var activeKey: String {
        exercises.contains(where: { $0.key == selectedKey }) ? selectedKey : (exercises.first?.key ?? "")
    }

    private var activeName: String {
        exercises.first(where: { $0.key == activeKey })?.name ?? "Выбери упражнение"
    }

    private var isWeightedExercise: Bool {
        sessions.contains { session in
            session.entries.contains { entry in
                entry.key == activeKey && entry.sets.contains { $0.weight > 0 }
            }
        }
    }

    private var displayUnit: String {
        let weighted = isWeightedExercise
        for session in sessions.reverseChronological {
            if let entry = session.entries.first(where: {
                $0.key == activeKey && (weighted ? $0.sets.contains { $0.weight > 0 } : Self.hasLoggedSet($0))
            }) {
                return entry.unit
            }
        }
        return WeightUnit.kg
    }

    private var pointData: (points: [ExercisePoint], converted: Bool, isWeighted: Bool) {
        let targetUnit = displayUnit
        let from = period.startDate
        let weighted = isWeightedExercise
        var converted = false
        var bestByDate: [String: ExercisePoint] = [:]

        for session in sessions.chronological {
            guard let date = WorkoutDate.parseISO(session.date), date >= from,
                  let entry = session.entries.first(where: { $0.key == activeKey }) else {
                continue
            }
            let eligibleSets = entry.sets.filter { set in
                weighted ? set.weight > 0 : (set.reps > 0 || set.partialReps > 0)
            }
            guard !eligibleSets.isEmpty else { continue }
            if weighted && entry.unit != targetUnit {
                converted = true
            }
            let topSet: WorkoutSet?
            if weighted {
                topSet = eligibleSets.max {
                    (WeightUnit.convert($0.weight, from: entry.unit, to: targetUnit), $0.reps, $0.partialReps)
                        < (WeightUnit.convert($1.weight, from: entry.unit, to: targetUnit), $1.reps, $1.partialReps)
                }
            } else {
                topSet = eligibleSets.max {
                    ($0.reps, $0.partialReps) < ($1.reps, $1.partialReps)
                }
            }
            guard let top = topSet else { continue }
            let weight = weighted ? WeightUnit.convert(top.weight, from: entry.unit, to: targetUnit) : 0
            let candidate = ExercisePoint(
                id: session.id,
                date: date,
                weight: weight,
                reps: top.reps,
                partialReps: top.partialReps,
                unit: targetUnit
            )
            if let existing = bestByDate[session.date] {
                if weighted {
                    if (candidate.weight, candidate.reps, candidate.partialReps) >= (existing.weight, existing.reps, existing.partialReps) {
                        bestByDate[session.date] = candidate
                    }
                } else {
                    if (candidate.reps, candidate.partialReps) >= (existing.reps, existing.partialReps) {
                        bestByDate[session.date] = candidate
                    }
                }
            } else {
                bestByDate[session.date] = candidate
            }
        }

        let sortedPoints = bestByDate.values.sorted { $0.date < $1.date }
        return (sortedPoints, converted, weighted)
    }

    var body: some View {
        let result = pointData
        let pts = result.points

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Прогресс по упражнению")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                Spacer()
                if result.isWeighted && result.converted && !pts.isEmpty {
                    Text("в \(displayUnit)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }

            if exercises.isEmpty {
                Text("Запиши тренировку, чтобы увидеть прогресс.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
            } else {
                exerciseMenu

                Picker("Период", selection: $period) {
                    ForEach(ProgressPeriod.allCases) { p in
                        Text(p.title).tag(p)
                    }
                }
                .pickerStyle(.segmented)

                summary(pts, isWeighted: result.isWeighted)

                if pts.isEmpty {
                    Text("Нет записей за этот период.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, minHeight: 160)
                } else {
                    chart(pts, isWeighted: result.isWeighted)
                }
            }
        }
        .padding(20)
        .background(
            GlassCardSurface(
                cornerRadius: 30,
                palette: palette,
                style: style,
                accentTop: palette.tertiaryGlow,
                accentBottom: palette.primaryGlow
            )
        )
        .onChange(of: period) { _, _ in selectedPoint = nil }
        .onChange(of: selectedKey) { _, _ in selectedPoint = nil }
        .onChange(of: sessions) { _, _ in selectedPoint = nil }
    }

    private var exerciseMenu: some View {
        Menu {
            Picker("Упражнение", selection: Binding(get: { activeKey }, set: { selectedKey = $0 })) {
                ForEach(exercises, id: \.key) { ex in
                    Text(ex.name).tag(ex.key)
                }
            }
        } label: {
            HStack(spacing: 10) {
                Text(activeName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.85))
        }
    }

    @ViewBuilder
    private func summary(_ pts: [ExercisePoint], isWeighted: Bool) -> some View {
        if let shown = selectedPoint ?? pts.last {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if isWeighted {
                    Text("\(WorkoutStore.formatWeight(shown.weight)) \(shown.unit) × \(shown.repsText)")
                        .font(.system(size: 22, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white)
                } else {
                    Text("\(shown.repsText) повт.")
                        .font(.system(size: 22, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white)
                }
                Text(WorkoutDate.shortMonthDay(shown.date))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                if selectedPoint == nil, let first = pts.first, pts.count > 1 {
                    if isWeighted {
                        let delta = shown.weight - first.weight
                        Text("\(delta >= 0 ? "+" : "−")\(WorkoutStore.formatWeight(abs(delta))) \(shown.unit)")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(delta >= 0 ? palette.primaryGlow : palette.secondaryGlow)
                    } else {
                        let delta = shown.reps - first.reps
                        Text("\(delta >= 0 ? "+" : "−")\(abs(delta)) повт.")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(delta >= 0 ? palette.primaryGlow : palette.secondaryGlow)
                    }
                }
            }
        }
    }

    private func chart(_ pts: [ExercisePoint], isWeighted: Bool) -> some View {
        let values = pts.map { isWeighted ? $0.weight : Double($0.reps) }
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let pad = isWeighted ? max(2.5, (hi - lo) * 0.15) : max(1.0, (hi - lo) * 0.15)

        return Chart {
            ForEach(pts) { p in
                let yVal = isWeighted ? p.weight : Double(p.reps)
                let yLabel = isWeighted ? "Вес" : "Повт."
                LineMark(x: .value("Дата", p.date), y: .value(yLabel, yVal))
                    .foregroundStyle(palette.primaryGlow)
                    .interpolationMethod(.monotone)
                PointMark(x: .value("Дата", p.date), y: .value(yLabel, yVal))
                    .foregroundStyle(p.id == selectedPoint?.id ? Color.white : palette.primaryGlow)
                    .symbolSize(p.id == selectedPoint?.id ? 90 : 36)
            }
        }
        .chartXScale(domain: period.startDate...max(Date(), pts.last?.date ?? Date()))
        .chartYScale(domain: max(0, lo - pad)...(hi + pad))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Color.white.opacity(0.08))
                AxisValueLabel {
                    if let d = value.as(Date.self) {
                        Text(WorkoutDate.shortMonthDay(d))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(Color.white.opacity(0.08))
                AxisValueLabel()
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .simultaneousGesture(
                        SpatialTapGesture()
                            .onEnded { value in
                                selectPoint(atX: value.location.x, proxy: proxy, geo: geo, pts: pts)
                            }
                    )
                    .gesture(
                        LongPressGesture(minimumDuration: 0.18)
                            .sequenced(before: DragGesture(minimumDistance: 0))
                            .onChanged { value in
                                if case .second(true, let drag?) = value {
                                    selectPoint(atX: drag.location.x, proxy: proxy, geo: geo, pts: pts)
                                }
                            }
                    )
            }
        }
        .frame(height: 180)
    }

    private func selectPoint(atX locationX: CGFloat, proxy: ChartProxy, geo: GeometryProxy, pts: [ExercisePoint]) {
        guard let plotFrame = proxy.plotFrame else { return }
        let x = locationX - geo[plotFrame].origin.x
        guard let date: Date = proxy.value(atX: x) else { return }
        selectedPoint = pts.min {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        }
    }
}
