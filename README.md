<p align="center">
  <img src="Assets/SeekerIcon-LensDark.png" width="140" alt="Seeker App Icon" />
</p>

<h1 align="center">Seeker</h1>

<p align="center">
  <strong>A calm, native macOS Markdown writer, mechanical typewriter, EPUB/PDF e-reader, and heirloom leather study Bible crafted to feel as close to an e-ink display as a laptop screen can get.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/status-v0.3.0--beta-E89D3C?style=flat-square&labelColor=1B1C1A" alt="Beta Status" />
  <img src="https://img.shields.io/badge/platform-macOS%2014%2B-2EC4B6?style=flat-square&labelColor=1B1C1A" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/swift-5.9%2B-orange?style=flat-square&labelColor=1B1C1A" alt="Swift 5.9+" />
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

Built as a sibling app to [**Diver**](https://github.com/mumeez/Diver) using **100% native Swift / SwiftUI + AppKit**:

- **Zero Electron, zero web views** — instant startup and crisp native typography.
- **Authentic e-ink surface** — calibrated matte paper palettes, procedural micro-paper diffuser grain, and a Kindle/Kobo-style **Frontlight Warmth** slider.
- **Calm, minimal chrome** — opens straight into a blank page with quiet corner controls, full keyboard shortcuts, and a Ghostty-style config file at `~/.config/seeker/config`.

> **Note:** Seeker is currently in **Beta (`v0.3.0-beta`)**. Core Markdown writing, Mechanical Typewriter Mode, EPUB/PDF reading, Virtual Bible Mode, highlights/export, and live config reloading are ready for daily testing — feedback and ideas are very welcome!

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

### Mechanical Typewriter Mode (`⌘⇧W`)
- **Two Classic Machines:**
  - **1910s Classic Black:** Glossy cast-iron body, gold pinstripe & badge, chrome platen & paper bail, round glass-rimmed mechanical keys, and cream bond paper.
  - **1980s Retro Cream:** Classic 1984 Mac / Wheelwriter-inspired putty shell with retro rainbow badge, green phosphor LCD status strip (`READY LN / COL`), and sculpted keycaps with orange Return key.
- **Tactile Audio & Motion:** Procedural `AVAudioEngine` sound synthesizer (mechanical key clacks, spacebar thump, right-margin bell **DING!**, and carriage return bell + ratchet zip) with live key-strike animation and paper-feed bounce.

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

### Build Standalone `Seeker.app` Yourself
```bash
./Scripts/build-app.sh
```
This builds a release binary, bundles `dist/Seeker.app` with all icons, and outputs a distributable zip in `dist/`.

---

## Keybinds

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
- [x] Virtual Heirloom Bible Mode (KJV, BSB, FBV, Parallel Split & KJV Cross-References)
- [ ] Apple-notarized `.app` bundle & Homebrew Cask (`brew install --cask seeker`)

---

## Built with Gemini Neon

Seeker is designed, directed, and tested by [@mumeez](https://github.com/mumeez), with the application code and icon generator built collaboratively using **Gemini Neon**.

Also check out its sibling app: [**Diver**](https://github.com/mumeez/Diver) — a fast, native macOS file manager with Dwindle / Scroll / Float tiling.

---

## License

MIT © [mumeez](https://github.com/mumeez)
