# Project: Seeker (macOS E-Ink Writer, EPUB/PDF E-Reader & Virtual Bible)

## Vision & Aesthetic
- **Goal:** A calm, native macOS Markdown notebook, EPUB/PDF e-reader, mechanical typewriter, and virtual Schuyler-style study Bible crafted to look and feel as close to an e-ink display as a laptop screen can get.
- **UI Priority:** Distraction-free blank-page writing and quiet, minimal chrome—no IDE clutter or glossy web-view feel.
- **Sibling App:** Built alongside [Diver](https://github.com/mumeez/Diver) using the same native SwiftPM + Ghostty-style config philosophy.

## Tech Stack & Build
- **Language / Frameworks:** Native Swift 5.9+, SwiftUI + AppKit + PDFKit + AVFoundation (`@Observable`, macOS 14+).
- **Build & Test:** `swift run` / `swift test` from `~/Projects/Seeker` on macOS (or `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift run` on standalone macOS 27 Command Line Tools if `SwiftUIMacros` fails). GitHub Actions (`.github/workflows/ci.yml`) runs `swift build` and `swift test` on `macos-latest` on every push to `main` and PR.
- **Bundle `.app`:** `./Scripts/build-app.sh` (outputs `dist/Seeker.app` and release zip; current status: `v0.3.0-beta`).
- **Targets & Files (`Sources/SeekerCore/`, `Sources/Seeker/`, `Tests/SeekerTests/`):**
  - `SeekerCore/` — Reusable core logic (`BibleAPICodec`, `Config`, `EPUBParser`, `LibraryIndexCodec`, `LibraryOrganizer`, `MarkdownListHelper`) covered by Swift Testing suites in `Tests/SeekerTests/`
  - `SeekerApp.swift` — App entry point, commands, minimal corner HUD + bottom-center Bible tab
  - `SeekerStore.swift` — App state, notes/library management, linked e-book folder sync, highlights, Markdown export, in-book search, last-opened book restoration
  - `Config.swift` — Ghostty-style config (`~/.config/seeker/config`) with live reload
  - `Themes.swift` — 6 calibrated e-ink paper/night themes, frontlight warmth, paper grain
  - `MarkdownEditorView.swift` — Blank-page editor, `-[]` / `-[ ]` / clickable checkboxes, full-content note search, live preview, outline
  - `TypewriterView.swift` — Mechanical Typewriter Mode (1910s Classic Black & 1980s Retro Cream) with procedural `AVAudioEngine` key clacks, margin bell, carriage return sound, and rolling paper feed
  - `LibraryView.swift` — Matte EPUB/PDF/TXT library grid, `+` menu (files, folder import, linked e-book folder), Continue Reading, drag-and-drop
  - `ReaderView.swift` — Focused EPUB/PDF/TXT reader with TOC, Bookmarks, Highlights, Markdown export, and full-text in-book search
  - `EPUBParser.swift` — Pure Swift EPUB 2/3 parser + native `PDFKit` `PDFBookParser`
  - `InteractiveBookView.swift` — 3D physical book reading mode
  - `BibleData.swift` — 66-book canon, 1611 KJV / BSB / NLT on-demand loader with persistent offline cache (`~/Documents/Seeker/BibleCache`), and KJV cross-references & 1611 study footnotes
  - `BibleView.swift` — Virtual Schuyler leather Bible (5 goatskin bindings, red-under-gold art-gilt edges, 3 satin ribbons, page turns), E-Ink mode toggle, single/double column, verse-by-verse/paragraph, parallel split comparison, and KJV references sidebar
  - `SettingsView.swift` — Typography, e-ink surface, and app icon settings

## Planned Next Steps
- Expand Swift Testing coverage (`Tests/SeekerTests/`) for `PDFBookParser` and Bible offline cache edge cases.
- Apple Developer signing & notarization + Homebrew Cask (`brew install --cask seeker`).
