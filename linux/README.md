# Seeker Linux

A calm, native C++17 / Qt 6 Quick desktop workspace for Linux (built for Arch Linux & Omarchy / Hyprland) combining four distraction-free reading and writing environments in a single fast binary.

Created by **mumeez**.

---

## Features

- **Terminal CRT Markdown Mode (`Ctrl+1`)**
  - Retro phosphor Markdown editor with three calibrated phosphor presets (**P3 Amber**, **P31 Green**, **P1 Paper White**).
  - GPU CRT fragment shader (`crt.frag.qsb`) with subtle barrel curvature, horizontal scanlines, warm phosphor bloom, glass sheen, and gentle refresh flicker (plus automatic software-renderer fallback).
  - Authentic **Kitty-style laser cursor trail** (`CursorTrailOverlay`) with configurable decay and accent color.
  - Procedural mechanical keyboard switch audio (key click, spacebar, return, backspace, CRT power-on) via Qt Multimedia.
  - Collapsible Notes / Search / Outline sidebar, live split Markdown preview (`md4c-html`), and live word/line/column telemetry bar.

- **E-Ink Markdown Writer (`Ctrl+2`)**
  - Distraction-free matte blank-page Markdown studio with **8 calibrated E-Ink themes** (`carta-day`, `carta-warm`, `carta-sepia`, `carta-sage`, `carta-slate`, `carta-night`, `carta-oled`, `carta-amber`).
  - Frontlight warmth and cotton-rag paper micro-grain controls, adjustable typography, line spacing, and reading column width.
  - Auto-save, Markdown formatting shortcuts (`Ctrl+B`, `Ctrl+I`, `Ctrl+K`, `Ctrl+Return`), and split live preview.

- **E-Reader Library (`Ctrl+3`)**
  - Native **EPUB** (`libzip`), **PDF** (`poppler-qt6` high-DPI page renderer + text reflow toggle), **TXT**, and **Markdown** reader.
  - Responsive cover grid, Continue Reading hero card, folder linking (`linked-books-folder`) for automatic library syncing, table of contents, bookmarks (`Ctrl+D`), color highlights, in-book search, and Markdown annotation export.
  - Toggleable **3D Physical Book Spread** (`Ctrl+Shift+W`) resting on a soft charcoal cotton-rag desk with stacked gilt page edges and curved spine shading.

- **3D Heirloom Goatskin Study Bible (`Ctrl+4`)**
  - Tactile 3D open-book Bible resting on a soft e-ink charcoal-black cotton-rag desk with normal-mapped goatskin leather (`leather3d.frag.qsb`), archival ivory India paper (`paper3d.frag.qsb`), red-under-gold art-gilt page edges, and **3 interactive draped satin ribbons** (click to jump, right-click to pin).
  - **5 Goatskin leather bindings** (*Imperial Blue*, *British Tan*, *Firebrick Red*, *Black Goatskin*, *Forest Green*) and **3 Yapp overhang styles** (*Full Yapp*, *Half Yapp*, *No Yapp*).
  - **3 open-licensed translations** (**KJV**, **BSB**, **FBV** via the [Free Use Bible API](https://bible.helloao.org) with persistent offline caching), single or double-column spread, verse-by-verse or paragraph layout, **Parallel Split** comparison, verse highlights & study notes, cross-references, and offline full-text search.
  - Instant toggle between **Heirloom 3D** and clean **E-Ink** study mode.

- **Keyboard-First Shell & Native Linux Integration**
  - Fuzzy **Command Palette (`Ctrl+P`)** covering mode switches, effects, themes, bindings, notes, and library books.
  - Slide-over **Settings Drawer (`Ctrl+,`)** with modular tab visibility (hide any mode you don't use).
  - **Zen Mode (`F11` / `Ctrl+Shift+Z`)** hiding all top navigation chrome.
  - Native `xdg-desktop-portal` file/folder dialogs, live Omarchy theme & locale support (`en`, `da`), and Ghostty-style hot-reloading config.

---

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `Ctrl+P` | Open / close Command Palette |
| `Ctrl+,` | Open / close Settings Drawer |
| `Ctrl+Shift+,` | Hot-reload `~/.config/seeker/config` |
| `Ctrl+1` / `2` / `3` / `4` | Switch to Terminal, E-Ink Writer, E-Reader, or Study Bible |
| `Ctrl+E` | Toggle between Writer and E-Reader |
| `Ctrl+Shift+B` | Toggle Study Bible |
| `Ctrl+Shift+T` | Toggle between Terminal CRT and E-Ink Writer |
| `Ctrl+\` | Toggle active workspace sidebar |
| `Ctrl+N` / `Ctrl+O` / `Ctrl+S` | New, Open, or Save Markdown note |
| `Ctrl+Shift+S` | Save Note As… |
| `Ctrl+Shift+P` | Toggle live split Markdown preview |
| `Ctrl+B` / `Ctrl+I` / `Ctrl+K` | Bold, Italic, or Insert Markdown link |
| `Ctrl+Return` | Toggle Markdown task checkbox (`- [ ]` / `- [x]`) |
| `Ctrl+Shift+W` | Toggle contextual 3D Book Spread / Heirloom 3D / CRT shader |
| `Ctrl+L` | Return to E-Reader Library |
| `Ctrl+D` | Toggle E-Reader bookmark |
| `F11` / `Ctrl+Shift+Z` | Toggle Zen Mode |
| `F1` / `Ctrl+?` | Show Keyboard Shortcuts reference |
| `Ctrl+Q` | Quit Seeker |

---

## Configuration (`~/.config/seeker/config`)

Seeker uses a plain-text Ghostty-style `key = value` file at `~/.config/seeker/config`. Edits hot-reload automatically (or press `Ctrl+Shift+,`), and unrecognized keys from macOS Seeker configs are preserved cleanly on save.

```ini
# Appearance & Typography
theme = carta-day                  # carta-day, kindle-warm, remarkable-matte, cotton-rag, sage-stone, book-paper, eink-night, amber-lamp
font = charter                     # charter, baskerville, georgia, sans, mono
font-size = 19                     # 13..30
line-spacing = 1.62                # 1.20..2.20
column-width = 920                 # 480..1600
paper-warmth = 0.22                # 0.00..1.00
paper-grain = 0.45                 # 0.00..1.00

# Folders & Workspace
notes-folder = ~/Documents/Seeker/Notes
library-folder = ~/Documents/Seeker/Library
linked-books-folder =
auto-save = true
reader-paged = false
active-mode = terminal             # terminal, writer, reader, bible
show-terminal-tab = true
show-writer-tab = true
show-reader-tab = true
show-bible-tab = true

# Terminal CRT & Kitty Laser Cursor Trail
terminal-phosphor = p3Amber        # p3Amber, p31Green, p1PaperWhite
crt-enabled = true
crt-curvature = 0.22               # 0.00..1.00
crt-scanlines = 0.38               # 0.00..1.00
crt-glow = 0.45                    # 0.00..1.00
crt-flicker = 0.08                 # 0.00..1.00
cursor-trail-enabled = true
cursor-trail-decay = 0.18          # 0.05..0.50
cursor-trail-color =               # optional hex override, e.g. #FFB000

# Procedural Audio
sound-enabled = true
sound-volume = 0.65                # 0.00..1.00

# 3D Heirloom Study Bible
bible-translation = KJV            # KJV, BSB, FBV
bible-secondary-translation = BSB
bible-binding = Imperial Blue      # Imperial Blue, British Tan, Firebrick Red, Black Goatskin, Forest Green
bible-yapp = Full Yapp             # Full Yapp, Half Yapp, No Yapp
bible-heirloom-mode = true
bible-double-column = true
bible-paragraph-mode = false
bible-parallel-split = false
```

---

## Building, Testing & Local Installation

### Dependencies (Arch Linux / Omarchy)

```bash
sudo pacman -S cmake qt6-base qt6-declarative qt6-multimedia qt6-shadertools qt6-svg libzip poppler-qt6 md4c
```

### Build & Run Tests

```bash
./bin/build
./bin/test -V
```

### Lint QML

```bash
/usr/lib/qt6/bin/qmllint --unqualified disable src/*.qml
```

### Install for Your Local User (Omarchy App Launcher)

```bash
cmake --install build --prefix ~/.local
```

This installs:
- `~/.local/bin/seeker`
- `~/.local/share/applications/seeker.desktop`
- `~/.local/share/icons/hicolor/scalable/apps/seeker.svg`

Seeker will appear immediately in the Omarchy launcher (`Super + Space`) and can also be launched from a terminal with an optional file path:

```bash
seeker ~/Documents/Seeker/Notes/journal.md
seeker ~/Books/example.epub
```

---

## Optional: Photorealistic 3D Blender Cycles Asset Pack (Free Google Colab GPU)

Seeker ships with crisp procedural PBR textures and GPU shaders out of the box. To upgrade the goatskin leather displacement, baked normal maps, archival India paper, charcoal cotton-rag desk, art-gilt page edges, and open-book gutter AO with ray-traced **Blender Cycles** renders using a free **Google Colab T4 GPU** (~1–3 minutes):

1. Open [colab.research.google.com](https://colab.research.google.com/) and upload [`blender/Seeker_3D_Asset_Renderer_Colab.ipynb`](./blender/Seeker_3D_Asset_Renderer_Colab.ipynb).
2. Switch to a GPU runtime (**Runtime → Change runtime type → T4 GPU**) and click **Runtime → Run all**.
3. Download the generated `seeker-blender-assets.zip` and extract it locally:

```bash
mkdir -p ~/.local/share/seeker/assets/blender && \
unzip -o ~/Downloads/seeker-blender-assets.zip -d ~/.local/share/seeker/assets/blender/
```

Restart Seeker—it automatically detects the Cycles PNGs in `~/.local/share/seeker/assets/blender/` (status is shown in **Settings → Bible**). See [`blender/README.md`](./blender/README.md) for local Blender CLI flags and asset details.

---

## License

MIT — see [`LICENSE`](./LICENSE).
