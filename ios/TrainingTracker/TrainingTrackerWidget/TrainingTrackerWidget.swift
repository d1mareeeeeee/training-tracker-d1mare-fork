import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct WorkoutEntryTimeline: TimelineEntry {
    let date: Date
    let nextDay: WorkoutDay
    let plans: [ExercisePlan]
    let palette: ThemePalette
}

struct WorkoutProvider: TimelineProvider {
    func placeholder(in context: Context) -> WorkoutEntryTimeline {
        let program = WorkoutStore.defaultProgram
        let sessions = WorkoutStore.initialSessions
        let day = WorkoutStore.shared.nextDay(from: sessions, program: program)
        return WorkoutEntryTimeline(
            date: Date(),
            nextDay: day,
            plans: WorkoutStore.shared.buildPlan(for: day, sessions: sessions),
            palette: .iridescent
        )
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
        let program = WorkoutStore.shared.loadProgram()
        let sessions = WorkoutStore.shared.loadSessions()
        let day = WorkoutStore.shared.nextDay(from: sessions, program: program)
        let plans = WorkoutStore.shared.buildPlan(for: day, sessions: sessions)
        let palette = WorkoutStore.shared.loadPalette()
        return WorkoutEntryTimeline(date: Date(), nextDay: day, plans: plans, palette: palette)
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
                    Text("NEXT SPLIT")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.78))
                }
                Spacer()
                Text("\(entry.plans.count) ex")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.26), lineWidth: 0.7))
            }

            Text(entry.nextDay.title)
                .font(.system(size: family == .systemSmall ? 16 : 18, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)

            let limit = family == .systemSmall ? 3 : 4
            VStack(spacing: 4) {
                ForEach(entry.plans.prefix(limit)) { ex in
                    HStack {
                        Text(ex.name)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Text("\(WorkoutStore.formatWeight(ex.targetWeight)) \(ex.unit)")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                }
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
                    colors: [Color(red: 0.04, green: 0.06, blue: 0.10), Color(red: 0.02, green: 0.025, blue: 0.04)],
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
}

struct TrainingTrackerWidget: Widget {
    let kind: String = "TrainingTrackerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WorkoutProvider()) { entry in
            TrainingTrackerWidgetView(entry: entry)
        }
        .configurationDisplayName("Next Workout")
        .description("Shows your next split and target weights.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

#if canImport(ActivityKit) && !os(watchOS)
@available(iOS 17.0, *)
private struct RestCountdownText: View {
    let startDate: Date
    let endDate: Date
    let fontSize: CGFloat
    let width: CGFloat

    var body: some View {
        let lower = min(startDate, endDate)
        Text(timerInterval: lower...endDate, countsDown: true)
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(Color(red: 0.42, green: 0.80, blue: 0.98))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .multilineTextAlignment(.trailing)
            .frame(width: width, alignment: .trailing)
    }
}

@available(iOS 17.0, *)
private struct RestTimerLockScreenView: View {
    let context: ActivityViewContext<RestTimerAttributes>

    var body: some View {
        let lower = min(context.state.startDate, context.state.endDate)
        let accent = Color(red: 0.42, green: 0.80, blue: 0.98)

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text(context.state.exerciseName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .layoutPriority(1)

                Text("\(context.state.setsLogged)/\(context.state.targetSets)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.7))

                Spacer(minLength: 8)

                RestCountdownText(
                    startDate: context.state.startDate,
                    endDate: context.state.endDate,
                    fontSize: 24,
                    width: 72
                )
            }

            ProgressView(timerInterval: lower...context.state.endDate, countsDown: true)
                .labelsHidden()
                .tint(accent)
                .frame(height: 4)

            HStack(alignment: .center, spacing: 8) {
                Text("\(WorkoutStore.formatWeight(context.state.weight)) \(context.state.unit) × \(context.state.reps)")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.80))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 4)

                Button(intent: LogSetFromLiveActivityIntent()) {
                    Text("+1 Set")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(accent, in: Capsule())
                }
                .buttonStyle(.plain)

                Button(intent: AdjustRestTimerIntent(deltaSeconds: 15)) {
                    Text("+15s")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.15), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.7))
                }
                .buttonStyle(.plain)

                Button(intent: StopRestTimerIntent()) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.12), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

@available(iOS 17.0, *)
struct RestTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestTimerAttributes.self) { context in
            RestTimerLockScreenView(context: context)
                .activityBackgroundTint(Color(red: 0.04, green: 0.06, blue: 0.11).opacity(0.90))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.exerciseName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("\(WorkoutStore.formatWeight(context.state.weight)) \(context.state.unit) × \(context.state.reps) · \(context.state.setsLogged)/\(context.state.targetSets)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.78))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RestCountdownText(
                        startDate: context.state.startDate,
                        endDate: context.state.endDate,
                        fontSize: 22,
                        width: 68
                    )
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 8) {
                        Button(intent: LogSetFromLiveActivityIntent()) {
                            Label("+1 Set", systemImage: "plus.circle.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(Color(red: 0.42, green: 0.80, blue: 0.98), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button(intent: AdjustRestTimerIntent(deltaSeconds: 15)) {
                            Text("+15s")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Color.white.opacity(0.16), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)

                        Button(intent: StopRestTimerIntent()) {
                            Label("Stop", systemImage: "xmark")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.92))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.white.opacity(0.12), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color(red: 0.42, green: 0.80, blue: 0.98))
                    Text("\(context.state.setsLogged)/\(context.state.targetSets)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                }
            } compactTrailing: {
                let lower = min(context.state.startDate, context.state.endDate)
                Text(timerInterval: lower...context.state.endDate, countsDown: true)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color(red: 0.42, green: 0.80, blue: 0.98))
                    .lineLimit(1)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 46, alignment: .trailing)
            } minimal: {
                Image(systemName: "timer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(red: 0.42, green: 0.80, blue: 0.98))
            }
        }
    }
}
#endif

@main
struct TrainingTrackerWidgetBundle: WidgetBundle {
    var body: some Widget {
        TrainingTrackerWidget()
        #if canImport(ActivityKit) && !os(watchOS)
        RestTimerLiveActivity()
        #endif
    }
}
