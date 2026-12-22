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
        let cal = Calendar.current
        let start = cal.date(byAdding: .month, value: -rawValue, to: Date()) ?? Date()
        return cal.startOfDay(for: start)
    }
}

/// One point per workout: the heaviest set of the chosen exercise that day.
private struct ExercisePoint: Identifiable {
    let id: String
    let date: Date
    let weight: Double
    let reps: Int
    let unit: String
}

struct ExerciseProgressCard: View {
    let sessions: [WorkoutSession]
    let palette: ThemePalette
    let style: DesignStyle

    @State private var selectedKey: String = ""
    @State private var period: ProgressPeriod = .month3
    @State private var selectedPoint: ExercisePoint?

    /// Exercises that appear in at least one workout, most recently trained first.
    private var exercises: [(key: String, name: String)] {
        var seen = Set<String>()
        var result: [(key: String, name: String)] = []
        for session in sessions.reverseChronological {
            for entry in session.entries where !entry.sets.isEmpty && seen.insert(entry.key).inserted {
                result.append((entry.key, entry.displayName))
            }
        }
        return result
    }

    private var activeKey: String {
        exercises.contains(where: { $0.key == selectedKey }) ? selectedKey : (exercises.first?.key ?? "")
    }

    private var activeName: String {
        exercises.first(where: { $0.key == activeKey })?.name ?? "Выбери упражнение"
    }

    private var displayUnit: String {
        for session in sessions.reverseChronological {
            if let entry = session.entries.first(where: { $0.key == activeKey && !$0.sets.isEmpty }) {
                return entry.unit
            }
        }
        return WeightUnit.kg
    }

    private var pointData: (points: [ExercisePoint], converted: Bool) {
        let targetUnit = displayUnit
        let from = period.startDate
        var converted = false
        var bestByDate: [String: ExercisePoint] = [:]

        for session in sessions.chronological {
            guard let date = WorkoutDate.parseISO(session.date), date >= from,
                  let entry = session.entries.first(where: { $0.key == activeKey }),
                  !entry.sets.isEmpty else {
                continue
            }
            if entry.unit != targetUnit {
                converted = true
            }
            guard let top = entry.sets.max(by: {
                (WeightUnit.convert($0.weight, from: entry.unit, to: targetUnit), $0.reps)
                    < (WeightUnit.convert($1.weight, from: entry.unit, to: targetUnit), $1.reps)
            }) else { continue }
            let weight = WeightUnit.convert(top.weight, from: entry.unit, to: targetUnit)
            let candidate = ExercisePoint(id: session.id, date: date, weight: weight, reps: top.reps, unit: targetUnit)
            if let existing = bestByDate[session.date] {
                if (candidate.weight, candidate.reps) >= (existing.weight, existing.reps) {
                    bestByDate[session.date] = candidate
                }
            } else {
                bestByDate[session.date] = candidate
            }
        }

        let sortedPoints = bestByDate.values.sorted { $0.date < $1.date }
        return (sortedPoints, converted)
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
                if result.converted && !pts.isEmpty {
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

                summary(pts)

                if pts.isEmpty {
                    Text("Нет записей за этот период.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, minHeight: 160)
                } else {
                    chart(pts)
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
    private func summary(_ pts: [ExercisePoint]) -> some View {
        if let shown = selectedPoint ?? pts.last {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(WorkoutStore.formatWeight(shown.weight)) \(shown.unit) × \(shown.reps)")
                    .font(.system(size: 22, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.white)
                Text(WorkoutDate.shortMonthDay(shown.date))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                if selectedPoint == nil, let first = pts.first, pts.count > 1 {
                    let delta = shown.weight - first.weight
                    Text("\(delta >= 0 ? "+" : "−")\(WorkoutStore.formatWeight(abs(delta))) \(shown.unit)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(delta >= 0 ? palette.primaryGlow : palette.secondaryGlow)
                }
            }
        }
    }

    private func chart(_ pts: [ExercisePoint]) -> some View {
        let weights = pts.map(\.weight)
        let lo = weights.min() ?? 0
        let hi = weights.max() ?? 0
        let pad = max(2.5, (hi - lo) * 0.15)

        return Chart {
            ForEach(pts) { p in
                LineMark(x: .value("Дата", p.date), y: .value("Вес", p.weight))
                    .foregroundStyle(palette.primaryGlow)
                    .interpolationMethod(.monotone)
                PointMark(x: .value("Дата", p.date), y: .value("Вес", p.weight))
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
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard let plotFrame = proxy.plotFrame else { return }
                                let x = value.location.x - geo[plotFrame].origin.x
                                guard let date: Date = proxy.value(atX: x) else { return }
                                selectedPoint = pts.min {
                                    abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
                                }
                            }
                    )
            }
        }
        .frame(height: 180)
    }
}
