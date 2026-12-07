import SwiftUI
import UIKit
import UserNotifications

struct SettingsView: View {
    @Binding var designStyle: DesignStyle
    @Binding var palette: ThemePalette
    @Binding var restDuration: Int
    let program: [WorkoutDay]
    @ObservedObject var timerManager: RestTimerManager
    let onOpenProgramEditor: () -> Void

    private var totalExercises: Int {
        program.reduce(0) { $0 + $1.exercises.count }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                designStyleCard
                themePaletteCard
                programCard
                restTimerCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
    }

    private var designStyleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Design Style")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white)

            VStack(spacing: 9) {
                ForEach(DesignStyle.allCases) { item in
                    let selected = designStyle == item
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            designStyle = item
                        }
                    } label: {
                        HStack(spacing: 12) {
                            styleSwatch(for: item)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Text(item.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.62))
                            }

                            Spacer()

                            if selected {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundStyle(palette.primaryGlow)
                            } else {
                                Circle()
                                    .stroke(Color.white.opacity(0.24), lineWidth: 1.2)
                                    .frame(width: 18, height: 18)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            Color.white.opacity(selected ? 0.14 : 0.05),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.white.opacity(selected ? 0.42 : 0.14), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(20)
        .background(
            GlassCardSurface(
                cornerRadius: 30,
                palette: palette,
                style: designStyle,
                accentTop: palette.primaryGlow,
                accentBottom: palette.secondaryGlow
            )
        )
    }

    @ViewBuilder
    private func styleSwatch(for item: DesignStyle) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        switch item {
        case .liquidRefraction:
            ZStack {
                shape
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.05, green: 0.09, blue: 0.18), Color(red: 0.02, green: 0.03, blue: 0.07)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                shape
                    .fill(RadialGradient(colors: [palette.primaryGlow.opacity(0.55), .clear], center: .topLeading, startRadius: 1, endRadius: 24))
                shape
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.75), palette.primaryGlow.opacity(0.55), palette.secondaryGlow.opacity(0.45)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.3
                    )
            }
            .frame(width: 38, height: 32)
        case .hydroflask:
            ZStack {
                shape
                    .fill(Color(red: 0.07, green: 0.11, blue: 0.16))
                shape
                    .fill(RadialGradient(colors: [palette.primaryGlow.opacity(0.45), .clear], center: .topLeading, startRadius: 1, endRadius: 24))
                shape
                    .fill(RadialGradient(colors: [palette.secondaryGlow.opacity(0.42), .clear], center: .bottomTrailing, startRadius: 1, endRadius: 24))
                shape
                    .strokeBorder(Color.white.opacity(0.40), lineWidth: 1.0)
            }
            .frame(width: 38, height: 32)
        case .obsidianLens:
            ZStack {
                shape
                    .fill(Color(red: 0.02, green: 0.03, blue: 0.04))
                shape
                    .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.9)
                Circle()
                    .fill(palette.primaryGlow.opacity(0.75))
                    .frame(width: 6, height: 6)
            }
            .frame(width: 38, height: 32)
        }
    }

    private var themePaletteCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Theme Palette")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white)

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ForEach(ThemePalette.allCases) { item in
                    let selected = palette == item
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            palette = item
                        }
                    } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [item.primaryGlow, item.secondaryGlow],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 24, height: 24)
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.caption2.bold())
                                        .foregroundStyle(.white)
                                }
                            }
                            Text(item.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .background(
                            Color.white.opacity(selected ? 0.16 : 0.06),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.white.opacity(selected ? 0.45 : 0.16), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(20)
        .background(
            GlassCardSurface(
                cornerRadius: 30,
                palette: palette,
                style: designStyle,
                accentTop: palette.primaryGlow,
                accentBottom: palette.tertiaryGlow
            )
        )
    }

    private var programCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Workout Program")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white)
                    Text("\(program.count) days · \(totalExercises) exercises")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.64))
                }
                Spacer()
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(palette.primaryGlow)
            }

            Button(action: onOpenProgramEditor) {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.subheadline.weight(.semibold))
                    Text("Edit Days & Exercises")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.11), in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.26), lineWidth: 0.9))
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(
            GlassCardSurface(
                cornerRadius: 30,
                palette: palette,
                style: designStyle,
                accentTop: palette.tertiaryGlow,
                accentBottom: palette.primaryGlow
            )
        )
    }

    private var restTimerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Rest Timer & Alerts")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(restDuration)s")
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(palette.primaryGlow)
            }

            Picker("Rest Timer", selection: $restDuration) {
                ForEach(Array(stride(from: 30, through: 240, by: 15)), id: \.self) { sec in
                    Text("\(sec) seconds").tag(sec)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 124)

            Divider().overlay(Color.white.opacity(0.10))

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notifications")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                    Text(notificationStatusText)
                        .font(.caption)
                        .foregroundStyle(notificationStatusColor)
                }

                Spacer()

                if timerManager.notificationAuthStatus == .notDetermined {
                    Button("Enable Alerts") {
                        timerManager.requestNotificationPermission()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(palette.primaryGlow.opacity(0.28), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.32), lineWidth: 0.9))
                    .buttonStyle(.plain)
                } else if timerManager.notificationAuthStatus == .denied {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.12), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.26), lineWidth: 0.9))
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Button {
                    timerManager.playTripleHaptic()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform")
                            .font(.caption.weight(.semibold))
                        Text("3× Haptic")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Color.white.opacity(0.10), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.24), lineWidth: 0.9))
                }
                .buttonStyle(.plain)

                Button {
                    timerManager.requestNotificationPermissionIfNeeded()
                    RestTimerNotificationHelper.scheduleTestLockScreenAlert(in: 5)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.badge")
                            .font(.caption.weight(.semibold))
                        Text("Test Alert (5s)")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(palette.primaryGlow.opacity(0.22), in: Capsule())
                    .overlay(Capsule().stroke(palette.primaryGlow.opacity(0.45), lineWidth: 0.9))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(
            GlassCardSurface(
                cornerRadius: 30,
                palette: palette,
                style: designStyle,
                accentTop: palette.secondaryGlow,
                accentBottom: palette.primaryGlow
            )
        )
    }

    private var notificationStatusText: String {
        switch timerManager.notificationAuthStatus {
        case .authorized, .provisional, .ephemeral:
            return "3× time-sensitive alerts enabled"
        case .denied:
            return "Disabled in iOS Settings"
        case .notDetermined:
            return "Tap Enable Alerts for background cues"
        @unknown default:
            return "Unknown status"
        }
    }

    private var notificationStatusColor: Color {
        switch timerManager.notificationAuthStatus {
        case .authorized, .provisional, .ephemeral:
            return palette.primaryGlow
        case .denied:
            return Color(red: 0.98, green: 0.50, blue: 0.46)
        case .notDetermined:
            return .white.opacity(0.62)
        @unknown default:
            return .white.opacity(0.62)
        }
    }
}
