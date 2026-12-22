import SwiftUI
import WidgetKit

struct WorkoutEntryTimeline: TimelineEntry {
    let date: Date
    let lastSession: WorkoutSession?
    let palette: ThemePalette
}

struct WorkoutProvider: TimelineProvider {
    func placeholder(in context: Context) -> WorkoutEntryTimeline {
        WorkoutEntryTimeline(date: Date(), lastSession: nil, palette: .iridescent)
    }

    func getSnapshot(in context: Context, completion: @escaping (WorkoutEntryTimeline) -> Void) {
        completion(loadTimelineEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WorkoutEntryTimeline>) -> Void) {
        let entry = loadTimelineEntry()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 4, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func loadTimelineEntry() -> WorkoutEntryTimeline {
        let all = WorkoutStore.shared.loadSessions().chronological
        let past = all.filter { WorkoutDate.daysSince($0.date) != nil }
        let lastLogged = past.last { session in
            session.entries.contains { entry in
                entry.sets.contains { $0.weight > 0 || $0.reps > 0 || $0.partialReps > 0 }
            }
        }
        let last = lastLogged ?? past.last ?? all.last
        let palette = WorkoutStore.shared.loadPalette()
        return WorkoutEntryTimeline(date: Date(), lastSession: last, palette: palette)
    }
}

struct TrainingTrackerWidgetView: View {
    @Environment(\.widgetFamily) var family
    var entry: WorkoutProvider.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(entry.palette.primaryGlow)
                        .frame(width: 6, height: 6)
                        .shadow(color: entry.palette.primaryGlow, radius: 4)
                    Text("ПОСЛЕДНЯЯ ТРЕНИРОВКА")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.78))
                }
                Spacer()
                if let session = entry.lastSession {
                    Text("\(session.entries.count) упр.")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.14), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.26), lineWidth: 0.7))
                }
            }

            if let session = entry.lastSession {
                Text(WorkoutDate.displayDate(session.date))
                    .font(.system(size: family == .systemSmall ? 14 : 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                let limit = family == .systemSmall ? 3 : 4
                VStack(spacing: 4) {
                    ForEach(Array(session.entries.prefix(limit).enumerated()), id: \.offset) { _, ex in
                        HStack {
                            Text(ex.displayName)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(.white.opacity(0.8))
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            let loggedSets = ex.sets.filter { $0.weight > 0 || $0.reps > 0 || $0.partialReps > 0 }
                            if let top = loggedSets.max(by: { ($0.weight, $0.reps, $0.partialReps) < ($1.weight, $1.reps, $1.partialReps) }) {
                                Text(Self.formatTopSet(top, unit: ex.unit))
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            } else {
                Text("Тренировок пока нет")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(
            ContainerRelativeShape()
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.45), Color.white.opacity(0.10), Color.white.opacity(0.24)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
        .containerBackground(for: .widget) {
            ZStack {
                LinearGradient(
                    colors: entry.palette.isMonochrome
                        ? [Color(white: 0.08), Color.black]
                        : [Color(red: 0.04, green: 0.06, blue: 0.10), Color(red: 0.02, green: 0.025, blue: 0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                GeometryReader { geo in
                    Circle()
                        .fill(RadialGradient(colors: [entry.palette.primaryGlow.opacity(0.45), .clear], center: .center, startRadius: 5, endRadius: geo.size.width * 0.45))
                        .frame(width: geo.size.width * 0.85, height: geo.size.width * 0.85)
                        .blur(radius: 26)
                        .position(x: geo.size.width * 0.18, y: geo.size.height * 0.20)

                    Circle()
                        .fill(RadialGradient(colors: [entry.palette.secondaryGlow.opacity(0.35), .clear], center: .center, startRadius: 5, endRadius: geo.size.width * 0.4))
                        .frame(width: geo.size.width * 0.75, height: geo.size.width * 0.75)
                        .blur(radius: 28)
                        .position(x: geo.size.width * 0.85, y: geo.size.height * 0.85)
                }
            }
        }
    }

    private static func formatTopSet(_ set: WorkoutSet, unit: String) -> String {
        let repsText = set.partialReps > 0 ? "\(set.reps):\(set.partialReps)" : "\(set.reps)"
        guard set.weight > 0 else { return "\(repsText) повт." }
        let weightText = WorkoutStore.formatWeight(set.weight)
        return unit == WeightUnit.lb ? "\(weightText) фнт×\(repsText)" : "\(weightText)×\(repsText)"
    }
}

struct TrainingTrackerWidget: Widget {
    let kind: String = "TrainingTrackerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WorkoutProvider()) { entry in
            TrainingTrackerWidgetView(entry: entry)
        }
        .configurationDisplayName("Последняя тренировка")
        .description("Показывает последнюю записанную тренировку.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct TrainingTrackerWidgetBundle: WidgetBundle {
    var body: some Widget {
        TrainingTrackerWidget()
    }
}
