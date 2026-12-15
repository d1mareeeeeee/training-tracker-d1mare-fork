import SwiftUI

enum AppTab: Int, CaseIterable {
    case today = 0
    case exercises = 1
    case progress = 2
    case settings = 3

    var title: String {
        switch self {
        case .today: return "Главная"
        case .exercises: return "Упражнения"
        case .progress: return "Прогресс"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .today: return "sparkles"
        case .exercises: return "dumbbell"
        case .progress: return "chart.xyaxis.line"
        case .settings: return "gearshape"
        }
    }
}

// MARK: - Atmospheric Backdrop

struct AtmosphericBackdrop: View {
    let activeTab: AppTab
    let palette: ThemePalette
    let style: DesignStyle

    var body: some View {
        GeometryReader { geo in
            ZStack {
                switch style {
                case .liquidRefraction:
                    liquidRefractionStage
                case .hydroflask:
                    hydroflaskStage
                case .obsidianLens:
                    obsidianLensStage
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .drawingGroup(opaque: true)
            .animation(.easeInOut(duration: 0.45), value: activeTab)
            .animation(.easeInOut(duration: 0.45), value: palette)
            .animation(.easeInOut(duration: 0.35), value: style)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var liquidRefractionStage: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.012, green: 0.030, blue: 0.082), // Deep crystalline cobalt #030815
                    Color(red: 0.004, green: 0.010, blue: 0.032)  // #010308
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Crisp luminous primary light-anchor orb behind upper card & header
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white.opacity(0.28),
                            palette.primaryGlow.opacity(0.82),
                            palette.primaryGlow.opacity(0.22),
                            .clear
                        ],
                        center: .center,
                        startRadius: 4,
                        endRadius: 175
                    )
                )
                .frame(width: 340, height: 290)
                .blur(radius: 22)
                .offset(x: primaryXOffset, y: -210)

            // Sharp caustic light ribbon so clear Liquid Glass visibly bends edges
            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.75),
                            palette.primaryGlow.opacity(0.90),
                            palette.secondaryGlow.opacity(0.55),
                            .clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 3.0
                )
                .frame(width: 310, height: 140)
                .rotationEffect(.degrees(activeTab == .exercises ? -14 : -22))
                .blur(radius: 3.5)
                .offset(x: primaryXOffset + 24, y: -148)

            // Focused cyan/white bokeh highlight near upper-right edge
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white.opacity(0.58),
                            palette.primaryGlow.opacity(0.55),
                            .clear
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: 68
                    )
                )
                .frame(width: 136, height: 136)
                .blur(radius: 9)
                .offset(x: 118, y: -165)

            // Vivid mid-frame secondary light-anchor
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            palette.secondaryGlow.opacity(0.70),
                            palette.secondaryGlow.opacity(0.20),
                            .clear
                        ],
                        center: .center,
                        startRadius: 6,
                        endRadius: 155
                    )
                )
                .frame(width: 300, height: 270)
                .blur(radius: 24)
                .offset(x: activeTab == .progress ? 105 : 130, y: -15)

            // Crisp tertiary orb behind bottom cards & dock
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            palette.tertiaryGlow.opacity(0.68),
                            palette.primaryGlow.opacity(0.22),
                            .clear
                        ],
                        center: .center,
                        startRadius: 6,
                        endRadius: 165
                    )
                )
                .frame(width: 320, height: 300)
                .blur(radius: 24)
                .offset(x: -55, y: 245)

            // Crisp specular light-anchor bokeh near lower-right dock edge
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white.opacity(0.52),
                            palette.secondaryGlow.opacity(0.48),
                            .clear
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: 85
                    )
                )
                .frame(width: 170, height: 170)
                .blur(radius: 10)
                .offset(x: 98, y: 185)
        }
    }

    private var hydroflaskStage: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.035, green: 0.047, blue: 0.067), // Warm smoked charcoal #090C11
                    Color(red: 0.015, green: 0.020, blue: 0.031)  // #040508
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Wide soft matte volumetric blooms (distinct from Liquid Glass's sharp caustics)
            Ellipse()
                .fill(RadialGradient(colors: [palette.primaryGlow.opacity(0.38), .clear], center: .center, startRadius: 16, endRadius: 170))
                .frame(width: 340, height: 320)
                .scaleEffect(1.3)
                .blur(radius: 68)
                .offset(x: primaryXOffset - 20, y: -230)

            Ellipse()
                .fill(RadialGradient(colors: [palette.secondaryGlow.opacity(0.32), .clear], center: .center, startRadius: 16, endRadius: 165))
                .frame(width: 340, height: 320)
                .scaleEffect(1.3)
                .blur(radius: 70)
                .offset(x: activeTab == .progress ? 95 : 120, y: 10)

            Ellipse()
                .fill(RadialGradient(colors: [palette.tertiaryGlow.opacity(0.28), .clear], center: .center, startRadius: 16, endRadius: 165))
                .frame(width: 340, height: 320)
                .scaleEffect(1.3)
                .blur(radius: 72)
                .offset(x: -55, y: 260)
        }
    }

    private var obsidianLensStage: some View {
        ZStack {
            Color(red: 0.0078, green: 0.0118, blue: 0.0196) // #020305

            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            palette.primaryGlow.opacity(0.14),
                            Color.white.opacity(0.05),
                            .clear
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: 170
                    )
                )
                .frame(width: 340, height: 220)
                .scaleEffect(1.2)
                .blur(radius: 50)
                .offset(x: 0, y: -290)
        }
    }

    private var primaryXOffset: CGFloat {
        switch activeTab {
        case .today: return -85
        case .exercises: return -30
        case .progress: return -110
        case .settings: return -65
        }
    }
}

// MARK: - Glass Card Surface

struct GlassCardSurface: View {
    var cornerRadius: CGFloat = 30
    let palette: ThemePalette
    let style: DesignStyle
    var accentTop: Color? = nil
    var accentBottom: Color? = nil
    var useLiveGlass: Bool = true

    private var resolvedTop: Color { accentTop ?? palette.primaryGlow }
    private var resolvedBottom: Color { accentBottom ?? palette.secondaryGlow }

    var body: some View {
        switch style {
        case .liquidRefraction:
            liquidRefractionCard
        case .hydroflask:
            hydroflaskCard
        case .obsidianLens:
            obsidianLensCard
        }
    }

    @ViewBuilder
    private var liquidRefractionCard: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        if #available(iOS 26.0, *), useLiveGlass {
            ZStack {
                shape
                    .fill(Color.clear)
                    .glassEffect(.clear.tint(Color(red: 0.04, green: 0.08, blue: 0.16).opacity(0.18)), in: shape)

                chromaticRimOverlay(shape: shape)
            }
            .shadow(color: .black.opacity(0.32), radius: 12, x: 0, y: 8)
        } else {
            ZStack {
                shape
                    .fill(Color(red: 0.04, green: 0.08, blue: 0.16).opacity(useLiveGlass ? 0.48 : 0.46))

                chromaticRimOverlay(shape: shape)
            }
            .shadow(color: .black.opacity(useLiveGlass ? 0.34 : 0.0), radius: useLiveGlass ? 12 : 0, x: 0, y: 8)
        }
    }

    private func chromaticRimOverlay(shape: RoundedRectangle) -> some View {
        let cyanRim = Color(red: 0.45, green: 0.94, blue: 1.0)
        let roseRim = Color(red: 1.0, green: 0.52, blue: 0.82)

        return ZStack {
            // Subtle corner light without clouding the clear glass center
            shape.fill(
                RadialGradient(
                    colors: [resolvedTop.opacity(0.10), .clear],
                    center: .topLeading,
                    startRadius: 2,
                    endRadius: 115
                )
            )
            shape.fill(
                RadialGradient(
                    colors: [resolvedBottom.opacity(0.08), .clear],
                    center: .bottomTrailing,
                    startRadius: 2,
                    endRadius: 115
                )
            )

            // Lightweight prismatic rim dispersion (single-pass borders, no blur/mask)
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [cyanRim.opacity(0.60), .clear, roseRim.opacity(0.42)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.25
                )
                .offset(x: -0.5, y: -0.5)

            // Primary optical specular hairline border
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.72),
                            Color.white.opacity(0.16),
                            resolvedBottom.opacity(0.34)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        }
        .clipShape(shape)
        .drawingGroup()
    }

    private var hydroflaskCard: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        return ZStack {
            shape
                .fill(Color(red: 0.06, green: 0.08, blue: 0.12).opacity(0.74))
            shape
                .fill(.thinMaterial)
                .opacity(0.42)
            shape
                .fill(
                    RadialGradient(
                        colors: [resolvedTop.opacity(0.20), .clear],
                        center: .topLeading,
                        startRadius: 6,
                        endRadius: 240
                    )
                )
            shape
                .fill(
                    RadialGradient(
                        colors: [resolvedBottom.opacity(0.16), .clear],
                        center: .bottomTrailing,
                        startRadius: 6,
                        endRadius: 240
                    )
                )
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.42),
                            Color.white.opacity(0.10),
                            Color.white.opacity(0.24)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        }
        .shadow(color: .black.opacity(0.48), radius: 26, x: 0, y: 14)
    }

    private var obsidianLensCard: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        return ZStack {
            shape
                .fill(Color(red: 0.04, green: 0.05, blue: 0.07).opacity(0.86))
            shape
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.06),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .center
                    )
                )
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.28),
                            Color.white.opacity(0.07),
                            resolvedTop.opacity(0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.85
                )
        }
        .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 10)
    }
}

// MARK: - Top Header Bar

struct TopHeaderBar: View {
    let title: String
    let dayTitle: String?
    let palette: ThemePalette
    let style: DesignStyle
    var trailingActionIcon: String? = nil
    var onTrailingAction: (() -> Void)? = nil

    private var dateLabel: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "ru_RU")
        df.dateFormat = "d MMMM"
        return df.string(from: Date())
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(dateLabel)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
                Text(title)
                    .font(.system(size: 30, weight: .semibold))
                    .tracking(-0.5)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .contentTransition(.opacity)
            }

            Spacer(minLength: 6)

            HStack(spacing: 8) {
                if dayTitle != nil {
                    dayPill
                }

                if let icon = trailingActionIcon, let action = onTrailingAction {
                    Button(action: action) {
                        Image(systemName: icon)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .frame(width: 34, height: 34)
                            .background(circleButtonBackground)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var dayPill: some View {
        let content = HStack(spacing: 7) {
            Circle()
                .fill(palette.primaryGlow)
                .frame(width: 6, height: 6)
                .shadow(color: palette.primaryGlow, radius: 5)
            Text(dayTitle ?? "")
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)

        switch style {
        case .liquidRefraction:
            if #available(iOS 26.0, *) {
                content
                    .glassEffect(.clear.tint(Color(red: 0.04, green: 0.08, blue: 0.16).opacity(0.18)), in: .capsule)
                    .overlay(Capsule().stroke(Color.white.opacity(0.32), lineWidth: 0.85))
            } else {
                content
                    .background(Color(red: 0.03, green: 0.06, blue: 0.13).opacity(0.54), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.34), lineWidth: 0.9))
            }
        case .hydroflask:
            content
                .background {
                    Capsule()
                        .fill(Color(red: 0.06, green: 0.08, blue: 0.12).opacity(0.72))
                    Capsule()
                        .fill(.thinMaterial)
                        .opacity(0.42)
                }
                .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.9))
        case .obsidianLens:
            content
                .background(Color(red: 0.04, green: 0.05, blue: 0.07).opacity(0.88), in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.20), lineWidth: 0.85))
        }
    }

    @ViewBuilder
    private var circleButtonBackground: some View {
        switch style {
        case .liquidRefraction:
            if #available(iOS 26.0, *) {
                Circle()
                    .fill(Color.clear)
                    .glassEffect(.clear.tint(Color(red: 0.04, green: 0.08, blue: 0.16).opacity(0.18)).interactive(), in: .circle)
                    .overlay(Circle().stroke(Color.white.opacity(0.32), lineWidth: 0.85))
            } else {
                Circle()
                    .fill(Color(red: 0.03, green: 0.06, blue: 0.13).opacity(0.56))
                    .overlay(Circle().stroke(Color.white.opacity(0.34), lineWidth: 0.9))
            }
        case .hydroflask:
            ZStack {
                Circle().fill(Color(red: 0.06, green: 0.08, blue: 0.12).opacity(0.72))
                Circle().fill(.thinMaterial).opacity(0.42)
            }
            .overlay(Circle().stroke(Color.white.opacity(0.24), lineWidth: 0.9))
        case .obsidianLens:
            Circle()
                .fill(Color(red: 0.04, green: 0.05, blue: 0.07).opacity(0.90))
                .overlay(Circle().stroke(Color.white.opacity(0.20), lineWidth: 0.85))
        }
    }
}

// MARK: - Floating Glass Tab Bar

struct FloatingGlassTabBar: View {
    @Binding var selectedTab: AppTab
    var namespace: Namespace.ID
    let style: DesignStyle
    let palette: ThemePalette

    var body: some View {
        if #available(iOS 26.0, *), style == .liquidRefraction {
            GlassEffectContainer(spacing: 4) {
                tabButtonsRow(useLiquidGlass26: true)
                    .padding(5)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.36), Color.white.opacity(0.10)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                    )
            }
            .shadow(color: .black.opacity(0.45), radius: 20, x: 0, y: 10)
        } else {
            tabButtonsRow(useLiquidGlass26: false)
                .padding(5)
                .background(fallbackDockBackground)
                .shadow(color: .black.opacity(style == .obsidianLens ? 0.55 : 0.45), radius: 20, x: 0, y: 10)
        }
    }

    private func tabButtonsRow(useLiquidGlass26: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases, id: \.rawValue) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 13, weight: .semibold))
                        if tab != .settings || isSelected {
                            Text(tab.title)
                                .font(.system(size: 12.5, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.64))
                    .padding(.horizontal, tab == .settings && !isSelected ? 11 : 11.5)
                    .padding(.vertical, 9.5)
                    .background {
                        if isSelected {
                            if useLiquidGlass26, #available(iOS 26.0, *) {
                                Capsule()
                                    .fill(palette.primaryGlow.opacity(0.14))
                                    .glassEffect(.regular.tint(palette.primaryGlow.opacity(0.18)).interactive(), in: .capsule)
                                    .glassEffectID("activeTabPill", in: namespace)
                                    .overlay(Capsule().stroke(Color.white.opacity(0.32), lineWidth: 0.85))
                            } else {
                                Capsule()
                                    .fill(activePillFill)
                                    .overlay(Capsule().stroke(activePillStroke, lineWidth: 0.85))
                                    .matchedGeometryEffect(id: "activeTabPill", in: namespace)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var activePillFill: Color {
        switch style {
        case .liquidRefraction:
            return palette.primaryGlow.opacity(0.20)
        case .hydroflask:
            return Color.white.opacity(0.18)
        case .obsidianLens:
            return Color.white.opacity(0.14)
        }
    }

    private var activePillStroke: Color {
        switch style {
        case .liquidRefraction:
            return Color.white.opacity(0.38)
        case .hydroflask:
            return Color.white.opacity(0.34)
        case .obsidianLens:
            return palette.primaryGlow.opacity(0.40)
        }
    }

    @ViewBuilder
    private var fallbackDockBackground: some View {
        switch style {
        case .liquidRefraction:
            Capsule()
                .fill(Color(red: 0.05, green: 0.07, blue: 0.12).opacity(0.78))
                .overlay(
                    Capsule()
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.42), Color.white.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                )
        case .hydroflask:
            ZStack {
                Capsule()
                    .fill(Color(red: 0.06, green: 0.09, blue: 0.13).opacity(0.68))
                Capsule()
                    .fill(.thinMaterial)
                    .opacity(0.38)
                Capsule()
                    .stroke(Color.white.opacity(0.28), lineWidth: 1.0)
            }
        case .obsidianLens:
            Capsule()
                .fill(Color(red: 0.04, green: 0.05, blue: 0.07).opacity(0.92))
                .overlay(Capsule().stroke(Color.white.opacity(0.20), lineWidth: 0.85))
        }
    }
}

// MARK: - Horizontal Edge-Fade Scroll View

struct HorizontalEdgeFadeScrollView<Content: View>: View {
    let showsChevron: Bool
    @ViewBuilder let content: () -> Content

    @State private var hasLeadingOverflow: Bool = false
    @State private var hasTrailingOverflow: Bool = true

    init(showsChevron: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.showsChevron = showsChevron
        self.content = content
    }

    var body: some View {
        HStack(spacing: 4) {
            scrollView
                .mask(edgeFadeMask)

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(hasTrailingOverflow ? 0.50 : 0.16))
                    .animation(.easeInOut(duration: 0.2), value: hasTrailingOverflow)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private var scrollView: some View {
        if #available(iOS 18.0, *) {
            ScrollView(.horizontal, showsIndicators: false) {
                content()
            }
            .onScrollGeometryChange(for: ScrollOverflowState.self) { geo in
                let offsetX = geo.contentOffset.x + geo.contentInsets.leading
                let maxOffset = max(0, geo.contentSize.width - geo.containerSize.width)
                return ScrollOverflowState(
                    leading: offsetX > 4,
                    trailing: maxOffset > 4 && offsetX < (maxOffset - 4)
                )
            } action: { _, newState in
                hasLeadingOverflow = newState.leading
                hasTrailingOverflow = newState.trailing
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                content()
            }
        }
    }

    private var edgeFadeMask: some View {
        LinearGradient(
            stops: [
                .init(color: hasLeadingOverflow ? .clear : .black, location: 0.0),
                .init(color: .black, location: hasLeadingOverflow ? 0.08 : 0.0),
                .init(color: .black, location: hasTrailingOverflow ? 0.84 : 1.0),
                .init(color: hasTrailingOverflow ? .clear : .black, location: 1.0)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

private struct ScrollOverflowState: Equatable {
    let leading: Bool
    let trailing: Bool
}
