import SwiftUI

struct ProgressViewScreen: View {
    let sessions: [WorkoutSession]
    let palette: ThemePalette
    let style: DesignStyle
    var todayKey: String = WorkoutDate.isoString()
    let onQuickLog: () -> Void
    let onEditSession: (WorkoutSession) -> Void

    private var sorted: [WorkoutSession] {
        sessions.chronological
    }

    private var volumeSessions: [WorkoutSession] {
        let past = sorted.filter { WorkoutDate.daysSince($0.date) != nil }
        let nonZero = past.filter { $0.totalVolumeKg > 0 }
        return nonZero.isEmpty ? past : nonZero
    }

    private var lastVolumeTons: String {
        guard let last = volumeSessions.last else { return "0.0" }
        return String(format: "%.1f", last.totalVolumeKg / 1000.0)
    }

    private var volumeDelta: String {
        guard volumeSessions.count >= 2 else { return "—" }
        let last = volumeSessions[volumeSessions.count - 1].totalVolumeKg
        let prev = volumeSessions[volumeSessions.count - 2].totalVolumeKg
        guard prev > 0 else { return "—" }
        let pct = Int(((last - prev) / prev * 100).rounded())
        return "\(pct >= 0 ? "+" : "")\(pct)%"
    }

    private var daysRest: Int? {
        sorted.reversed().compactMap { WorkoutDate.daysSince($0.date) }.first
    }

    private var sessionsThisWeek: Int {
        countSessions(daysBackStart: 0, daysBackEndExclusive: 7)
    }

    private var sessionsPriorWeek: Int {
        countSessions(daysBackStart: 7, daysBackEndExclusive: 14)
    }

    private var weeklyDeltaLabel: String {
        let current = sessionsThisWeek
        let prior = sessionsPriorWeek
        if prior > 0 {
            let pct = Int(((Double(current - prior) / Double(prior)) * 100).rounded())
            return "\(pct >= 0 ? "+" : "")\(pct)%"
        }
        if current == 0 {
            return "0%"
        }
        return "+\(current) за нед."
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                VolumeCurveCard(
                    sessions: sorted,
                    palette: palette,
                    style: style,
                    onTapArrow: onQuickLog
                )

                ExerciseProgressCard(
                    sessions: sessions,
                    palette: palette,
                    style: style
                )

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 10
                ) {
                    LuminousMetricPill(
                        title: "Тренировок за 7 дн.",
                        value: "\(sessionsThisWeek)",
                        unit: "",
                        delta: weeklyDeltaLabel,
                        colors: palette.isMonochrome
                            ? [Color(white: 0.78), Color(white: 0.36)]
                            : [Color(red: 0.95, green: 0.52, blue: 0.72), Color(red: 0.45, green: 0.68, blue: 0.54)],
                        style: style,
                        isMonochrome: palette.isMonochrome
                    )

                    LuminousMetricPill(
                        title: "Последний объём",
                        value: lastVolumeTons,
                        unit: "т",
                        delta: volumeDelta,
                        colors: [palette.primaryGlow, palette.tertiaryGlow],
                        style: style,
                        isMonochrome: palette.isMonochrome
                    )

                    LuminousMetricPill(
                        title: "Отдых",
                        value: daysRest.map(String.init) ?? "—",
                        unit: daysRest == nil ? "" : "дн.",
                        delta: daysRest == nil ? "Нет зап." : (daysRest == 0 ? "Сегодня" : "Готов"),
                        colors: palette.isMonochrome
                            ? [palette.secondaryGlow, Color(white: 0.28)]
                            : [palette.secondaryGlow, Color(red: 0.96, green: 0.74, blue: 0.38)],
                        style: style,
                        isMonochrome: palette.isMonochrome
                    )

                    quickLogCapsuleButton
                }

                HStack {
                    Text("История тренировок")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.72))
                    Spacer()
                    Text("\(sorted.count) зап.")
                        .font(.caption.monospaced())
                        .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.horizontal, 4)
                .padding(.top, 4)

                ForEach(sorted.reversed()) { session in
                    sessionHistoryCard(session)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
    }

    private var quickLogCapsuleButton: some View {
        Button(action: onQuickLog) {
            ZStack {
                switch style {
                case .liquidRefraction:
                    liquidQuickLogBackground
                case .hydroflask:
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [palette.isMonochrome ? Color(white: 0.05) : Color(red: 0.05, green: 0.06, blue: 0.09), palette.primaryGlow.opacity(0.76)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .opacity(0.22)
                    Capsule()
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.52), Color.white.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                case .obsidianLens:
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [palette.isMonochrome ? Color(white: 0.03) : Color(red: 0.03, green: 0.04, blue: 0.06), palette.primaryGlow.opacity(0.24)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    Capsule()
                        .stroke(Color.white.opacity(0.24), lineWidth: 0.85)
                }

                Image(systemName: "plus")
                    .font(.title2.weight(.light))
                    .foregroundStyle(.white)
                    .shadow(color: style == .liquidRefraction ? palette.primaryGlow.opacity(0.65) : .clear, radius: 8)
            }
            .frame(height: 86)
            .shadow(color: .black.opacity(style == .obsidianLens ? 0.45 : 0.34), radius: 14, x: 0, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Новая тренировка")
    }

    @ViewBuilder
    private var liquidQuickLogBackground: some View {
        let cyanRim = palette.isMonochrome ? Color.white.opacity(0.75) : Color(red: 0.48, green: 0.90, blue: 1.0)
        let roseRim = palette.isMonochrome ? Color(white: 0.48) : Color(red: 1.0, green: 0.56, blue: 0.78)
        let baseDark = palette.isMonochrome ? Color(white: 0.05) : Color(red: 0.04, green: 0.07, blue: 0.14)

        if #available(iOS 26.0, *) {
            ZStack {
                Capsule()
                    .fill(palette.primaryGlow.opacity(0.08))
                    .glassEffect(.clear.tint(palette.primaryGlow.opacity(0.18)).interactive(), in: .capsule)
                Capsule()
                    .strokeBorder(
                        LinearGradient(colors: [cyanRim.opacity(0.55), .clear, roseRim.opacity(0.42)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.15
                    )
                    .offset(x: -0.5, y: -0.5)
                Capsule()
                    .strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.72), Color.white.opacity(0.16), palette.primaryGlow.opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.0
                    )
            }
        } else {
            ZStack {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [baseDark.opacity(0.58), palette.primaryGlow.opacity(0.42)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Capsule()
                    .strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.68), cyanRim.opacity(0.38), roseRim.opacity(0.30)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.05
                    )
            }
        }
    }

    private func sessionHistoryCard(_ session: WorkoutSession) -> some View {
        var seenGroups = Set<String>()
        let groups = session.entries.compactMap(\.muscleGroup).filter { seenGroups.insert($0).inserted }
        let trailingLabel = !session.location.isEmpty ? session.location : groups.joined(separator: " · ")

        return Button {
            onEditSession(session)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(WorkoutDate.displayDate(session.date))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(palette.primaryGlow)
                    Spacer()
                    if !session.location.isEmpty {
                        Label(session.location, systemImage: "mappin.and.ellipse")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                    } else if !trailingLabel.isEmpty {
                        Text(trailingLabel)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.38))
                }

                if !session.note.isEmpty {
                    Text(session.note)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.leading)
                }

                Divider().overlay(Color.white.opacity(0.08))

                ForEach(Array(session.entries.enumerated()), id: \.offset) { _, entry in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(entry.unit == WeightUnit.lb ? "\(entry.displayName) (\(entry.unit))" : entry.displayName)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.72))
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Text(Self.formatSets(entry.sets))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.trailing)
                        }
                        if !entry.note.isEmpty {
                            Text(entry.note)
                                .font(.caption2)
                                .italic()
                                .foregroundStyle(.white.opacity(0.5))
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                GlassCardSurface(
                    cornerRadius: 22,
                    palette: palette,
                    style: style,
                    accentTop: palette.primaryGlow,
                    accentBottom: palette.secondaryGlow,
                    useLiveGlass: false
                )
            )
        }
        .buttonStyle(.plain)
    }

    private static func formatSets(_ sets: [WorkoutSet]) -> String {
        guard !sets.isEmpty else { return "—" }
        return sets.map { set in
            if set.weight == 0 && set.reps == 0 && set.partialReps == 0 {
                return set.rir.map { "— (RIR \(WorkoutStore.formatWeight($0)))" } ?? "—"
            }
            let repsText = set.partialReps > 0 ? "\(set.reps):\(set.partialReps)" : "\(set.reps)"
            let weightText = set.weight > 0 ? WorkoutStore.formatWeight(set.weight) : "—"
            let rirText = set.rir.map { " (RIR \(WorkoutStore.formatWeight($0)))" } ?? ""
            return "\(weightText)×\(repsText)\(rirText)"
        }.joined(separator: "  ")
    }

    private func countSessions(daysBackStart: Int, daysBackEndExclusive: Int) -> Int {
        sessions.filter { session in
            guard let diff = WorkoutDate.daysSince(session.date) else { return false }
            return diff >= daysBackStart && diff < daysBackEndExclusive
        }.count
    }
}

struct LuminousMetricPill: View {
    let title: String
    let value: String
    let unit: String
    let delta: String
    let colors: [Color]
    let style: DesignStyle
    var isMonochrome: Bool = false

    var body: some View {
        ZStack {
            backgroundLayers

            if style == .hydroflask {
                GeometryReader { geo in
                    Path { path in
                        let w = geo.size.width
                        let h = geo.size.height
                        path.move(to: CGPoint(x: w * 0.14, y: h * 0.72))
                        path.addCurve(
                            to: CGPoint(x: w * 0.86, y: h * 0.64),
                            control1: CGPoint(x: w * 0.42, y: h * 0.56),
                            control2: CGPoint(x: w * 0.64, y: h * 0.80)
                        )
                    }
                    .stroke(Color.white.opacity(0.34), lineWidth: 1.0)
                }
            }

            if style == .liquidRefraction {
                prismaticRimLayers
            } else {
                Capsule()
                    .stroke(borderGradient, lineWidth: style == .obsidianLens ? 0.85 : 1.0)
            }

            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(.white.opacity(0.84))
                HStack(alignment: .lastTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(size: 25, weight: .light).monospacedDigit())
                        .foregroundStyle(.white)
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer(minLength: 4)
                    Text(delta)
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(style == .liquidRefraction ? 0.20 : 0.16), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(style == .liquidRefraction ? 0.42 : 0.30), lineWidth: 0.8))
                }
                .padding(.horizontal, 16)
            }
        }
        .frame(height: 86)
        .shadow(color: .black.opacity(style == .obsidianLens ? 0.48 : 0.32), radius: 14, x: 0, y: 8)
    }

    @ViewBuilder
    private var backgroundLayers: some View {
        let baseLiquid = isMonochrome ? Color(white: 0.07) : Color(red: 0.03, green: 0.06, blue: 0.14)
        let baseLiquidFallback = isMonochrome ? Color(white: 0.07) : Color(red: 0.04, green: 0.06, blue: 0.12)
        let baseHydro = isMonochrome ? Color(white: 0.09) : Color(red: 0.06, green: 0.09, blue: 0.13)
        let baseObsidian = isMonochrome ? Color(white: 0.05) : Color(red: 0.03, green: 0.04, blue: 0.06)

        switch style {
        case .liquidRefraction:
            if #available(iOS 26.0, *) {
                Capsule()
                    .fill(baseLiquid.opacity(0.12))
                    .glassEffect(.clear.tint(colors[0].opacity(0.12)), in: .capsule)
                    .overlay(
                        Capsule()
                            .fill(
                                RadialGradient(colors: [colors[0].opacity(0.14), .clear], center: .topLeading, startRadius: 4, endRadius: 85)
                            )
                    )
                    .overlay(
                        Capsule()
                            .fill(
                                RadialGradient(colors: [colors[1].opacity(0.10), .clear], center: .bottomTrailing, startRadius: 4, endRadius: 80)
                            )
                    )
            } else {
                Capsule()
                    .fill(baseLiquidFallback.opacity(0.46))
                Capsule()
                    .fill(RadialGradient(colors: [colors[0].opacity(0.24), .clear], center: .topLeading, startRadius: 4, endRadius: 115))
                Capsule()
                    .fill(RadialGradient(colors: [colors[1].opacity(0.18), .clear], center: .bottomTrailing, startRadius: 4, endRadius: 105))
            }
        case .hydroflask:
            Capsule().fill(.ultraThinMaterial).opacity(0.72)
            Capsule().fill(baseHydro.opacity(0.44))
            Capsule()
                .fill(RadialGradient(colors: [colors[0].opacity(0.62), .clear], center: .topLeading, startRadius: 4, endRadius: 120))
            Capsule()
                .fill(RadialGradient(colors: [colors[1].opacity(0.52), .clear], center: .bottomTrailing, startRadius: 4, endRadius: 110))
        case .obsidianLens:
            Capsule()
                .fill(baseObsidian.opacity(0.92))
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.05), .clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
        }
    }

    private var prismaticRimLayers: some View {
        let cyanRim = isMonochrome ? Color.white.opacity(0.75) : Color(red: 0.48, green: 0.90, blue: 1.0)
        let roseRim = isMonochrome ? Color(white: 0.45) : Color(red: 1.0, green: 0.56, blue: 0.78)

        return ZStack {
            Capsule()
                .strokeBorder(
                    LinearGradient(colors: [cyanRim.opacity(0.54), .clear, roseRim.opacity(0.42)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1.15
                )
                .offset(x: -0.5, y: -0.5)

            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.70), Color.white.opacity(0.14), colors[1].opacity(0.34)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        }
        .clipShape(Capsule())
        .drawingGroup()
    }

    private var borderGradient: LinearGradient {
        switch style {
        case .liquidRefraction:
            return LinearGradient(
                colors: [Color.white.opacity(0.70), Color.white.opacity(0.14), colors[1].opacity(0.34)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .hydroflask:
            return LinearGradient(
                colors: [Color.white.opacity(0.50), Color.white.opacity(0.14), Color.white.opacity(0.30)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .obsidianLens:
            return LinearGradient(
                colors: [Color.white.opacity(0.24), Color.white.opacity(0.06), colors[0].opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

struct VolumeCurveCard: View {
    let sessions: [WorkoutSession]
    let palette: ThemePalette
    let style: DesignStyle
    let onTapArrow: () -> Void

    @State private var selectedIndex: Int?

    private let weekLetters = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    private var todayWeekdayIndex: Int {
        WorkoutDate.weekdayIndex()
    }

    private var recentWorkoutWeekdayIndices: Set<Int> {
        var result: Set<Int> = []
        for session in sessions {
            guard let date = WorkoutDate.parseISO(session.date),
                  let diff = WorkoutDate.daysSince(session.date),
                  diff >= 0 && diff < 7 else { continue }
            result.insert(WorkoutDate.weekdayIndex(from: date))
        }
        return result
    }

    private var curveSessions: [WorkoutSession] {
        let past = sessions.filter { WorkoutDate.daysSince($0.date) != nil }
        let nonZero = past.filter { $0.totalVolumeKg > 0 }
        return nonZero.isEmpty ? past : nonZero
    }

    var body: some View {
        let plotted = curveSessions
        let values = plotted.map { $0.totalVolumeKg }
        let maxVal = values.max() ?? 1
        let minVal = values.min() ?? 0
        let rawSpan = maxVal - minVal
        let peakIdx = values.firstIndex(of: maxVal) ?? max(0, values.count - 1)
        let activeIdx = (selectedIndex != nil && plotted.indices.contains(selectedIndex!)) ? selectedIndex! : peakIdx
        let activeSession = plotted.indices.contains(activeIdx) ? plotted[activeIdx] : nil

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Объём тренировки")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(.white.opacity(0.92))
                    if let activeSession {
                        Text(selectedReadout(for: activeSession))
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(palette.primaryGlow)
                            .contentTransition(.numericText())
                    }
                }

                Spacer()

                Button(action: onTapArrow) {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.08), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.28), lineWidth: 0.9))
                }
                .buttonStyle(.plain)
            }

            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let h = max(1, geo.size.height)
                let padX: CGFloat = 10
                let padY: CGFloat = 16
                let usableW = max(1, w - padX * 2)
                let pts: [CGPoint] = values.enumerated().map { idx, val in
                    let x = values.count <= 1 ? w / 2 : padX + CGFloat(idx) / CGFloat(values.count - 1) * usableW
                    let normalized = rawSpan > 0 ? (val - minVal) / rawSpan : 0.5
                    let y = h - padY - CGFloat(normalized) * (h - padY * 2)
                    return CGPoint(x: x, y: y)
                }
                let activePt = pts.indices.contains(activeIdx) ? pts[activeIdx] : CGPoint(x: w / 2, y: h / 2)

                ZStack {
                    if pts.isEmpty {
                        Text("Запиши тренировку, чтобы увидеть график объёма")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.5))
                    } else {
                        Path { path in
                            path.move(to: CGPoint(x: activePt.x, y: activePt.y))
                            path.addLine(to: CGPoint(x: activePt.x, y: h))
                        }
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.45), Color.white.opacity(0.08)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.0
                        )

                        if pts.count > 1 {
                            areaPath(pts, height: h)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            palette.primaryGlow.opacity(style == .obsidianLens ? 0.18 : 0.28),
                                            palette.secondaryGlow.opacity(style == .obsidianLens ? 0.04 : 0.08),
                                            .clear
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )

                            smoothPath(pts)
                                .stroke(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.40), Color.white.opacity(0.95), Color.white.opacity(0.50)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                                )
                                .shadow(color: palette.primaryGlow.opacity(0.45), radius: 6, x: 0, y: 0)
                        }

                        ForEach(Array(pts.enumerated()), id: \.offset) { idx, pt in
                            if idx != activeIdx {
                                Circle()
                                    .fill(Color.white.opacity(0.45))
                                    .frame(width: 4.5, height: 4.5)
                                    .position(pt)
                            }
                        }

                        Circle()
                            .stroke(Color.white.opacity(0.40), lineWidth: 1)
                            .background(Circle().fill(palette.primaryGlow.opacity(0.24)))
                            .frame(width: 24, height: 24)
                            .position(activePt)

                        Circle()
                            .fill(Color.white)
                            .frame(width: 6.5, height: 6.5)
                            .shadow(color: .white.opacity(0.9), radius: 6)
                            .position(activePt)
                    }
                }
                .contentShape(Rectangle())
                .simultaneousGesture(
                    SpatialTapGesture()
                        .onEnded { value in
                            selectNearest(atX: value.location.x, in: pts)
                        }
                )
                .gesture(
                    LongPressGesture(minimumDuration: 0.18)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .onChanged { value in
                            if case .second(true, let drag?) = value {
                                selectNearest(atX: drag.location.x, in: pts)
                            }
                        }
                )
            }
            .frame(height: 116)

            HStack(spacing: 0) {
                let loggedDays = recentWorkoutWeekdayIndices
                ForEach(0..<7, id: \.self) { idx in
                    let isToday = idx == todayWeekdayIndex
                    let hasWorkout = loggedDays.contains(idx)
                    Text(weekLetters[idx])
                        .font(.system(size: 11, weight: isToday ? .semibold : .regular))
                        .foregroundStyle(isToday ? Color.black : Color.white.opacity(hasWorkout ? 0.90 : 0.56))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(isToday ? Color.white : Color.white.opacity(hasWorkout ? 0.14 : 0.07)))
                        .overlay(
                            Circle().stroke(
                                isToday ? Color.clear : (hasWorkout ? palette.primaryGlow.opacity(0.65) : Color.white.opacity(0.16)),
                                lineWidth: hasWorkout && !isToday ? 1.0 : 0.8
                            )
                        )
                    if idx < 6 { Spacer() }
                }
            }

            if !plotted.isEmpty {
                HStack {
                    Spacer()
                    Text(dateRangeLabel(for: plotted))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.65))
                    Spacer()
                }
            }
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
        .onChange(of: sessions) { _, _ in selectedIndex = nil }
    }

    private func selectNearest(atX locationX: CGFloat, in pts: [CGPoint]) {
        guard !pts.isEmpty else { return }
        let nearest = pts.enumerated().min(by: {
            abs($0.element.x - locationX) < abs($1.element.x - locationX)
        })?.offset
        if let nearest, nearest != selectedIndex {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                selectedIndex = nearest
            }
        }
    }

    private func dateRangeLabel(for items: [WorkoutSession]) -> String {
        guard let first = items.first?.date else { return "" }
        guard let last = items.last?.date, items.count > 1, first != last else {
            return shortDateDot(first)
        }
        return "\(shortDateDot(first)) – \(shortDateDot(last))"
    }

    private func selectedReadout(for session: WorkoutSession) -> String {
        let tons = String(format: "%.1f", session.totalVolumeKg / 1000.0)
        return "\(tons) т · \(WorkoutDate.shortMonthDay(session.date))"
    }

    private func shortDateDot(_ raw: String?) -> String {
        guard let raw, raw.count >= 10 else { return "" }
        return String(raw.dropFirst(5)).replacingOccurrences(of: "-", with: ".")
    }

    private func smoothPath(_ pts: [CGPoint]) -> Path {
        Path { path in
            guard let first = pts.first else { return }
            path.move(to: first)
            for i in 0..<(pts.count - 1) {
                let p0 = pts[i]
                let p1 = pts[i + 1]
                let cx = (p0.x + p1.x) / 2
                path.addCurve(to: p1, control1: CGPoint(x: cx, y: p0.y), control2: CGPoint(x: cx, y: p1.y))
            }
        }
    }

    private func areaPath(_ pts: [CGPoint], height: CGFloat) -> Path {
        Path { path in
            guard let first = pts.first, let last = pts.last else { return }
            path.move(to: CGPoint(x: first.x, y: height))
            path.addLine(to: first)
            for i in 0..<(pts.count - 1) {
                let p0 = pts[i]
                let p1 = pts[i + 1]
                let cx = (p0.x + p1.x) / 2
                path.addCurve(to: p1, control1: CGPoint(x: cx, y: p0.y), control2: CGPoint(x: cx, y: p1.y))
            }
            path.addLine(to: CGPoint(x: last.x, y: height))
            path.closeSubpath()
        }
    }
}
