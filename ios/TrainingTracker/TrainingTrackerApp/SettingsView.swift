import SwiftUI
import UniformTypeIdentifiers

private struct WorkoutDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw WorkoutStore.BackupError.invalidData }
        data = bytes
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @Binding var designStyle: DesignStyle
    @Binding var palette: ThemePalette
    let onImport: () -> Void
    @State private var document: WorkoutDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var pending: Data?
    @State private var chooseMode = false
    @State private var confirmReplace = false
    @State private var message: String?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                designStyleCard
                themePaletteCard
                backupCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
    }

    private var backupCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Управление данными").font(.headline).foregroundStyle(.white)
            Button("Экспортировать данные", systemImage: "square.and.arrow.up") {
                do {
                    document = WorkoutDocument(data: try WorkoutStore.shared.exportBackup())
                    exporting = true
                } catch { message = error.localizedDescription }
            }
            Divider()
            Button("Импортировать данные", systemImage: "square.and.arrow.down") { importing = true }
                .confirmationDialog("Как импортировать тренировки?", isPresented: $chooseMode, titleVisibility: .visible) {
                    Button("Объединить") { apply(.merge) }
                    Button("Заменить", role: .destructive) { confirmReplace = true }
                    Button("Отмена", role: .cancel) { pending = nil }
                } message: {
                    Text("При объединении сохранятся текущие записи и незавершённая тренировка.")
                }
        }
        .tint(palette.primaryGlow)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(GlassCardSurface(cornerRadius: 30, palette: palette, style: designStyle,
                                     accentTop: palette.primaryGlow, accentBottom: palette.secondaryGlow))
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "\(WorkoutDate.isoString()).workouts") { result in
            document = nil
            if case .failure(let error) = result { message = error.localizedDescription }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                pending = try Data(contentsOf: url)
                chooseMode = true
            } catch { message = error.localizedDescription }
        }
        .alert("Заменить все данные тренировок?", isPresented: $confirmReplace) {
            Button("Отмена", role: .cancel) { pending = nil }
            Button("Заменить", role: .destructive) { apply(.replace) }
        } message: {
            Text("Тренировки, черновик, планы, упражнения, группы мышц и места будут заменены данными из файла. Отменить это действие нельзя.")
        }
        .alert("Управление данными", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("ОК", role: .cancel) {}
        } message: { Text(message ?? "") }
        .onChange(of: chooseMode) { _, isPresented in
            if !isPresented && !confirmReplace {
                pending = nil
            }
        }
    }

    private func apply(_ mode: WorkoutStore.ImportMode) {
        guard let data = pending else { return }
        pending = nil
        do {
            try WorkoutStore.shared.importBackup(data, mode: mode)
            onImport()
            message = "Импорт завершён. Тренировок в журнале: \(WorkoutStore.shared.loadSessions().count)."
        } catch { message = error.localizedDescription }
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
                            colors: palette.isMonochrome
                                ? [Color(white: 0.09), Color(white: 0.02)]
                                : [Color(red: 0.05, green: 0.09, blue: 0.18), Color(red: 0.02, green: 0.03, blue: 0.07)],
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
                    .fill(palette.isMonochrome ? Color(white: 0.10) : Color(red: 0.07, green: 0.11, blue: 0.16))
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
                    .fill(palette.isMonochrome ? Color(white: 0.03) : Color(red: 0.02, green: 0.03, blue: 0.04))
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
                                            colors: item.isMonochrome
                                                ? [Color(white: 0.96), Color(white: 0.48)]
                                                : [item.primaryGlow, item.secondaryGlow],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white.opacity(item.isMonochrome ? 0.40 : 0.0), lineWidth: 0.8)
                                    )
                                    .frame(width: 24, height: 24)
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.caption2.bold())
                                        .foregroundStyle(item.isMonochrome ? .black : .white)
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
