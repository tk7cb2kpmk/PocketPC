# PocketPC

An iOS game launcher & runtime app built in **SwiftUI** with **XcodeGen** and an automated **GitHub Actions `build-ipa.yml`** workflow that builds an unsigned `.ipa` for sideloading.

## Features

- **Import from Files** — Import `.zip` archives, `.html` games, Unity WebGL/PC folders, or Windows `.exe` binaries directly from the iOS Files app.
- **60 FPS Lock & Live FPS Counter** — Lock rendering to `60 FPS` (or switch to `30`, `120`, or `Uncapped`) using `CADisplayLink` (`CAFrameRateRange`) on iOS and a `requestAnimationFrame` pacing shim inside the embedded WebGL runtime.
- **Multi-Touch Virtual Xbox Controller** — Full multi-touch overlay (`UIKit`-backed so you can press multiple buttons simultaneously) with:
  - Face buttons: **A**, **B**, **X**, **Y**
  - Bumpers: **LB**, **RB**
  - Menu buttons: **Start**, **Select**
  - Optional **D-Pad**, opacity/scale sliders, haptic feedback, and physical Bluetooth Xbox controller (`GCController`) sync.
  - Injects both **W3C Standard Gamepad API** (`navigator.getGamepads()`) and keyboard events (`Space`, `Escape`, `E`, `R`, `Q`, `F`, `Enter`, `Tab`, arrows).
- **PE32/PE32+ & Unity Build Inspector** — Parses Windows `.exe` headers in pure Swift to detect architecture (`x86`, `x86_64`, `ARM64`), subsystem (`GUI`/`Console`), `.NET` CLR presence, Unity engine backend (`Mono` vs `IL2CPP` vs `WebGL`), and graphics API hints (`Direct3D 9/11/12`, `Vulkan`, `OpenGL`).
- **Built-in Demo Arena** — Includes an interactive HTML5 canvas game on first launch so you can immediately verify the 60 FPS lock and Xbox controller overlay.

## What Runs Directly vs. Requires an External Backend

| Format | In-App Status | Notes |
| --- | --- | --- |
| **Unity WebGL** (`.zip` / folder) | Runs directly | Served over `127.0.0.1` via embedded `Network.framework` HTTP server with COOP/COEP headers, 60 FPS lock shim, and Xbox controller injection. |
| **HTML5 / Canvas / WASM games** | Runs directly | Same runtime & virtual controller bridge. |
| **Windows `.exe` & Desktop Unity PC builds** | Inspect + Launch Profile | Stock iOS blocks JIT/W^X translation required to run raw x86/x64 Windows code directly. PocketPC inspects the binary, generates a `DXVK_FRAME_RATE` + `box64 wine` launch command, and lets you preview the controller/FPS overlay. To execute raw `.exe` games on iOS, use a JIT-enabled VM/emulator (e.g. **UTM** with SideStore/StikDebug/TrollStore) or stream from a PC (**Moonlight + Sunshine**). |

## Build the IPA on GitHub

1. Push the contents of this folder (`PocketPC/`) to the root of a GitHub repository.
2. Open the **Actions** tab → **Build iOS IPA** → **Run workflow** (it also runs automatically on push to `main` or `master`).
3. Download the **`PocketPC-unsigned-ipa`** artifact containing `PocketPC.ipa`.
4. Sideload `PocketPC.ipa` using **SideStore**, **AltStore**, **Sideloadly**, or **TrollStore**.

## Local Project Layout

- `.github/workflows/build-ipa.yml` — Unsigned iOS Release build & `.ipa` packaging workflow
- `project.yml` — XcodeGen spec (`iOS 16.0+`, `Swift 5.9`)
- `PocketPC/Info.plist` — App metadata (`UIFileSharingEnabled`, local networking, landscape orientations)
- `PocketPC/Sources/` — SwiftUI views, PE parser, local HTTP server, ZIP extractor, frame pacer, and multi-touch Xbox controller
- `PocketPC/Assets.xcassets/` — App icon and accent color catalog
