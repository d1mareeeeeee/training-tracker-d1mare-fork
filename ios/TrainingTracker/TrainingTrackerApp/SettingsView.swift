import SwiftUI
import UIKit

struct SettingsView: View {
    @Binding var designStyle: DesignStyle
    @Binding var palette: ThemePalette

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                designStyleCard
                themePaletteCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
    }

    private var designStyleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Стиль оформления")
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
            Text("Цветовая палитра")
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
}
