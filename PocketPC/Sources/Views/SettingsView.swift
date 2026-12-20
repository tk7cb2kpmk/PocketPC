import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settingsStore: GlobalSettingsStore
    @EnvironmentObject private var library: GameLibraryStore
    @State private var showClearConfirm = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Default Frame Rate") {
                    Toggle("Lock 60 FPS", isOn: $settingsStore.defaultConfig.lock60FPS)

                    if !settingsStore.defaultConfig.lock60FPS {
                        Picker("Target FPS", selection: $settingsStore.defaultConfig.targetFPS) {
                            Text("30 FPS").tag(30)
                            Text("60 FPS").tag(60)
                            Text("120 FPS (ProMotion)").tag(120)
                            Text("Uncapped").tag(0)
                        }
                    }

                    Toggle("Show Live FPS Counter", isOn: $settingsStore.defaultConfig.showFPSCounter)
                }

                Section("Cloud Gaming") {
                    Toggle("Lock Cloud at 60 FPS", isOn: $settingsStore.defaultConfig.lockCloudAt60FPS)

                    TextField("Cloud Stream URL", text: $settingsStore.defaultConfig.cloudStreamURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.subheadline.monospaced())

                    Text("When enabled, PocketPC locks display pacing, requestAnimationFrame, and video frame callbacks to 60 FPS while streaming cloud games.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Section("Virtual Xbox Controller") {
                    Toggle("Enable by Default", isOn: $settingsStore.defaultConfig.showVirtualController)
                    Toggle("Show D-Pad", isOn: $settingsStore.defaultConfig.showDPad)
                    Toggle("Haptic Feedback", isOn: $settingsStore.defaultConfig.hapticsEnabled)

                    VStack(alignment: .leading) {
                        Text("Button Opacity: \(Int(settingsStore.defaultConfig.controllerOpacity * 100))%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Slider(value: $settingsStore.defaultConfig.controllerOpacity, in: 0.25...1.0, step: 0.05)
                    }

                    VStack(alignment: .leading) {
                        Text("Button Scale: \(Int(settingsStore.defaultConfig.controllerScale * 100))%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Slider(value: $settingsStore.defaultConfig.controllerScale, in: 0.75...1.25, step: 0.05)
                    }
                }

                Section("Xbox Button Mapping") {
                    ForEach(XboxButton.allCases) { button in
                        HStack {
                            Circle()
                                .fill(button.color)
                                .frame(width: 10, height: 10)
                            Text(button.label)
                                .font(.subheadline.bold())
                            Spacer()
                            Text("Pad #\(button.gamepadIndex)  •  \(button.defaultKeyName)")
                                .font(.caption.monospaced())
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section("Storage & Library") {
                    HStack {
                        Text("Imported Storage")
                        Spacer()
                        Text(library.totalStorageFormatted)
                            .foregroundColor(.secondary)
                    }

                    Button("Restore Demo Arena") {
                        library.ensureDemoGame()
                    }

                    Button("Reset Default Settings") {
                        settingsStore.resetToDefaults()
                    }

                    Button("Clear Imported Games", role: .destructive) {
                        showClearConfirm = true
                    }
                }

                Section("About PocketPC") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    Text("PocketPC runs Unity WebGL and HTML5 builds locally with a 60 FPS lock shim and W3C Xbox Gamepad injection. Raw Windows x86/x64 .exe files are inspected natively (PE32/PE32+ & Unity Mono/IL2CPP detection) and prepared with launch profiles for JIT/VM or PC streaming backends.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Settings")
            .alert("Clear Imported Games?", isPresented: $showClearConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Clear All", role: .destructive) {
                    library.clearImportedGames()
                }
            } message: {
                Text("This deletes all imported game files from PocketPC while keeping the built-in demo arena.")
            }
        }
    }
}
