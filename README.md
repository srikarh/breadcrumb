<div align="center">
  <br />
  <img src="assets/icon.png" alt="breadcrumb" width="96" />
  <h1>breadcrumb</h1>
  <p><strong>Your dev context, always remembered.</strong></p>
  <p>
    A passive AI that lives in your menu bar, watching what you work on<br />
    and synthesizing your sessions — entirely on your Mac, no cloud required.
  </p>

  <br />

  <a href="#"><img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat&logo=apple&logoColor=white" alt="macOS 14+" /></a>
  <a href="#"><img src="https://img.shields.io/badge/Swift-6-F05138?style=flat&logo=swift&logoColor=white" alt="Swift 6" /></a>
  <a href="#"><img src="https://img.shields.io/badge/MLX-on--device-0071E3?style=flat&logo=apple&logoColor=white" alt="Apple MLX" /></a>
  <a href="#"><img src="https://img.shields.io/badge/data-local%20only-22C55E?style=flat&logo=lock&logoColor=white" alt="Local Only" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-8B5CF6?style=flat" alt="MIT License" /></a>

  <br /><br />

  <picture>
    <img src="assets/demo.png" alt="breadcrumb demo" width="420" />
  </picture>

  <br /><br />

</div>

---

## The Problem

You've been deep in a complex feature for two hours. A meeting happens. You close your laptop. You come back the next morning and stare at your editor thinking *"...where was I?"*

**breadcrumb** fixes that. It quietly watches your screen in the background, runs a vision model locally on your Mac, and builds a living timeline of your work. Your current focus, which branch you're on, what you were editing — surfaced instantly in your menu bar.

---

## Demo

```
╭──────────────────────────────────────────╮
│  🔭 breadcrumb                ● Tracking │
├──────────────────────────────────────────┤
│                                          │
│  ◎ NOW                                   │
│ ┌──────────────────────────────────────┐ │
│ │ Implementing session synthesis logic │ │
│ │ Xcode · feature/sessions  📄 Engine  │ │
│ │ Writing SwiftData session model and  │ │
│ │ synthesis timer in ObservationEngine │ │
│ └──────────────────────────────────────┘ │
│                                          │
│  ◎ SESSIONS                              │
│  ● MLX integration work      2h 14m  ›  │
│  ● SwiftUI menu bar layout      47m  ›  │
│  ● Initial project setup      1h 3m  ›  │
│                                          │
├──────────────────────────────────────────┤
│  ⏸  📷 Capture                   ⚙  ✕  │
╰──────────────────────────────────────────╯
```

---

## How It Works

```mermaid
flowchart LR
    A["📸 Screenshot\nevery 30s"] --> B["🔍 Qwen2.5-VL\nVision Model"]
    B --> C["📝 Snapshot\nFOCUS · FILE · DETAIL"]
    C --> D["🗄️ SwiftData\nLocal SQLite"]
    D --> E["✨ Session\nSynthesis"]
    E --> F["🍫 Menu Bar\nInstant Context"]
```

| Step | What happens |
|------|-------------|
| **1. Capture** | ScreenCaptureKit grabs the main display every 30 seconds |
| **2. Analyze** | Qwen2.5-VL (1.8 GB, 4-bit quantized) runs on Metal GPU — what's the focus, what file? |
| **3. Annotate** | File extracted from window title (never hallucinated); focus + detail from the model |
| **4. Store** | `ContextSnapshot` written to SwiftData on disk |
| **5. Synthesize** | After a context switch or 2 hours, recent snapshots are collapsed into a `Session` summary |
| **6. Surface** | One-click briefing: what you did, where you left off, which files were touched |

---

## Features

<table>
<tr>
<td width="50%">

**🧠 On-device vision AI**<br />
Qwen2.5-VL-3B runs via Apple MLX — no API keys, no latency, no cost after the first download.

</td>
<td width="50%">

**⚡ Metal GPU acceleration**<br />
Runs on Apple Silicon's Neural Engine and Metal GPU. Fast enough to stay out of your way.

</td>
</tr>
<tr>
<td>

**🌿 Git-aware context**<br />
Knows which branch and repo you're on. Sessions are automatically grouped by work stream.

</td>
<td>

**📋 Instant briefings**<br />
One-click markdown export — paste into your standup, Notion, or a new Claude conversation.

</td>
</tr>
<tr>
<td>

**🔒 100% private**<br />
All data lives in SQLite under your user library. Nothing is ever sent over the network.

</td>
<td>

**🚫 App exclusions**<br />
Never capture 1Password, banking apps, or anything else you specify in Settings.

</td>
</tr>
</table>

---

## Privacy

> [!IMPORTANT]
> breadcrumb never sends your data anywhere. No telemetry. No crash reporting. No analytics.

- ✅ **One network request ever** — the one-time model download (~1.8 GB from HuggingFace)
- ✅ **All inference on-device** — Qwen2.5-VL runs locally on Metal, never hits an API
- ✅ **All data stored locally** — SwiftData / SQLite in your macOS user library
- ✅ **No accounts, no logins** — it just works
- ✅ **You control what's captured** — pause anytime, exclude any app

---

## Requirements

- **macOS 14.0** (Sonoma) or later
- **Apple Silicon** (M1 or newer) — required for MLX Metal acceleration
- ~2 GB free disk space for model weights

---

## Getting Started

### 1. Clone and open

```bash
git clone https://github.com/yourusername/breadcrumb
open breadcrumb/Breadcrumb.xcodeproj
```

### 2. Build and run

Press **⌘R** in Xcode. On first launch, breadcrumb automatically downloads the Qwen2.5-VL model weights (~1.8 GB from HuggingFace). This happens once — subsequent launches load from the local cache.

### 3. Grant permissions

Two macOS permissions are required:

| Permission | Why |
|-----------|-----|
| Screen Recording | To capture screenshots for the vision model |
| Accessibility | To read window titles for work context |

You'll be prompted automatically. Or open them manually via **Settings → Privacy**.

### 4. That's it

Look for the `⊙` icon in your menu bar. breadcrumb is now tracking.

---

## Configuration

Open **Settings** (gear icon in the menu bar):

| Setting | Default | Options |
|---------|---------|---------|
| Capture interval | 30s | 15s · 30s · 1 min · 2 min |
| Session synthesis | 2 hours | 1h · 2h · 4h |
| Excluded apps | — | One app name per line |

---

## Architecture

<details>
<summary><strong>Source layout</strong></summary>

```
breadcrumb/
├── Sources/
│   ├── BreadcrumbApp/
│   │   ├── BreadcrumbApp.swift      ← @main, MenuBarExtra, SwiftData container
│   │   ├── MenuBarView.swift        ← Popover UI (FocusCard, SessionCard, LiveStreamCard)
│   │   └── SettingsView.swift       ← Model info, timing, privacy config
│   ├── Core/
│   │   ├── ObservationEngine.swift  ← Orchestrator — timers, capture loop, synthesis
│   │   ├── ScreenCapture.swift      ← ScreenCaptureKit wrapper
│   │   ├── AppObserver.swift        ← Frontmost app via NSWorkspace + AXUIElement
│   │   ├── GitObserver.swift        ← Branch detection via .git/HEAD
│   │   └── Analyzer.swift           ← Prompt engineering, response parsing
│   ├── Models/
│   │   ├── ContextSnapshot.swift    ← SwiftData: point-in-time observation
│   │   ├── Session.swift            ← SwiftData: synthesized work session
│   │   └── AppContext.swift         ← In-memory current app state
│   └── Services/
│       ├── MLXService.swift         ← Qwen2.5-VL inference (download, load, generate)
│       └── SummaryService.swift     ← Session synthesis orchestrator
└── Breadcrumb.xcodeproj
```

</details>

<details>
<summary><strong>Data flow</strong></summary>

`ObservationEngine` runs two timers:

- **Capture timer** (30s) → `captureNow()` → screenshot → analyze → `ContextSnapshot`
- **Synthesis timer** (2h) → `synthesizeCurrentStream()` → group snapshots → `Session`

Synthesis also fires eagerly on stream boundary changes — if you switch git branches or swap to a completely different app after a long gap, the previous stream is synthesized immediately.

</details>

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Language | Swift 6 |
| UI framework | SwiftUI — `MenuBarExtra` (.window style) |
| Persistence | SwiftData (SQLite) |
| Screen capture | ScreenCaptureKit |
| App context | NSWorkspace + AXUIElement |
| Vision model | Qwen2.5-VL-3B-Instruct (4-bit quantized) |
| Inference | [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm) — Apple MLX |
| GPU | Metal + Apple Neural Engine |

---

## Roadmap

- [ ] Multiple display support
- [ ] Timeline view — visual heatmap of your day
- [ ] Search — find any moment in your work history
- [ ] MCP server — expose context to Claude, Cursor, etc.
- [ ] iCloud sync (opt-in, encrypted)

---

## Contributing

PRs welcome. Open `Breadcrumb.xcodeproj` in Xcode and build with ⌘R.

The whole app is a single SPM package — no external tooling required beyond Xcode 15+ and Apple Silicon.

---

<div align="center">
  <br />
  <sub>Built for developers who context-switch too much.</sub>
  <br />
  <sub>Swift · MLX · Apple Silicon · No telemetry · MIT</sub>
  <br /><br />
</div>
