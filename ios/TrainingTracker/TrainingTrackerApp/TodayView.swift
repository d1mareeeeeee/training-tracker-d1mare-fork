import SwiftUI

struct TodayView: View {
    let sessions: [WorkoutSession]
    let hasDraft: Bool
    let palette: ThemePalette
    let style: DesignStyle
    var todayKey: String = WorkoutDate.isoString()
    let onNewSession: () -> Void
    let onEditSession: (WorkoutSession) -> Void
    private var sortedSessions: [WorkoutSession] {
        sessions.reverseChronological
    }

    private var daysSinceLast: Int? {
        sortedSessions.compactMap { WorkoutDate.daysSince($0.date) }.first
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                heroCard

                HStack {
                    Text("Прошлые тренировки")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.72))
                    Spacer()
                    Text("\(sortedSessions.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.horizontal, 4)
                .padding(.top, 4)

                if sortedSessions.isEmpty {
                    Text("Тренировок пока нет.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.horizontal, 4)
                } else {
                    ForEach(sortedSessions) { session in
                        sessionRow(session)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                Text("Готов к тренировке?")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(.white)

                Spacer(minLength: 8)

                if let days = daysSinceLast {
                    Text(days == 0 ? "Тренировка сегодня" : "Отдых \(days) дн.")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.14), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.30), lineWidth: 0.9))
                }
            }

            if hasDraft {
                Text("Есть незавершённая тренировка")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.primaryGlow)
            }

            Button(action: onNewSession) {
                Label(hasDraft ? "Продолжить тренировку" : "Новая тренировка", systemImage: hasDraft ? "play.fill" : "plus")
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

    private func sessionRow(_ session: WorkoutSession) -> some View {
        var seen = Set<String>()
        let groups = session.entries.compactMap(\.muscleGroup).filter { seen.insert($0).inserted }
        return Button {
            onEditSession(session)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(WorkoutDate.displayDate(session.date))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    if !session.location.isEmpty {
                        Label(session.location, systemImage: "mappin.and.ellipse")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.primaryGlow)
                    }
                    if !groups.isEmpty {
                        Text(groups.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.4))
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
