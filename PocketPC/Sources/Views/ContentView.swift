import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var library: GameLibraryStore
    @EnvironmentObject private var settingsStore: GlobalSettingsStore

    @State private var activeTab = 0
    @State private var showFileImporter = false
    @State private var showFolderImporter = false
    @State private var selectedPlayableGame: GameItem?
    @State private var selectedInspectGame: GameItem?
    @State private var activeCloudURL: URL?
    @State private var errorAlertMessage: String?

    var body: some View {
        TabView(selection: $activeTab) {
            libraryView
                .tabItem {
                    Label("Library", systemImage: "gamecontroller.fill")
                }
                .tag(0)

            cloudView
                .tabItem {
                    Label("Cloud", systemImage: "cloud.fill")
                }
                .tag(1)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(2)
        }
        .tint(Color(red: 0.13, green: 0.77, blue: 0.37))
        .sheet(isPresented: $showFileImporter) {
            DocumentPicker(mode: .files) { url in
                library.importItem(from: url, defaultConfig: settingsStore.defaultConfig)
            }
        }
        .sheet(isPresented: $showFolderImporter) {
            DocumentPicker(mode: .folder) { url in
                library.importItem(from: url, defaultConfig: settingsStore.defaultConfig)
            }
        }
        .fullScreenCover(item: $selectedPlayableGame) { game in
            GameRuntimeView(
                game: game,
                gameDirectoryURL: library.gameDirectoryURL(for: game),
                initialConfig: game.config,
                overlayPreviewOnly: false,
                onSaveConfig: { updated in
                    library.updateConfig(updated, for: game.id)
                },
                onClose: {
                    selectedPlayableGame = nil
                }
            )
        }
        .fullScreenCover(isPresented: Binding(
            get: { activeCloudURL != nil },
            set: { if !$0 { activeCloudURL = nil } }
        )) {
            if let url = activeCloudURL {
                GameRuntimeView(
                    game: cloudPlaceholderGame(for: url),
                    gameDirectoryURL: library.gamesRootURL,
                    initialConfig: settingsStore.defaultConfig,
                    overlayPreviewOnly: false,
                    cloudURL: url,
                    onSaveConfig: { updated in
                        settingsStore.defaultConfig = updated
                    },
                    onClose: {
                        activeCloudURL = nil
                    }
                )
            }
        }
        .sheet(item: $selectedInspectGame) { game in
            ExecutableInspectorView(
                game: game,
                gameDirectoryURL: library.gameDirectoryURL(for: game),
                onSaveConfig: { updated in
                    library.updateConfig(updated, for: game.id)
                },
                onDelete: {
                    library.removeGame(game)
                },
                onClose: {
                    selectedInspectGame = nil
                }
            )
        }
        .onChange(of: library.lastErrorMessage) { msg in
            if let msg = msg {
                errorAlertMessage = msg
                library.lastErrorMessage = nil
            }
        }
        .alert("Import Error", isPresented: Binding(
            get: { errorAlertMessage != nil },
            set: { if !$0 { errorAlertMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorAlertMessage ?? "")
        }
    }

    private var cloudView: some View {
        NavigationStack {
            Form {
                Section("Cloud Performance") {
                    Toggle(isOn: $settingsStore.defaultConfig.lockCloudAt60FPS) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Lock Cloud at 60 FPS")
                                .font(.body.weight(.semibold))
                            Text("Caps display pacing, animation loops, and stream video callbacks to 60 FPS.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    HStack {
                        Text("Active Mode")
                        Spacer()
                        Text(settingsStore.defaultConfig.cloudFPSSummaryLabel)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(settingsStore.defaultConfig.lockCloudAt60FPS ? Color(red: 0.13, green: 0.77, blue: 0.37) : Color.cyan)
                            .clipShape(Capsule())
                    }

                    Toggle("Virtual Xbox Controller Overlay", isOn: $settingsStore.defaultConfig.showVirtualController)
                }

                Section("Cloud Stream URL") {
                    TextField("https://www.xbox.com/play", text: $settingsStore.defaultConfig.cloudStreamURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.subheadline.monospaced())

                    Button {
                        launchCloudStream(settingsStore.defaultConfig.cloudStreamURL)
                    } label: {
                        Label("Launch Cloud Stream", systemImage: "play.fill")
                            .font(.headline)
                            .foregroundColor(Color(red: 0.13, green: 0.77, blue: 0.37))
                    }
                }

                Section("Presets") {
                    Button {
                        settingsStore.defaultConfig.cloudStreamURL = "https://www.xbox.com/play"
                        launchCloudStream("https://www.xbox.com/play")
                    } label: {
                        Label("Xbox Cloud Gaming", systemImage: "gamecontroller.fill")
                    }

                    Button {
                        settingsStore.defaultConfig.cloudStreamURL = "https://play.geforcenow.com"
                        launchCloudStream("https://play.geforcenow.com")
                    } label: {
                        Label("GeForce NOW", systemImage: "bolt.fill")
                    }
                }

                Section("Note") {
                    Text("Cloud 60 FPS Lock paces the client display refresh (CADisplayLink), requestAnimationFrame, and requestVideoFrameCallback to 60 FPS. The remote cloud host itself controls its maximum server encode frame rate.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Cloud Gaming")
        }
    }

    private func launchCloudStream(_ rawURL: String) {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            errorAlertMessage = "Please enter a valid http:// or https:// cloud stream URL."
            return
        }
        activeCloudURL = url
    }

    private func cloudPlaceholderGame(for url: URL) -> GameItem {
        GameItem(
            id: UUID(),
            name: url.host ?? "Cloud Stream",
            folderName: "cloud",
            entryFileName: url.absoluteString,
            kind: .html5,
            peInfo: nil,
            unityBackend: nil,
            fileSizeBytes: 0,
            dateAdded: Date(),
            isBuiltInDemo: false,
            config: settingsStore.defaultConfig
        )
    }

    private var libraryView: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    statusBanner

                    if library.games.isEmpty {
                        emptyStateCard
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(library.games) { game in
                                GameCardView(game: game) {
                                    handleTap(game)
                                } onInspect: {
                                    selectedInspectGame = game
                                } onDelete: {
                                    library.removeGame(game)
                                }
                            }
                        }
                    }

                    importHintFooter
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(red: 0.04, green: 0.06, blue: 0.09).ignoresSafeArea())
            .navigationTitle("PocketPC")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showFileImporter = true
                        } label: {
                            Label("Import File (.exe / .zip / .html)", systemImage: "doc.badge.plus")
                        }

                        Button {
                            showFolderImporter = true
                        } label: {
                            Label("Import Game Folder (Unity)", systemImage: "folder.badge.plus")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundColor(Color(red: 0.13, green: 0.77, blue: 0.37))
                    }
                }
            }
        }
    }

    private var statusBanner: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("60 FPS Lock & Xbox Pad Ready")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                Text("A • B • X • Y • LB • RB • Start • Select")
                    .font(.caption.monospaced())
                    .foregroundColor(Color(red: 0.13, green: 0.77, blue: 0.37))
            }
            Spacer()
            Text(settingsStore.defaultConfig.fpsSummaryLabel)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.black)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(settingsStore.defaultConfig.lock60FPS ? Color(red: 0.13, green: 0.77, blue: 0.37) : Color.cyan)
                .clipShape(Capsule())
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private var emptyStateCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray.and.arrow.down.fill")
                .font(.system(size: 34))
                .foregroundColor(.secondary)
            Text("No Games Imported")
                .font(.headline)
            Text("Tap + to import a Unity WebGL .zip, HTML5 folder, or Windows .exe file from Files.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }

    private var importHintFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Supported Formats", systemImage: "info.circle")
                .font(.caption.bold())
                .foregroundColor(.secondary)
            Text("• Unity WebGL & HTML5 (.zip / folder / .html): playable directly on iPhone & iPad with 60 FPS lock and Xbox controller.\n• Windows .exe & Desktop Unity builds: PE32/PE32+ inspection, Mono/IL2CPP detection, launch command export & overlay test.")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.04))
        )
        .padding(.top, 4)
    }

    private func handleTap(_ game: GameItem) {
        if game.kind.isPlayableDirectly {
            selectedPlayableGame = game
        } else {
            selectedInspectGame = game
        }
    }
}

private struct GameCardView: View {
    let game: GameItem
    let onPrimaryAction: () -> Void
    let onInspect: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(game.kind.accentColor.opacity(0.18))
                    .frame(width: 56, height: 56)
                Image(systemName: iconName)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(game.kind.accentColor)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(game.name)
                    .font(.headline)
                    .foregroundColor(.white)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(game.badgeText)
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(game.kind.accentColor.opacity(0.22))
                        .foregroundColor(game.kind.accentColor)
                        .clipShape(Capsule())

                    if let arch = game.peInfo?.architecture {
                        Text(arch)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    } else {
                        Text(game.config.fpsSummaryLabel)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }

                Text(game.formattedSize)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button(action: onPrimaryAction) {
                HStack(spacing: 4) {
                    Image(systemName: game.kind.isPlayableDirectly ? "play.fill" : "magnifyingglass")
                        .font(.system(size: 11, weight: .bold))
                    Text(game.kind.isPlayableDirectly ? "Play" : "Inspect")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundColor(game.kind.isPlayableDirectly ? .black : .white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(game.kind.isPlayableDirectly ? Color(red: 0.13, green: 0.77, blue: 0.37) : Color.white.opacity(0.14))
                .clipShape(Capsule())
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onPrimaryAction)
        .contextMenu {
            Button(action: onInspect) {
                Label("Inspect / Settings", systemImage: "info.circle")
            }
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var iconName: String {
        switch game.kind {
        case .unityWebGL: return "globe"
        case .unityWindows: return "cube.fill"
        case .windowsExecutable: return "terminal.fill"
        case .html5: return "gamecontroller.fill"
        case .other: return "doc.fill"
        }
    }
}

private struct DocumentPicker: UIViewControllerRepresentable {
    enum Mode {
        case files
        case folder
    }

    let mode: Mode
    let onPick: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let types: [UTType]
        switch mode {
        case .files:
            types = [.item, .zip, .html, .data]
        case .folder:
            types = [.folder]
        }

        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}
