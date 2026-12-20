import Combine
import Foundation

@MainActor
final class GameLibraryStore: ObservableObject {
    @Published private(set) var games: [GameItem] = []
    @Published var lastErrorMessage: String?

    private let fm = FileManager.default
    let gamesRootURL: URL
    private let metadataURL: URL

    init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.gamesRootURL = documents.appendingPathComponent("Games", isDirectory: true)
        self.metadataURL = documents.appendingPathComponent("games.json")

        try? fm.createDirectory(at: gamesRootURL, withIntermediateDirectories: true)
        load()

        if !games.contains(where: { $0.isBuiltInDemo }) {
            ensureDemoGame()
        }
    }

    func gameDirectoryURL(for item: GameItem) -> URL {
        gamesRootURL.appendingPathComponent(item.folderName, isDirectory: true)
    }

    func entryURL(for item: GameItem, serverBaseURL: URL) -> URL {
        let components = item.entryFileName
            .split(separator: "/")
            .map(String.init)
        return components.reduce(serverBaseURL) { partial, segment in
            partial.appendingPathComponent(segment)
        }
    }

    func importItem(from sourceURL: URL, defaultConfig: GameLaunchConfig) {
        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        do {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: sourceURL.path, isDirectory: &isDir) else {
                lastErrorMessage = "Selected item could not be accessed."
                return
            }

            let rawName = sourceURL.deletingPathExtension().lastPathComponent
            let cleanName = rawName.isEmpty ? "Imported Game" : rawName
            let folderName = sanitizedFolderName(from: cleanName) + "-" + String(UUID().uuidString.prefix(6))
            let destDir = gamesRootURL.appendingPathComponent(folderName, isDirectory: true)
            try fm.createDirectory(at: destDir, withIntermediateDirectories: true)

            if isDir.boolValue {
                let targetSubdir = destDir.appendingPathComponent(sourceURL.lastPathComponent, isDirectory: true)
                try fm.copyItem(at: sourceURL, to: targetSubdir)
            } else {
                let ext = sourceURL.pathExtension.lowercased()
                if ext == "zip" {
                    try ZipExtractor.extract(zipURL: sourceURL, to: destDir)
                } else {
                    let destFile = destDir.appendingPathComponent(sourceURL.lastPathComponent)
                    try fm.copyItem(at: sourceURL, to: destFile)
                }
            }

            let inspection = PEInspector.inspectDirectory(at: destDir)
            let totalSize = directorySize(at: destDir)

            let item = GameItem(
                id: UUID(),
                name: cleanName,
                folderName: folderName,
                entryFileName: inspection.entryFileName,
                kind: inspection.kind,
                peInfo: inspection.peInfo,
                unityBackend: inspection.unityBackend,
                fileSizeBytes: totalSize,
                dateAdded: Date(),
                isBuiltInDemo: false,
                config: defaultConfig
            )

            games.insert(item, at: 0)
            save()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func updateConfig(_ config: GameLaunchConfig, for gameID: UUID) {
        guard let index = games.firstIndex(where: { $0.id == gameID }) else { return }
        games[index].config = config
        save()
    }

    func removeGame(_ item: GameItem) {
        let dir = gameDirectoryURL(for: item)
        try? fm.removeItem(at: dir)
        games.removeAll { $0.id == item.id }
        save()
    }

    func clearImportedGames() {
        let toRemove = games.filter { !$0.isBuiltInDemo }
        for item in toRemove {
            try? fm.removeItem(at: gameDirectoryURL(for: item))
        }
        games.removeAll { !$0.isBuiltInDemo }
        if !games.contains(where: { $0.isBuiltInDemo }) {
            ensureDemoGame()
        }
        save()
    }

    func ensureDemoGame() {
        let folderName = "PocketPC-Demo-Arena"
        let dir = gamesRootURL.appendingPathComponent(folderName, isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)

        let htmlURL = dir.appendingPathComponent("index.html")
        try? Self.demoGameHTML.write(to: htmlURL, atomically: true, encoding: .utf8)

        let size = directorySize(at: dir)
        let demo = GameItem(
            id: UUID(),
            name: "Xbox & 60 FPS Arena (Demo)",
            folderName: folderName,
            entryFileName: "index.html",
            kind: .html5,
            peInfo: nil,
            unityBackend: nil,
            fileSizeBytes: size,
            dateAdded: Date(),
            isBuiltInDemo: true,
            config: .default
        )

        games.removeAll { $0.isBuiltInDemo }
        games.append(demo)
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: metadataURL),
              let decoded = try? JSONDecoder().decode([GameItem].self, from: data) else {
            return
        }
        self.games = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(games) {
            try? data.write(to: metadataURL, options: .atomic)
        }
    }

    private func sanitizedFolderName(from name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let scalars = name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let collapsed = String(scalars).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return collapsed.isEmpty ? "Game" : String(collapsed.prefix(32))
    }

    private func directorySize(at url: URL) -> Int64 {
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var total: Int64 = 0
        while let fileURL = enumerator.nextObject() as? URL {
            guard let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true,
                  let fileSize = values.fileSize else {
                continue
            }
            total += Int64(fileSize)
        }
        return total
    }

    var totalStorageFormatted: String {
        let totalBytes = games.reduce(Int64(0)) { $0 + $1.fileSizeBytes }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: totalBytes)
    }

    private static let demoGameHTML = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="utf-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1.0, user-scalable=no, viewport-fit=cover" />
      <title>PocketPC Arena Demo</title>
      <style>
        * { box-sizing: border-box; margin: 0; padding: 0; user-select: none; -webkit-user-select: none; }
        html, body {
          width: 100%; height: 100%; overflow: hidden;
          background: radial-gradient(circle at 50% 35%, #12202f 0%, #070b12 75%);
          font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif;
          color: #e2e8f0;
        }
        canvas { display: block; width: 100vw; height: 100vh; }
      </style>
    </head>
    <body>
      <canvas id="c"></canvas>
      <script>
        (function () {
          const canvas = document.getElementById('c');
          const ctx = canvas.getContext('2d');
          let w = 0, h = 0, dpr = 1;

          function resize() {
            dpr = Math.min(window.devicePixelRatio || 1, 2);
            w = window.innerWidth;
            h = window.innerHeight;
            canvas.width = Math.floor(w * dpr);
            canvas.height = Math.floor(h * dpr);
            ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
          }
          window.addEventListener('resize', resize);
          resize();

          const player = { x: 0.5, y: 0.5, vx: 0, vy: 0, radius: 22, color: '#22c55e', dash: 0, shield: 0 };
          const particles = [];
          const targets = [];
          let score = 0;
          let paused = false;
          let turbo = false;
          let lastAction = 'Press A/B/X/Y, LB/RB, Start/Select or D-Pad';
          let lastFrame = performance.now();
          let fpsAccum = 0, fpsCount = 0, fpsDisplay = 0;
          const prevButtons = {};

          function spawnBurst(x, y, color, count) {
            for (let i = 0; i < count; i++) {
              const a = Math.random() * Math.PI * 2;
              const sp = 70 + Math.random() * 210;
              particles.push({ x, y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, life: 0.55 + Math.random() * 0.35, color });
            }
          }

          function spawnTarget() {
            targets.push({
              x: 0.14 + Math.random() * 0.72,
              y: 0.22 + Math.random() * 0.56,
              r: 14 + Math.random() * 8,
              hue: 120 + Math.random() * 140
            });
          }
          for (let i = 0; i < 4; i++) spawnTarget();

          function pressed(gp, idx) {
            return Boolean(gp && gp.buttons && gp.buttons[idx] && gp.buttons[idx].pressed);
          }

          function edge(gp, idx, name) {
            const p = pressed(gp, idx);
            const was = Boolean(prevButtons[name]);
            prevButtons[name] = p;
            return p && !was;
          }

          function loop(now) {
            const dt = Math.min((now - lastFrame) / 1000, 0.05);
            lastFrame = now;
            fpsAccum += dt;
            fpsCount += 1;
            if (fpsAccum >= 0.35) {
              fpsDisplay = Math.round(fpsCount / fpsAccum);
              fpsAccum = 0;
              fpsCount = 0;
            }

            const pads = navigator.getGamepads ? navigator.getGamepads() : [];
            const gp = pads[0] || null;

            if (edge(gp, 9, 'Start')) {
              paused = !paused;
              lastAction = paused ? 'START: Paused' : 'START: Resumed';
            }
            if (edge(gp, 8, 'Select')) {
              score = 0;
              targets.length = 0;
              for (let i = 0; i < 4; i++) spawnTarget();
              player.x = 0.5; player.y = 0.5;
              lastAction = 'SELECT: Arena Reset';
              spawnBurst(w * 0.5, h * 0.5, '#38bdf8', 22);
            }

            const px = player.x * w;
            const py = player.y * h;

            if (!paused) {
              const up = pressed(gp, 12);
              const down = pressed(gp, 13);
              const left = pressed(gp, 14);
              const right = pressed(gp, 15);
              turbo = pressed(gp, 4) || pressed(gp, 5);

              let mx = (right ? 1 : 0) - (left ? 1 : 0);
              let my = (down ? 1 : 0) - (up ? 1 : 0);
              if (mx !== 0 && my !== 0) { const inv = 0.7071; mx *= inv; my *= inv; }

              const speed = (turbo ? 0.56 : 0.34);
              player.x = Math.max(0.06, Math.min(0.94, player.x + mx * speed * dt));
              player.y = Math.max(0.14, Math.min(0.90, player.y + my * speed * dt));

              if (edge(gp, 0, 'A')) {
                player.color = '#22c55e';
                player.dash = 0.25;
                lastAction = 'A: Jump / Pulse';
                spawnBurst(px, py, '#22c55e', 18);
              }
              if (edge(gp, 1, 'B')) {
                player.color = '#ef4444';
                lastAction = 'B: Burst';
                spawnBurst(px, py, '#ef4444', 20);
              }
              if (edge(gp, 2, 'X')) {
                player.color = '#3b82f6';
                player.shield = 0.8;
                lastAction = 'X: Shield';
                spawnBurst(px, py, '#3b82f6', 14);
              }
              if (edge(gp, 3, 'Y')) {
                player.color = '#f59e0b';
                spawnTarget();
                lastAction = 'Y: Spawn Target';
                spawnBurst(px, py, '#f59e0b', 16);
              }

              player.dash = Math.max(0, player.dash - dt);
              player.shield = Math.max(0, player.shield - dt);

              const npx = player.x * w, npy = player.y * h;
              for (let i = targets.length - 1; i >= 0; i--) {
                const t = targets[i];
                const tx = t.x * w, ty = t.y * h;
                if (Math.hypot(npx - tx, npy - ty) < player.radius + t.r + (player.dash > 0 ? 18 : 0)) {
                  score += turbo ? 20 : 10;
                  spawnBurst(tx, ty, '#38bdf8', 16);
                  targets.splice(i, 1);
                  spawnTarget();
                }
              }

              for (let i = particles.length - 1; i >= 0; i--) {
                const p = particles[i];
                p.x += p.vx * dt;
                p.y += p.vy * dt;
                p.vx *= 0.96;
                p.vy *= 0.96;
                p.life -= dt;
                if (p.life <= 0) particles.splice(i, 1);
              }
            }

            // Render background grid
            ctx.clearRect(0, 0, w, h);
            ctx.strokeStyle = 'rgba(148, 163, 184, 0.08)';
            ctx.lineWidth = 1;
            const step = 44;
            for (let gx = 0; gx < w; gx += step) {
              ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, h); ctx.stroke();
            }
            for (let gy = 0; gy < h; gy += step) {
              ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke();
            }

            // Targets
            for (const t of targets) {
              const tx = t.x * w, ty = t.y * h;
              ctx.beginPath();
              ctx.arc(tx, ty, t.r, 0, Math.PI * 2);
              ctx.fillStyle = `hsla(${t.hue}, 85%, 60%, 0.25)`;
              ctx.fill();
              ctx.lineWidth = 2.5;
              ctx.strokeStyle = `hsl(${t.hue}, 90%, 66%)`;
              ctx.stroke();
            }

            // Particles
            for (const p of particles) {
              ctx.globalAlpha = Math.max(0, p.life);
              ctx.fillStyle = p.color;
              ctx.beginPath();
              ctx.arc(p.x, p.y, 4, 0, Math.PI * 2);
              ctx.fill();
            }
            ctx.globalAlpha = 1;

            // Player orb
            const drawX = player.x * w, drawY = player.y * h;
            if (player.shield > 0) {
              ctx.beginPath();
              ctx.arc(drawX, drawY, player.radius + 14, 0, Math.PI * 2);
              ctx.strokeStyle = 'rgba(59, 130, 246, 0.85)';
              ctx.lineWidth = 3;
              ctx.stroke();
            }
            ctx.beginPath();
            ctx.arc(drawX, drawY, player.radius + (player.dash > 0 ? 6 : 0), 0, Math.PI * 2);
            ctx.fillStyle = player.color;
            ctx.shadowColor = player.color;
            ctx.shadowBlur = turbo ? 28 : 16;
            ctx.fill();
            ctx.shadowBlur = 0;

            // Center title telemetry
            ctx.textAlign = 'center';
            ctx.fillStyle = 'rgba(226, 232, 240, 0.92)';
            ctx.font = '700 22px -apple-system, sans-serif';
            ctx.fillText(`SCORE ${score}  •  ${fpsDisplay} FPS`, w / 2, 74);
            ctx.fillStyle = 'rgba(148, 163, 184, 0.9)';
            ctx.font = '500 13px -apple-system, sans-serif';
            ctx.fillText(lastAction + (turbo ? '  [TURBO]' : ''), w / 2, 98);

            if (paused) {
              ctx.fillStyle = 'rgba(7, 11, 18, 0.58)';
              ctx.fillRect(0, 0, w, h);
              ctx.fillStyle = '#ffffff';
              ctx.font = '700 32px -apple-system, sans-serif';
              ctx.fillText('PAUSED', w / 2, h / 2);
              ctx.fillStyle = '#94a3b8';
              ctx.font = '500 14px -apple-system, sans-serif';
              ctx.fillText('Press START to resume', w / 2, h / 2 + 28);
            }

            requestAnimationFrame(loop);
          }

          requestAnimationFrame(loop);
        })();
      </script>
    </body>
    </html>
    """
}
