<p align="center">
  <img src="Assets/SeekerIcon-LensDark.png" width="140" alt="Seeker App Icon" />
</p>

<h1 align="center">Seeker</h1>

<p align="center">
  <strong>A calm, native Markdown writer, CRT phosphor terminal, EPUB/PDF e-reader, and heirloom leather study Bible crafted to feel as close to an e-ink display as a laptop screen can get — natively built for macOS and Linux.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/status-v0.4.0--beta-E89D3C?style=flat-square&labelColor=1B1C1A" alt="Beta Status" />
  <img src="https://img.shields.io/badge/macOS-14%2B%20SwiftUI-2EC4B6?style=flat-square&labelColor=1B1C1A" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Linux-Qt%206%20%2F%20C%2B%2B17-60A5FA?style=flat-square&labelColor=1B1C1A" alt="Linux Qt 6 / C++17" />
  <img src="https://img.shields.io/badge/built%20with-Gemini%20Neon-A855F7?style=flat-square&labelColor=1B1C1A" alt="Built with Gemini Neon" />
  <img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square&labelColor=1B1C1A" alt="MIT License" />
</p>

---

## Screenshot

<p align="center">
  <img src="Assets/Screenshots/seeker-editor-settings.png" alt="Seeker Markdown Editor with E-Ink and Typography Settings" width="100%" />
  <br />
  <em>Distraction-free Markdown editor with calibrated e-ink paper surface and live typography controls</em>
</p>

---

## Why Seeker?

Most Markdown editors feel like IDEs, and most desktop e-readers feel harsh and glossy on an LCD screen. **Seeker** is built as a quiet, paper-like sanctuary for reading and writing — combining a distraction-free Markdown notebook with a native EPUB library in one lightweight macOS app.

Built as a sibling app to [**Diver**](https://github.com/mumeez/Diver) using **100% native platform stacks** — **Swift / SwiftUI + AppKit** on macOS and **C++17 / Qt 6 Quick + GLSL Shaders** on Linux (`linux/`):

- **Zero Electron, zero web views** — instant startup and crisp native typography on both macOS and Linux.
- **Authentic e-ink surface** — calibrated matte paper palettes, procedural micro-paper diffuser grain, and a Kindle/Kobo-style **Frontlight Warmth** slider.
- **Calm, minimal chrome** — opens straight into a focused page with quiet controls, full keyboard shortcuts, a Command Palette (Linux `Ctrl+P`), and a shared Ghostty-style config file at `~/.config/seeker/config` + `~/Documents/Seeker/` data directory across macOS and Linux.

> **Note:** Seeker is currently in **Beta (`v0.4.0-beta`)** with native **macOS** (`Sources/`) and **Linux / Omarchy** (`linux/`) implementations sharing one config and data layout. Feedback and ideas are very welcome!

---

## Features

### Authentic E-Ink Surface & Typography
- **6 Calibrated E-Ink Themes:**
  - *Paper (4):* Carta Day, Kindle Warm, reMarkable Matte, Book Paper.
  - *Night (2):* E-Ink Night, Amber Lamp.
- **Tactile Paper Controls:** Adjustable **Frontlight Warmth** slider and procedural **Matte Paper Grain** diffuser to cut LCD glare.
- **Book-Grade Typefaces & Adjustable Reading Width:** Switch between Charter, Iowan Old Style, Baskerville, Georgia, New York, Menlo Mono, and Clean Sans — with shared font size, line spacing, and adjustable reading width/margins (*Narrow*, *Medium*, *Wide*, *Full*, or custom measure) across Editor, E-Reader, and E-Ink Bible.

### Minimal Blank-Page Markdown Writer
- Opens directly into a focused, auto-focused Markdown page with three quiet corner controls:
  - **Top-left (`⌘\`):** Toggle the Editor Sidebar (New, Save, Save As, Open, Notes list, Markdown Preview, Outline headings, and word count).
  - **Top-right (`⌘E`):** Flip seamlessly to E-Reader Mode.
  - **Bottom-left (`⌘,`):** Persistent Settings Gear.
- Built-in Markdown shortcuts for bold/italic, links, task checkboxes (`-[]`, `-[ ]`, or clickable `- [ ]`), full-content note search, list indentation, and live rendered preview (`⌘⇧P`), with automatic saving to `~/Documents/Seeker/Notes`.

### Virtual CRT Terminal & Mechanical Typewriter Modes (`⌘⇧W` / `Ctrl+1`)
- **Virtual CRT Phosphor Terminal (macOS & Flagship Linux Mode):**
  - **3 Low-Glare Phosphor Presets:** *P3 Amber*, *P31 Green*, and *P1 Paper-White*.
  - **GPU CRT Effects & Kitty-Style Laser Cursor Trail (Linux):** Real-time GLSL CRT shader (tunable barrel curvature, scanlines, subtle RGB aperture grille, phosphor bloom, and gentle flicker) plus a spring-damped **Kitty-style laser block cursor trail (`cursor_trail`)** and procedural mechanical switch audio.
- **Mechanical Typewriter Mode (macOS):**
  - **1910s Classic Black** & **1980s Retro Cream** machines with procedural `AVAudioEngine` sound synthesis (mechanical key clacks, spacebar thump, right-margin bell, and carriage return zip).

### Virtual Bible Mode (`⌘⇧B` · Optional Bottom-Center `Bible` Tab)
- **3 Open-Licensed Translations Across All 66 Books** (powered by the [Free Use Bible API](https://bible.helloao.org) with automatic persistent offline caching in `~/Documents/Seeker/BibleCache/`):
  - **KJV** — King James Version (1769) (*Public Domain*)
  - **BSB** — Berean Standard Bible (*Public Domain · CC0 1.0*)
  - **FBV** — Free Bible Version (*CC BY-SA 4.0*, © Dr. Jonathan Gallagher / Free Bible Ministry)
- **Virtual Heirloom Leather Bible:** 5 goatskin editions (*Imperial Blue*, *British Tan*, *Firebrick Red*, *Black Goatskin*, *Forest Green*) with Full/Half/No Yapp overhang, gold perimeter tooling, red-under-gold art-gilt page edges, 3 satin ribbons, and page turns — or toggle off for the minimal E-Ink Reader look.
- **Flexible Study Layouts:** Switch between **Single / Double Column** and **Verse-by-Verse / Paragraph**, adjust reading width & margins, or enable **Parallel Split** to compare two translations side-by-side.
- **Study Margin Sidebar:** Personal verse margin notes, color highlights, whole-Bible offline search, and curated KJV cross-references — plus an optional toggle in **Settings → General → Show Bible Tab** for users who prefer to hide the bottom-center tab.

### EPUB / PDF Library & Focused E-Reader
- **Clean Library Grid (`⌘L`):** Matte book covers with a **`+` menu** to add files (`.epub`, `.pdf`, `.txt`, `.md`), import folders recursively, or **Link an E-Book Folder** that auto-populates on launch, plus **Continue Reading** and last-opened book restoration.
- **Unified Reading Surface:** Books open in the exact same e-ink surface and typography as the editor, with a slide-out **TOC**, **Notes** (Bookmarks, right-click Highlights, and one-click **Export Notes to Markdown**), full-text **Search** across all chapters, and **Interactive 3D Physical Book Mode** (`⌘⇧W`).

### App Icons & Ghostty-Style Config
- **4 Curated Text-Free App Icons** (switchable live in **Settings → App Icon**, updates the Dock icon immediately):
  - Optical Lens Dark *(default)*, Optical Lens Paper, Flashlight Paper, Telescope Starlight.
- **Ghostty-Style Config (`~/.config/seeker/config`):** Human-readable `key = value` config with live hot-reload (`⌘⇧,`).

---

## Installing & Running the Beta

### Option 1: Download Prebuilt `Seeker.app` (Apple Silicon · No Xcode Needed)
1. Grab **`Seeker-v0.3.0-beta-macOS-arm64.zip`** from the [**Latest Release**](https://github.com/mumeez/Seeker/releases/latest).
2. Unzip and drag **`Seeker.app`** into `/Applications`.
3. Since this pre-notarization beta build is ad-hoc signed, clear the quarantine attribute once before opening:
   ```bash
   xattr -cr /Applications/Seeker.app
   ```
4. Launch **Seeker** from Spotlight, Raycast, or `/Applications`.

### Option 2: Build & Run from Source

**Requirements:** macOS 14.0 (Sonoma) or newer, and Xcode or Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/mumeez/Seeker.git
cd Seeker
swift run
```

> **macOS 27 / Command Line Tools Note:** If you are building with standalone Command Line Tools (without full Xcode) and see a `SwiftUIMacros` error on `MacOSX27.sdk`, point `SDKROOT` to the bundled `MacOSX26.5.sdk`:
> ```bash
> SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift run
> ```

### Build Standalone `Seeker.app` Yourself (macOS)
```bash
./Scripts/build-app.sh
```
This builds a release binary, bundles `dist/Seeker.app` with all icons, and outputs a distributable zip in `dist/`.

---

## Installing & Running on Linux (Native Qt 6 / C++17)

The native Linux port lives in [`linux/`](linux/) (see [`linux/README.md`](linux/README.md) for the full Linux guide). It is built with **C++17, Qt 6 Quick (QML), compiled GLSL 440 shaders (`qsb`), `libzip`, `poppler-qt6`, `md4c`, and PipeWire/Qt Multimedia** — with zero Electron and full Omarchy / Hyprland integration.

### 1. Install Dependencies

**Arch Linux / Omarchy:**
```bash
sudo pacman -S --needed base-devel cmake qt6-base qt6-declarative qt6-multimedia \
  qt6-shadertools qt6-svg qt6-wayland poppler-qt6 libzip md4c pkgconf
```

**Fedora:**
```bash
sudo dnf install gcc-c++ cmake pkgconf-pkg-config qt6-qtbase-devel \
  qt6-qtdeclarative-devel qt6-qtmultimedia-devel qt6-qtshadertools-devel \
  qt6-qtsvg-devel qt6-qtwayland-devel poppler-qt6-devel libzip-devel md4c-devel
```

**Ubuntu / Debian (24.04+):**
```bash
sudo apt install build-essential cmake pkg-config qt6-base-dev qt6-declarative-dev \
  qt6-multimedia-dev qt6-shadertools-dev libqt6svg6-dev qt6-wayland \
  libpoppler-qt6-dev libzip-dev libmd4c-html0-dev
```

### 2. Build, Test & Install Locally
```bash
git clone https://github.com/mumeez/Seeker.git
cd Seeker/linux
./bin/build
./bin/test
cmake --install build --prefix ~/.local
```

This installs `~/.local/bin/seeker`, the `.desktop` launcher entry (`~/.local/share/applications/seeker.desktop`), and the SVG icon so **Seeker** appears immediately in your application launcher (e.g., Omarchy `Super + Space`) or via `seeker`.

### 3. Optional: Omarchy / Hyprland Keybind (`~/.config/hypr/bindings.lua`)
```lua
-- Launch or focus Seeker
o.bind("SUPER + B", "Seeker", { launch = "seeker", focus = "^seeker$" })
```

### 4. Optional: Free Google Colab GPU Blender 3D Assets (`$0`)
Seeker Linux renders real-time GPU GLSL PBR leather, paper, and CRT effects out of the box. If you want optional **Cycles ray-traced 3D textures**, upload [`linux/blender/Seeker_3D_Asset_Renderer_Colab.ipynb`](linux/blender/Seeker_3D_Asset_Renderer_Colab.ipynb) to Google Colab's free T4 GPU tier, run all cells, and extract the zip to `~/.local/share/seeker/assets/blender/`. Seeker detects and loads them automatically.

### Repository Layout
| Path | Platform | Stack |
|---|---|---|
| `Package.swift`, `Sources/`, `Tests/`, `Scripts/` | **macOS 14+** | Swift 5.9+, SwiftUI, AppKit, PDFKit, AVFoundation |
| `linux/` | **Linux (Arch / Omarchy / Wayland / X11)** | C++17, Qt 6 Quick (QML), GLSL 440, `libzip`, `poppler-qt6`, `md4c` |
| `linux/blender/` | **Optional 3D Asset Baker** | Blender 4.x Python (`bpy`) + Free Colab T4 GPU notebook |
| `Assets/` | **Shared** | App icons & screenshots |

---

## Keybinds

*(On Linux, use `Ctrl` in place of `⌘` — plus `Ctrl+P` for the Command Palette, `Ctrl+1`–`4` for modes, `F11` for Zen Mode, and `F1` for Shortcuts Help.)*

| Shortcut | Action |
|---|---|
| `⌘E` | Flip between Markdown Editor & E-Reader |
| `⌘\` | Toggle Left Sidebar (Editor or Reader) |
| `⌘N` | New Blank Note |
| `⌘S` | Save Current Note |
| `⌘⇧S` | Save Note As… |
| `⌘O` | Open Markdown File |
| `⌘⇧P` | Toggle Rendered Markdown Preview |
| `⌘B` / `⌘I` | Bold (`**text**`) / Italic (`*text*`) |
| `⌘K` | Insert Markdown Link (`[text](url)`) |
| `⌘↩` | Toggle Task Checkbox (`- [ ]` / `- [x]`) |
| `Tab` / `⇧Tab` | Indent / Outdent Bullet or Numbered List |
| `⌘L` | Go to E-Reader Library Grid |
| `⌘⇧B` | Toggle Bible Mode (or click bottom-center `Bible` tab) |
| `⌘⇧W` | Toggle Mechanical Typewriter (Editor) / Physical Book (Reader) |
| `⌘D` | Bookmark Current Page in Reader |
| `←` / `→` | Previous / Next Page or Chapter in Reader & Bible |
| `⌘,` | Open Settings |
| `⌘⇧,` | Hot-Reload `~/.config/seeker/config` |

---

## Configuration (`~/.config/seeker/config`)

Seeker automatically generates `~/.config/seeker/config` on first launch. Edit it in your favorite editor and press **`⌘⇧,`** to reload live:

```ini
theme = kindle-warm
app-icon = lens-dark
font = new-york
font-size = 20
line-spacing = 1.68
column-width = 920
paper-warmth = 0.96
paper-grain = 0.85
notes-folder = ~/Documents/Seeker/Notes
library-folder = ~/Documents/Seeker/Library
linked-books-folder = ~/Books
typewriter-model = classic1910s
typewriter-sound = true
auto-save = true
reader-paged = true
show-bible-tab = true
```

---

## Requesting Features & Reporting Bugs

Since Seeker is in **Beta**, your feedback directly shapes what gets built next:
- **Found a bug?** Open a [**Bug Report**](https://github.com/mumeez/Seeker/issues/new?template=bug_report.yml).
- **Want a feature or e-ink theme?** Open a [**Feature Request**](https://github.com/mumeez/Seeker/issues/new?template=feature_request.yml).
- **Track progress:** Check the [**Issues**](https://github.com/mumeez/Seeker/issues) tab to see what's planned and upvote ideas with a 👍.

---

## Roadmap

- [x] Bookmarks, highlights, and reading-note export to Markdown
- [x] Search within notes and EPUB/PDF books
- [x] Reading progress sync & last-opened book restoration
- [x] Additional e-book formats (PDF & plain text reader mode) + Linked E-Book Folders
- [x] Mechanical Typewriter Mode (1910s Classic Black & 1980s Retro Cream + procedural audio)
- [x] Virtual Heirloom Bible Mode (Parallel Split, Cross-References & 3D PBR Leather on Linux)
- [x] Native Linux port (`linux/` — C++17 / Qt 6 Quick, GPU CRT Terminal, Kitty-style Laser Cursor Trail, Command Palette & Free Colab Blender pipeline)
- [ ] Apple-notarized `.app` bundle & Homebrew Cask (`brew install --cask seeker`)

---

## Built with Gemini Neon

Seeker is designed, directed, and tested by [@mumeez](https://github.com/mumeez), with the application code and icon generator built collaboratively using **Gemini Neon**.

Also check out its sibling app: [**Diver**](https://github.com/mumeez/Diver) — a fast, native macOS file manager with Dwindle / Scroll / Float tiling.

---

## License

MIT © [mumeez](https://github.com/mumeez)
