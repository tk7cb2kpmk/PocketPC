import Foundation

struct InspectionResult {
    var kind: GameKind
    var entryFileName: String
    var peInfo: PEInfo?
    var unityBackend: String?
}

enum PEInspector {
    static func inspectDirectory(at directoryURL: URL) -> InspectionResult {
        let fm = FileManager.default
        let enumerator = fm.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        var relativePaths: [String] = []
        while let fileURL = enumerator?.nextObject() as? URL {
            let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
            let rel = fileURL.path.replacingOccurrences(of: directoryURL.path + "/", with: "")
            relativePaths.append(rel)
        }

        let lowerMap: [String: String] = Dictionary(
            relativePaths.map { ($0.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        // 1. Check Unity WebGL or HTML5
        let hasWebGLBuild = relativePaths.contains { path in
            let lower = path.lowercased()
            return lower.contains("build/") &&
                (lower.hasSuffix(".wasm") ||
                 lower.hasSuffix(".wasm.gz") ||
                 lower.hasSuffix(".wasm.br") ||
                 lower.hasSuffix(".data") ||
                 lower.hasSuffix(".data.unityweb") ||
                 lower.hasSuffix(".loader.js"))
        }

        let indexEntry = lowerMap["index.html"] ?? relativePaths.first { $0.lowercased().hasSuffix("/index.html") }
        let anyHTMLEntry = indexEntry ?? relativePaths.first { $0.lowercased().hasSuffix(".html") }

        if hasWebGLBuild, let html = anyHTMLEntry {
            return InspectionResult(
                kind: .unityWebGL,
                entryFileName: html,
                peInfo: nil,
                unityBackend: "WebGL"
            )
        }

        // 2. Check Windows Unity desktop build
        let hasUnityPlayerDLL = relativePaths.contains { $0.lowercased().hasSuffix("unityplayer.dll") }
        let hasGameAssemblyDLL = relativePaths.contains { $0.lowercased().hasSuffix("gameassembly.dll") }
        let hasMonoManaged = relativePaths.contains { $0.lowercased().contains("_data/managed/assembly-csharp.dll") }
        let hasIL2CPPData = relativePaths.contains { $0.lowercased().contains("_data/il2cpp_data/") }
        let hasGlobalGameManagers = relativePaths.contains { $0.lowercased().contains("_data/globalgamemanagers") }
        let isUnityWindows = hasUnityPlayerDLL || hasGameAssemblyDLL || hasMonoManaged || hasIL2CPPData || hasGlobalGameManagers

        var unityBackend: String?
        if hasGameAssemblyDLL || hasIL2CPPData {
            unityBackend = "IL2CPP"
        } else if hasMonoManaged {
            unityBackend = "Mono"
        } else if isUnityWindows {
            unityBackend = "Unity"
        }

        // Graphics DLL hints inside directory
        var graphicsHints: [String] = []
        let joinedLower = relativePaths.map { $0.lowercased() }
        if joinedLower.contains(where: { $0.contains("d3d12") || $0.contains("directx12") }) {
            graphicsHints.append("Direct3D 12")
        }
        if joinedLower.contains(where: { $0.contains("d3d11") || $0.contains("directx11") }) {
            graphicsHints.append("Direct3D 11")
        }
        if joinedLower.contains(where: { $0.contains("d3d9") }) {
            graphicsHints.append("Direct3D 9")
        }
        if joinedLower.contains(where: { $0.contains("vulkan") }) {
            graphicsHints.append("Vulkan")
        }
        if joinedLower.contains(where: { $0.contains("opengl") }) {
            graphicsHints.append("OpenGL")
        }

        // 3. Find primary .exe (skip UnityCrashHandler64.exe if possible)
        let exeCandidates = relativePaths.filter { $0.lowercased().hasSuffix(".exe") }
        let primaryExe = exeCandidates.first { !$0.lowercased().contains("unitycrashhandler") && !$0.lowercased().contains("unins") }
            ?? exeCandidates.first

        if let exeRel = primaryExe {
            let exeURL = directoryURL.appendingPathComponent(exeRel)
            var pe = parsePE(at: exeURL)
            pe.unityBackend = unityBackend
            if pe.graphicsHints.isEmpty && !graphicsHints.isEmpty {
                pe.graphicsHints = graphicsHints
            } else {
                for hint in graphicsHints where !pe.graphicsHints.contains(hint) {
                    pe.graphicsHints.append(hint)
                }
            }
            return InspectionResult(
                kind: isUnityWindows ? .unityWindows : .windowsExecutable,
                entryFileName: exeRel,
                peInfo: pe,
                unityBackend: unityBackend
            )
        }

        // 4. Plain HTML5 game
        if let html = anyHTMLEntry {
            return InspectionResult(
                kind: .html5,
                entryFileName: html,
                peInfo: nil,
                unityBackend: nil
            )
        }

        // 5. Fallback
        let fallback = relativePaths.first ?? directoryURL.lastPathComponent
        return InspectionResult(
            kind: .other,
            entryFileName: fallback,
            peInfo: nil,
            unityBackend: unityBackend
        )
    }

    static func parsePE(at fileURL: URL) -> PEInfo {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else {
            return PEInfo(
                isValidPE: false,
                architecture: "Unknown",
                format: "Unreadable",
                subsystem: "Unknown",
                sectionCount: 0,
                entryPointRVA: "N/A",
                isDotNet: false,
                unityBackend: nil,
                graphicsHints: []
            )
        }
        defer { try? handle.close() }

        // Read first 64 KB — sufficient for DOS header, PE header, optional header & section table
        let data = (try? handle.read(upToCount: 65536)) ?? Data()
        return parsePE(data: data)
    }

    static func parsePE(data: Data) -> PEInfo {
        let invalid = PEInfo(
            isValidPE: false,
            architecture: "Unknown",
            format: "Not a valid PE binary",
            subsystem: "Unknown",
            sectionCount: 0,
            entryPointRVA: "N/A",
            isDotNet: false,
            unityBackend: nil,
            graphicsHints: []
        )

        guard data.count >= 0x40 else { return invalid }
        // Check DOS magic "MZ"
        guard data[data.startIndex] == 0x4D, data[data.startIndex + 1] == 0x5A else {
            return invalid
        }

        guard let peOffsetU32 = readUInt32LE(data, at: 0x3C) else { return invalid }
        let peOffset = Int(peOffsetU32)
        guard peOffset >= 0, peOffset + 24 <= data.count else { return invalid }

        // Check PE signature "PE\0\0"
        guard data[data.startIndex + peOffset] == 0x50,
              data[data.startIndex + peOffset + 1] == 0x45,
              data[data.startIndex + peOffset + 2] == 0x00,
              data[data.startIndex + peOffset + 3] == 0x00 else {
            return invalid
        }

        let coffOffset = peOffset + 4
        let machine = readUInt16LE(data, at: coffOffset) ?? 0
        let sectionCount = Int(readUInt16LE(data, at: coffOffset + 2) ?? 0)
        let optHeaderSize = Int(readUInt16LE(data, at: coffOffset + 16) ?? 0)

        let arch: String
        switch machine {
        case 0x014C: arch = "x86 (32-bit)"
        case 0x8664: arch = "x86_64 (64-bit)"
        case 0xAA64: arch = "ARM64"
        case 0x01C4: arch = "ARMv7"
        default: arch = String(format: "0x%04X", machine)
        }

        let optOffset = coffOffset + 20
        var format = "PE"
        var subsystem = "Unknown"
        var entryPointRVA = "N/A"
        var isDotNet = false

        if optHeaderSize >= 2 && optOffset + optHeaderSize <= data.count {
            let optMagic = readUInt16LE(data, at: optOffset) ?? 0
            if optMagic == 0x010B {
                format = "PE32 (32-bit)"
                if let ep = readUInt32LE(data, at: optOffset + 16) {
                    entryPointRVA = String(format: "0x%08X", ep)
                }
                if let sub = readUInt16LE(data, at: optOffset + 68) {
                    subsystem = subsystemName(sub)
                }
                // CLR Runtime Header data directory index 14 (offset 96 + 14*8 = 208)
                if optHeaderSize >= 216, let clrRVA = readUInt32LE(data, at: optOffset + 208) {
                    isDotNet = clrRVA != 0
                }
            } else if optMagic == 0x020B {
                format = "PE32+ (64-bit)"
                if let ep = readUInt32LE(data, at: optOffset + 16) {
                    entryPointRVA = String(format: "0x%08X", ep)
                }
                if let sub = readUInt16LE(data, at: optOffset + 68) {
                    subsystem = subsystemName(sub)
                }
                // CLR Runtime Header data directory index 14 (offset 112 + 14*8 = 224)
                if optHeaderSize >= 232, let clrRVA = readUInt32LE(data, at: optOffset + 224) {
                    isDotNet = clrRVA != 0
                }
            }
        }

        return PEInfo(
            isValidPE: true,
            architecture: arch,
            format: format,
            subsystem: subsystem,
            sectionCount: sectionCount,
            entryPointRVA: entryPointRVA,
            isDotNet: isDotNet,
            unityBackend: nil,
            graphicsHints: []
        )
    }

    private static func subsystemName(_ value: UInt16) -> String {
        switch value {
        case 1: return "Native"
        case 2: return "Windows GUI"
        case 3: return "Windows Console"
        case 9: return "Windows CE"
        case 10: return "EFI Application"
        default: return "Subsystem \(value)"
        }
    }

    private static func readUInt16LE(_ data: Data, at offset: Int) -> UInt16? {
        guard offset >= 0, offset + 2 <= data.count else { return nil }
        let base = data.startIndex + offset
        return UInt16(data[base]) | (UInt16(data[base + 1]) << 8)
    }

    private static func readUInt32LE(_ data: Data, at offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= data.count else { return nil }
        let base = data.startIndex + offset
        return UInt32(data[base])
            | (UInt32(data[base + 1]) << 8)
            | (UInt32(data[base + 2]) << 16)
            | (UInt32(data[base + 3]) << 24)
    }
}
