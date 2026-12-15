import SwiftUI

struct TodayView: View {
    let sessions: [WorkoutSession]
    let palette: ThemePalette
    let style: DesignStyle
    let onNewSession: () -> Void
    let onEditSession: (WorkoutSession) -> Void
    private var sortedSessions: [WorkoutSession] {
        sessions.sorted { $0.date > $1.date }
    }

    private var daysSinceLast: Int? {
        guard let last = sortedSessions.first,
              let date = Self.parseDate(last.date) else { return nil }
        let cal = Calendar.current
        return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: Date())).day ?? 0)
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

            Button(action: onNewSession) {
                Label("Новая тренировка", systemImage: "plus")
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
                    Text(Self.displayDate(session.date))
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

    static func parseDate(_ raw: String) -> Date? {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: raw)
    }

    /// "2026-12-15" -> "вт, 15 дек. 2026"
    static func displayDate(_ raw: String) -> String {
        guard let date = parseDate(raw) else { return raw }
        let df = DateFormatter()
        df.locale = Locale(identifier: "ru_RU")
        df.dateFormat = "EEE, d MMM yyyy"
        return df.string(from: date)
    }
}
