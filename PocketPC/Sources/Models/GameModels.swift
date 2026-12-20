import Foundation
import SwiftUI

enum GameKind: String, Codable, CaseIterable, Hashable {
    case unityWebGL
    case unityWindows
    case windowsExecutable
    case html5
    case other

    var badgeTitle: String {
        switch self {
        case .unityWebGL: return "UNITY WEBGL"
        case .unityWindows: return "UNITY PC"
        case .windowsExecutable: return "WIN .EXE"
        case .html5: return "HTML5"
        case .other: return "FILE"
        }
    }

    var isPlayableDirectly: Bool {
        switch self {
        case .unityWebGL, .html5:
            return true
        case .unityWindows, .windowsExecutable, .other:
            return false
        }
    }

    var accentColor: Color {
        switch self {
        case .unityWebGL: return Color(red: 0.13, green: 0.77, blue: 0.37)
        case .unityWindows: return Color(red: 0.35, green: 0.65, blue: 1.0)
        case .windowsExecutable: return Color(red: 0.96, green: 0.62, blue: 0.04)
        case .html5: return Color(red: 0.22, green: 0.74, blue: 0.97)
        case .other: return Color.gray
        }
    }
}

enum XboxButton: String, Codable, CaseIterable, Identifiable, Hashable {
    case a
    case b
    case x
    case y
    case lb
    case rb
    case start
    case select

    var id: String { rawValue }

    var label: String {
        switch self {
        case .a: return "A"
        case .b: return "B"
        case .x: return "X"
        case .y: return "Y"
        case .lb: return "LB"
        case .rb: return "RB"
        case .start: return "START"
        case .select: return "SELECT"
        }
    }

    var shortLabel: String {
        switch self {
        case .a: return "A"
        case .b: return "B"
        case .x: return "X"
        case .y: return "Y"
        case .lb: return "LB"
        case .rb: return "RB"
        case .start: return "☰"
        case .select: return "⧉"
        }
    }

    var gamepadIndex: Int {
        switch self {
        case .a: return 0
        case .b: return 1
        case .x: return 2
        case .y: return 3
        case .lb: return 4
        case .rb: return 5
        case .select: return 8
        case .start: return 9
        }
    }

    var color: Color {
        switch self {
        case .a: return Color(red: 0.13, green: 0.77, blue: 0.37)
        case .b: return Color(red: 0.94, green: 0.27, blue: 0.27)
        case .x: return Color(red: 0.23, green: 0.51, blue: 0.96)
        case .y: return Color(red: 0.96, green: 0.62, blue: 0.04)
        case .lb, .rb: return Color(red: 0.39, green: 0.45, blue: 0.55)
        case .start, .select: return Color(red: 0.28, green: 0.33, blue: 0.41)
        }
    }

    var defaultKeyName: String {
        switch self {
        case .a: return "Space"
        case .b: return "Escape"
        case .x: return "KeyE"
        case .y: return "KeyR"
        case .lb: return "KeyQ"
        case .rb: return "KeyF"
        case .start: return "Enter"
        case .select: return "Tab"
        }
    }

    var jsKeyValue: String {
        switch self {
        case .a: return " "
        case .b: return "Escape"
        case .x: return "e"
        case .y: return "r"
        case .lb: return "q"
        case .rb: return "f"
        case .start: return "Enter"
        case .select: return "Tab"
        }
    }

    var jsKeyCode: Int {
        switch self {
        case .a: return 32
        case .b: return 27
        case .x: return 69
        case .y: return 82
        case .lb: return 81
        case .rb: return 70
        case .start: return 13
        case .select: return 9
        }
    }
}

enum DPadDirection: String, Codable, CaseIterable, Identifiable, Hashable {
    case up
    case down
    case left
    case right

    var id: String { rawValue }

    var gamepadIndex: Int {
        switch self {
        case .up: return 12
        case .down: return 13
        case .left: return 14
        case .right: return 15
        }
    }

    var jsCode: String {
        switch self {
        case .up: return "ArrowUp"
        case .down: return "ArrowDown"
        case .left: return "ArrowLeft"
        case .right: return "ArrowRight"
        }
    }

    var jsKeyCode: Int {
        switch self {
        case .up: return 38
        case .down: return 40
        case .left: return 37
        case .right: return 39
        }
    }

    var systemImage: String {
        switch self {
        case .up: return "chevron.up"
        case .down: return "chevron.down"
        case .left: return "chevron.left"
        case .right: return "chevron.right"
        }
    }
}

struct PEInfo: Codable, Hashable {
    var isValidPE: Bool
    var architecture: String
    var format: String
    var subsystem: String
    var sectionCount: Int
    var entryPointRVA: String
    var isDotNet: Bool
    var unityBackend: String?
    var graphicsHints: [String]
}

struct GameLaunchConfig: Codable, Hashable {
    var lock60FPS: Bool
    var lockCloudAt60FPS: Bool
    var targetFPS: Int
    var showFPSCounter: Bool
    var showVirtualController: Bool
    var showDPad: Bool
    var controllerOpacity: Double
    var controllerScale: Double
    var hapticsEnabled: Bool
    var cloudStreamURL: String

    static let defaultCloudURL = "https://www.xbox.com/play"

    static let `default` = GameLaunchConfig(
        lock60FPS: true,
        lockCloudAt60FPS: true,
        targetFPS: 60,
        showFPSCounter: true,
        showVirtualController: true,
        showDPad: true,
        controllerOpacity: 0.80,
        controllerScale: 1.0,
        hapticsEnabled: true,
        cloudStreamURL: defaultCloudURL
    )

    init(
        lock60FPS: Bool,
        lockCloudAt60FPS: Bool = true,
        targetFPS: Int,
        showFPSCounter: Bool,
        showVirtualController: Bool,
        showDPad: Bool,
        controllerOpacity: Double,
        controllerScale: Double,
        hapticsEnabled: Bool,
        cloudStreamURL: String = GameLaunchConfig.defaultCloudURL
    ) {
        self.lock60FPS = lock60FPS
        self.lockCloudAt60FPS = lockCloudAt60FPS
        self.targetFPS = targetFPS
        self.showFPSCounter = showFPSCounter
        self.showVirtualController = showVirtualController
        self.showDPad = showDPad
        self.controllerOpacity = controllerOpacity
        self.controllerScale = controllerScale
        self.hapticsEnabled = hapticsEnabled
        self.cloudStreamURL = cloudStreamURL
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let d = GameLaunchConfig.default
        self.lock60FPS = try container.decodeIfPresent(Bool.self, forKey: .lock60FPS) ?? d.lock60FPS
        self.lockCloudAt60FPS = try container.decodeIfPresent(Bool.self, forKey: .lockCloudAt60FPS) ?? d.lockCloudAt60FPS
        self.targetFPS = try container.decodeIfPresent(Int.self, forKey: .targetFPS) ?? d.targetFPS
        self.showFPSCounter = try container.decodeIfPresent(Bool.self, forKey: .showFPSCounter) ?? d.showFPSCounter
        self.showVirtualController = try container.decodeIfPresent(Bool.self, forKey: .showVirtualController) ?? d.showVirtualController
        self.showDPad = try container.decodeIfPresent(Bool.self, forKey: .showDPad) ?? d.showDPad
        self.controllerOpacity = try container.decodeIfPresent(Double.self, forKey: .controllerOpacity) ?? d.controllerOpacity
        self.controllerScale = try container.decodeIfPresent(Double.self, forKey: .controllerScale) ?? d.controllerScale
        self.hapticsEnabled = try container.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? d.hapticsEnabled
        self.cloudStreamURL = try container.decodeIfPresent(String.self, forKey: .cloudStreamURL) ?? d.cloudStreamURL
    }

    var effectiveFPSCap: Int {
        effectiveFPSCap(isCloud: false)
    }

    func effectiveFPSCap(isCloud: Bool) -> Int {
        if isCloud && lockCloudAt60FPS {
            return 60
        }
        return lock60FPS ? 60 : targetFPS
    }

    var fpsSummaryLabel: String {
        if lock60FPS {
            return "60 FPS LOCK"
        } else if targetFPS == 0 {
            return "UNCAPPED"
        } else {
            return "\(targetFPS) FPS CAP"
        }
    }

    var cloudFPSSummaryLabel: String {
        if lockCloudAt60FPS {
            return "CLOUD 60 FPS LOCK"
        }
        return fpsSummaryLabel
    }
}

struct GameItem: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var folderName: String
    var entryFileName: String
    var kind: GameKind
    var peInfo: PEInfo?
    var unityBackend: String?
    var fileSizeBytes: Int64
    var dateAdded: Date
    var isBuiltInDemo: Bool
    var config: GameLaunchConfig

    var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: fileSizeBytes)
    }

    var badgeText: String {
        if let backend = unityBackend, kind == .unityWindows {
            return "UNITY \(backend.uppercased())"
        }
        return kind.badgeTitle
    }
}

@MainActor
final class GlobalSettingsStore: ObservableObject {
    @Published var defaultConfig: GameLaunchConfig {
        didSet { save() }
    }

    private let defaultsKey = "com.pocketpc.globalLaunchConfig.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(GameLaunchConfig.self, from: data) {
            self.defaultConfig = decoded
        } else {
            self.defaultConfig = .default
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(defaultConfig) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    func resetToDefaults() {
        defaultConfig = .default
    }
}
