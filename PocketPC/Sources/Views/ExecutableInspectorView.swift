import SwiftUI
import UIKit

struct ExecutableInspectorView: View {
    let game: GameItem
    let gameDirectoryURL: URL
    let onSaveConfig: (GameLaunchConfig) -> Void
    let onDelete: () -> Void
    let onClose: () -> Void

    @State private var config: GameLaunchConfig
    @State private var showOverlayPreview = false
    @State private var copiedCommand = false

    init(
        game: GameItem,
        gameDirectoryURL: URL,
        onSaveConfig: @escaping (GameLaunchConfig) -> Void,
        onDelete: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.game = game
        self.gameDirectoryURL = gameDirectoryURL
        self.onSaveConfig = onSaveConfig
        self.onDelete = onDelete
        self.onClose = onClose
        _config = State(initialValue: game.config)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(game.kind.accentColor.opacity(0.18))
                                .frame(width: 54, height: 54)
                            Image(systemName: game.kind == .unityWindows ? "cube.fill" : "terminal.fill")
                                .font(.title2)
                                .foregroundColor(game.kind.accentColor)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(game.name)
                                .font(.headline)
                            Text(game.entryFileName)
                                .font(.caption.monospaced())
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                            HStack(spacing: 8) {
                                Text(game.badgeText)
                                    .font(.system(size: 10, weight: .bold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(game.kind.accentColor.opacity(0.22))
                                    .foregroundColor(game.kind.accentColor)
                                    .clipShape(Capsule())
                                Text(game.formattedSize)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Requires External x86 / JIT Backend on iOS", systemImage: "info.circle.fill")
                            .font(.subheadline.bold())
                            .foregroundColor(.orange)

                        Text("PocketPC inspected this Windows binary natively, but stock iOS cannot execute raw x86/x64 Windows .exe code directly without a JIT-enabled translation/VM layer (Apple restricts W^X JIT memory on standard iOS devices).")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text("To play right now:")
                            .font(.caption.bold())
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("• Unity games: export as WebGL (.zip or folder) to run natively inside PocketPC with zero JIT.")
                            Text("• Desktop .exe: use UTM (with JIT enabled via SideStore/StikDebug/TrollStore) or stream from your PC with Moonlight + Sunshine.")
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                if let pe = game.peInfo {
                    Section("Binary Inspection (PE Header)") {
                        infoRow("Valid PE Header", pe.isValidPE ? "Yes" : "No")
                        infoRow("Architecture", pe.architecture)
                        infoRow("Format", pe.format)
                        infoRow("Subsystem", pe.subsystem)
                        infoRow("Sections", "\(pe.sectionCount)")
                        infoRow("Entry Point RVA", pe.entryPointRVA)
                        infoRow(".NET CLR Header", pe.isDotNet ? "Detected" : "None")
                        if let backend = pe.unityBackend {
                            infoRow("Unity Backend", backend)
                        }
                        if !pe.graphicsHints.isEmpty {
                            infoRow("Graphics APIs", pe.graphicsHints.joined(separator: ", "))
                        }
                    }
                }

                Section("Launch Profile") {
                    Toggle("Lock 60 FPS", isOn: $config.lock60FPS)
                        .onChange(of: config.lock60FPS) { _ in onSaveConfig(config) }

                    if !config.lock60FPS {
                        Picker("Target FPS", selection: $config.targetFPS) {
                            Text("30 FPS").tag(30)
                            Text("60 FPS").tag(60)
                            Text("120 FPS").tag(120)
                            Text("Uncapped").tag(0)
                        }
                        .onChange(of: config.targetFPS) { _ in onSaveConfig(config) }
                    }

                    Toggle("Virtual Xbox Controller", isOn: $config.showVirtualController)
                        .onChange(of: config.showVirtualController) { _ in onSaveConfig(config) }

                    Toggle("Show D-Pad", isOn: $config.showDPad)
                        .onChange(of: config.showDPad) { _ in onSaveConfig(config) }

                    Button {
                        showOverlayPreview = true
                    } label: {
                        Label("Test Xbox Controller & 60 FPS Overlay", systemImage: "gamecontroller.fill")
                            .foregroundColor(.green)
                    }
                }

                Section("Wine / Box64 / DXVK Launch Command") {
                    Text(generatedLaunchCommand)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.green)
                        .textSelection(.enabled)

                    Button {
                        UIPasteboard.general.string = generatedLaunchCommand
                        copiedCommand = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            copiedCommand = false
                        }
                    } label: {
                        Label(
                            copiedCommand ? "Copied Launch Command" : "Copy Launch Command",
                            systemImage: copiedCommand ? "checkmark.circle.fill" : "doc.on.doc"
                        )
                    }
                }

                Section {
                    Button(role: .destructive) {
                        onDelete()
                        onClose()
                    } label: {
                        Label("Remove from Library", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Game Inspector")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: onClose)
                }
            }
            .fullScreenCover(isPresented: $showOverlayPreview) {
                GameRuntimeView(
                    game: game,
                    gameDirectoryURL: gameDirectoryURL,
                    initialConfig: config,
                    overlayPreviewOnly: true,
                    onSaveConfig: { updated in
                        config = updated
                        onSaveConfig(updated)
                    },
                    onClose: {
                        showOverlayPreview = false
                    }
                )
            }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.system(.subheadline, design: .monospaced))
                .foregroundColor(.primary)
        }
    }

    private var generatedLaunchCommand: String {
        let fps = config.effectiveFPSCap
        let fpsEnv = fps > 0 ? "DXVK_FRAME_RATE=\(fps) " : ""
        let escapedExe = game.entryFileName.replacingOccurrences(of: "\"", with: "\\\"")
        return "\(fpsEnv)WINEDEBUG=-all box64 wine \"\(escapedExe)\""
    }
}
