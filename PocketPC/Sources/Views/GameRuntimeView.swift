import SwiftUI
import WebKit

struct GameRuntimeView: View {
    let game: GameItem
    let gameDirectoryURL: URL
    let initialConfig: GameLaunchConfig
    let overlayPreviewOnly: Bool
    let cloudURL: URL?
    let onSaveConfig: (GameLaunchConfig) -> Void
    let onClose: () -> Void

    @StateObject private var framePacer = FramePacer()
    @StateObject private var inputState = ControllerInputState()

    @State private var config: GameLaunchConfig
    @State private var server: LocalHTTPServer?
    @State private var launchURL: URL?
    @State private var serverError: String?
    @State private var showQuickSettings = false
    @State private var webViewRef: WKWebView?

    private var isCloudMode: Bool { cloudURL != nil }

    init(
        game: GameItem,
        gameDirectoryURL: URL,
        initialConfig: GameLaunchConfig,
        overlayPreviewOnly: Bool = false,
        cloudURL: URL? = nil,
        onSaveConfig: @escaping (GameLaunchConfig) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.game = game
        self.gameDirectoryURL = gameDirectoryURL
        self.initialConfig = initialConfig
        self.overlayPreviewOnly = overlayPreviewOnly
        self.cloudURL = cloudURL
        self.onSaveConfig = onSaveConfig
        self.onClose = onClose
        _config = State(initialValue: initialConfig)
    }

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.06, blue: 0.09)
                .ignoresSafeArea()

            if overlayPreviewOnly {
                overlayPreviewBackground
            } else if let url = launchURL {
                GameWebView(
                    url: url,
                    initialTargetFPS: config.effectiveFPSCap(isCloud: isCloudMode),
                    initialCloud60Lock: isCloudMode && config.lockCloudAt60FPS,
                    onWebViewReady: { wv in
                        self.webViewRef = wv
                        self.applyFrameRateSettings()
                    }
                )
                .ignoresSafeArea()
            } else if let error = serverError {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.orange)
                    Text("Failed to Start Runtime")
                        .font(.headline)
                    Text(error)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                    Button("Close", action: onClose)
                        .buttonStyle(.borderedProminent)
                }
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(.green)
                    Text(isCloudMode ? "Connecting to cloud stream..." : "Starting local runtime...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }

            // Virtual Xbox Controller Overlay
            if config.showVirtualController {
                VirtualXboxControllerView(
                    inputState: inputState,
                    showDPad: config.showDPad,
                    opacity: config.controllerOpacity,
                    scale: config.controllerScale
                )
            }

            // Top HUD bar
            VStack {
                HStack(spacing: 10) {
                    Button {
                        cleanup()
                        onSaveConfig(config)
                        onClose()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.black.opacity(0.65))
                            .clipShape(Circle())
                    }

                    if config.showFPSCounter {
                        let isLocked = isCloudMode ? config.lockCloudAt60FPS : config.lock60FPS
                        HStack(spacing: 6) {
                            Circle()
                                .fill(isLocked ? Color.green : Color.cyan)
                                .frame(width: 7, height: 7)
                            Text("\(Int(framePacer.currentFPS.rounded())) FPS")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                            Text("•")
                                .foregroundColor(.white.opacity(0.45))
                            Text(isCloudMode ? config.cloudFPSSummaryLabel : config.fpsSummaryLabel)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(isLocked ? Color.green : Color.cyan)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.65))
                        .clipShape(Capsule())
                    }

                    Spacer()

                    if isCloudMode {
                        Button {
                            config.lockCloudAt60FPS.toggle()
                            applyFrameRateSettings()
                            onSaveConfig(config)
                        } label: {
                            Text(config.lockCloudAt60FPS ? "CLOUD 60 LOCK" : "CLOUD UNLOCKED")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(config.lockCloudAt60FPS ? .black : .white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(config.lockCloudAt60FPS ? Color.green : Color.black.opacity(0.65))
                                .clipShape(Capsule())
                        }
                    } else {
                        Button {
                            config.lock60FPS.toggle()
                            applyFrameRateSettings()
                            onSaveConfig(config)
                        } label: {
                            Text(config.lock60FPS ? "60 LOCK ON" : "60 LOCK OFF")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(config.lock60FPS ? .black : .white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(config.lock60FPS ? Color.green : Color.black.opacity(0.65))
                                .clipShape(Capsule())
                        }
                    }

                    Button {
                        showQuickSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.black.opacity(0.65))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                Spacer()
            }
        }
        .statusBarHidden(true)
        .onAppear {
            setupControllerBridge()
            inputState.hapticsEnabled = config.hapticsEnabled
            framePacer.start(targetFPS: config.effectiveFPSCap(isCloud: isCloudMode))
            if let cloudURL = cloudURL {
                self.launchURL = cloudURL
            } else if !overlayPreviewOnly {
                startLocalServer()
            }
        }
        .onDisappear {
            cleanup()
            onSaveConfig(config)
        }
        .sheet(isPresented: $showQuickSettings) {
            quickSettingsSheet
        }
    }

    private var overlayPreviewBackground: some View {
        VStack(spacing: 12) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 46))
                .foregroundColor(.green)
            Text("Controller & FPS Overlay Preview")
                .font(.title3.bold())
            Text(game.name)
                .font(.subheadline)
                .foregroundColor(.secondary)

            HStack(spacing: 8) {
                ForEach(XboxButton.allCases) { btn in
                    Text(btn.label)
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(inputState.pressedButtons.contains(btn) ? btn.color : Color.white.opacity(0.08))
                        .cornerRadius(6)
                }
            }
            .padding(.top, 6)

            if !inputState.pressedDPad.isEmpty {
                Text("D-Pad: " + inputState.pressedDPad.map { $0.rawValue.uppercased() }.sorted().joined(separator: " + "))
                    .font(.caption.monospaced())
                    .foregroundColor(.cyan)
            }
        }
        .padding()
    }

    private var quickSettingsSheet: some View {
        NavigationStack {
            Form {
                Section("Frame Rate & Cloud") {
                    if isCloudMode {
                        Toggle("Lock Cloud at 60 FPS", isOn: $config.lockCloudAt60FPS)
                            .onChange(of: config.lockCloudAt60FPS) { _ in
                                applyFrameRateSettings()
                                onSaveConfig(config)
                            }
                    }

                    Toggle("Lock 60 FPS", isOn: $config.lock60FPS)
                        .onChange(of: config.lock60FPS) { _ in
                            applyFrameRateSettings()
                            onSaveConfig(config)
                        }

                    if !config.lock60FPS && !(isCloudMode && config.lockCloudAt60FPS) {
                        Picker("Target FPS", selection: $config.targetFPS) {
                            Text("30 FPS").tag(30)
                            Text("60 FPS").tag(60)
                            Text("120 FPS (ProMotion)").tag(120)
                            Text("Uncapped").tag(0)
                        }
                        .onChange(of: config.targetFPS) { _ in
                            applyFrameRateSettings()
                            onSaveConfig(config)
                        }
                    }

                    Toggle("Show FPS Counter", isOn: $config.showFPSCounter)
                        .onChange(of: config.showFPSCounter) { _ in onSaveConfig(config) }
                }

                Section("Virtual Xbox Controller") {
                    Toggle("Show Virtual Controller", isOn: $config.showVirtualController)
                        .onChange(of: config.showVirtualController) { _ in onSaveConfig(config) }
                    Toggle("Show D-Pad", isOn: $config.showDPad)
                        .onChange(of: config.showDPad) { _ in onSaveConfig(config) }
                    Toggle("Haptic Feedback", isOn: $config.hapticsEnabled)
                        .onChange(of: config.hapticsEnabled) { newVal in
                            inputState.hapticsEnabled = newVal
                            onSaveConfig(config)
                        }

                    VStack(alignment: .leading) {
                        Text("Opacity: \(Int(config.controllerOpacity * 100))%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Slider(value: $config.controllerOpacity, in: 0.25...1.0, step: 0.05)
                            .onChange(of: config.controllerOpacity) { _ in onSaveConfig(config) }
                    }

                    VStack(alignment: .leading) {
                        Text("Scale: \(Int(config.controllerScale * 100))%")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Slider(value: $config.controllerScale, in: 0.75...1.25, step: 0.05)
                            .onChange(of: config.controllerScale) { _ in onSaveConfig(config) }
                    }
                }

                if let hwName = inputState.connectedHardwareControllerName {
                    Section("Bluetooth Controller") {
                        Label("Connected: \(hwName)", systemImage: "checkmark.circle.fill")
                            .foregroundColor(.green)
                    }
                }
            }
            .navigationTitle("Runtime Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showQuickSettings = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func setupControllerBridge() {
        inputState.onButtonChange = { button, pressed in
            sendGamepadButtonEvent(
                index: button.gamepadIndex,
                pressed: pressed,
                key: button.jsKeyValue,
                code: button.defaultKeyName,
                keyCode: button.jsKeyCode
            )
        }

        inputState.onDPadChange = { direction, pressed in
            sendGamepadButtonEvent(
                index: direction.gamepadIndex,
                pressed: pressed,
                key: direction.jsCode,
                code: direction.jsCode,
                keyCode: direction.jsKeyCode
            )
        }
    }

    private func startLocalServer() {
        let srv = LocalHTTPServer(rootDirectory: gameDirectoryURL)
        self.server = srv
        srv.start { result in
            switch result {
            case .success(let baseURL):
                let segments = game.entryFileName.split(separator: "/").map(String.init)
                let finalURL = segments.reduce(baseURL) { partial, segment in
                    partial.appendingPathComponent(segment)
                }
                self.launchURL = finalURL
            case .failure(let error):
                self.serverError = error.localizedDescription
            }
        }
    }

    private func cleanup() {
        inputState.releaseAll()
        framePacer.stop()
        server?.stop()
        server = nil
    }

    private func applyFrameRateSettings() {
        let fps = config.effectiveFPSCap(isCloud: isCloudMode)
        let cloudLocked = isCloudMode && config.lockCloudAt60FPS
        framePacer.updateTargetFPS(fps)
        pushTargetFPS(fps)
        pushCloud60Lock(cloudLocked)
    }

    private func pushTargetFPS(_ fps: Int) {
        let js = "if (window.__pocketPCSetFPS) { window.__pocketPCSetFPS(\(fps)); }"
        webViewRef?.evaluateJavaScript(js, completionHandler: nil)
    }

    private func pushCloud60Lock(_ locked: Bool) {
        let js = "if (window.__pocketPCSetCloud60Lock) { window.__pocketPCSetCloud60Lock(\(locked ? "true" : "false")); }"
        webViewRef?.evaluateJavaScript(js, completionHandler: nil)
    }

    private func sendGamepadButtonEvent(index: Int, pressed: Bool, key: String, code: String, keyCode: Int) {
        guard let webView = webViewRef else { return }
        let escapedKey = key == "\\" ? "\\\\" : (key == "\"" ? "\\\"" : key)
        let js = """
        if (window.__pocketPCSetButton) {
          window.__pocketPCSetButton(\(index), \(pressed ? "true" : "false"), "\(escapedKey)", "\(code)", \(keyCode));
        }
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }
}

private struct GameWebView: UIViewRepresentable {
    let url: URL
    let initialTargetFPS: Int
    let initialCloud60Lock: Bool
    let onWebViewReady: (WKWebView) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let contentController = WKUserContentController()
        let script = WKUserScript(
            source: Self.runtimeBridgeScript(initialFPS: initialTargetFPS, initialCloud60Lock: initialCloud60Lock),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        contentController.addUserScript(script)
        config.userContentController = contentController

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.load(URLRequest(url: url))

        DispatchQueue.main.async {
            onWebViewReady(webView)
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // Updates are pushed dynamically via evaluateJavaScript.
    }

    private static func runtimeBridgeScript(initialFPS: Int, initialCloud60Lock: Bool) -> String {
        """
        (function () {
          if (window.__pocketPCInitialized) return;
          window.__pocketPCInitialized = true;

          // 1. Virtual Xbox Controller (W3C Standard Gamepad API)
          var buttons = [];
          for (var i = 0; i < 17; i++) {
            buttons.push({ pressed: false, touched: false, value: 0 });
          }
          var axes = [0, 0, 0, 0];

          var virtualGamepad = {
            id: 'Xbox Wireless Controller (STANDARD GAMEPAD Vendor: 045e Product: 0b13)',
            index: 0,
            connected: true,
            timestamp: performance.now(),
            mapping: 'standard',
            axes: axes,
            buttons: buttons
          };

          var originalGetGamepads = navigator.getGamepads ? navigator.getGamepads.bind(navigator) : function () { return []; };
          try {
            Object.defineProperty(navigator, 'getGamepads', {
              configurable: true,
              value: function () {
                var real = [];
                try { real = Array.from(originalGetGamepads() || []); } catch (_) {}
                real[0] = virtualGamepad;
                return real;
              }
            });
          } catch (_) {}

          function dispatchConnect() {
            try {
              var evt = new Event('gamepadconnected');
              evt.gamepad = virtualGamepad;
              window.dispatchEvent(evt);
            } catch (_) {}
          }
          window.addEventListener('DOMContentLoaded', dispatchConnect);
          setTimeout(dispatchConnect, 250);

          window.__pocketPCSetButton = function (index, pressed, key, code, keyCode) {
            if (index >= 0 && index < buttons.length) {
              buttons[index].pressed = pressed;
              buttons[index].touched = pressed;
              buttons[index].value = pressed ? 1 : 0;
              virtualGamepad.timestamp = performance.now();
            }
            // Mirror D-Pad to left stick axes for broader game compatibility
            axes[0] = (buttons[15].pressed ? 1 : 0) - (buttons[14].pressed ? 1 : 0);
            axes[1] = (buttons[13].pressed ? 1 : 0) - (buttons[12].pressed ? 1 : 0);

            try {
              var type = pressed ? 'keydown' : 'keyup';
              var ev = new KeyboardEvent(type, {
                key: key,
                code: code,
                keyCode: keyCode,
                which: keyCode,
                bubbles: true,
                cancelable: true
              });
              window.dispatchEvent(ev);
              document.dispatchEvent(ev);
            } catch (_) {}
          };

          // 2. FPS Lock + Cloud 60 FPS video/frame pacing shim
          var nativeRAF = window.requestAnimationFrame.bind(window);
          var targetFPS = \(initialFPS);
          var cloud60Locked = \(initialCloud60Lock ? "true" : "false");
          var lastDelivered = 0;
          var lastVideoDelivered = 0;

          function currentMinInterval() {
            var effectiveFPS = cloud60Locked ? 60 : targetFPS;
            return effectiveFPS > 0 ? (1000 / effectiveFPS) : 0;
          }

          window.__pocketPCSetFPS = function (fps) {
            targetFPS = fps > 0 ? fps : 0;
          };

          window.__pocketPCSetCloud60Lock = function (locked) {
            cloud60Locked = Boolean(locked);
            if (cloud60Locked) {
              targetFPS = 60;
            }
          };

          window.requestAnimationFrame = function (callback) {
            var minInterval = currentMinInterval();
            if (minInterval <= 0) {
              return nativeRAF(callback);
            }
            function step(ts) {
              var interval = currentMinInterval();
              if (interval <= 0 || lastDelivered === 0 || (ts - lastDelivered) >= (interval - 1.5)) {
                lastDelivered = ts;
                callback(ts);
              } else {
                nativeRAF(step);
              }
            }
            return nativeRAF(step);
          };

          // Clamp cloud stream video frame callbacks to 60 FPS when enabled
          try {
            if (typeof HTMLVideoElement !== 'undefined' && HTMLVideoElement.prototype.requestVideoFrameCallback) {
              var nativeRVFC = HTMLVideoElement.prototype.requestVideoFrameCallback;
              HTMLVideoElement.prototype.requestVideoFrameCallback = function (callback) {
                var self = this;
                if (!cloud60Locked && currentMinInterval() <= 0) {
                  return nativeRVFC.call(self, callback);
                }
                function videoStep(now, metadata) {
                  var interval = currentMinInterval();
                  if (interval <= 0 || lastVideoDelivered === 0 || (now - lastVideoDelivered) >= (interval - 1.5)) {
                    lastVideoDelivered = now;
                    callback(now, metadata);
                  } else {
                    nativeRVFC.call(self, videoStep);
                  }
                }
                return nativeRVFC.call(self, videoStep);
              };
            }
          } catch (_) {}
        })();
        """
    }
}
