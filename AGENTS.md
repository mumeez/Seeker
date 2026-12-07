# Project: Seeker (macOS E-Ink Markdown Writer & EPUB E-Reader)

## Vision & Aesthetic
- **Goal:** A calm, native macOS Markdown notebook and EPUB e-reader crafted to look and feel as close to an e-ink display as a laptop screen can get.
- **UI Priority:** Distraction-free blank-page writing and quiet, minimal chrome—no IDE clutter or glossy web-view feel.
- **Sibling App:** Built alongside [Diver](https://github.com/mumeez/Diver) using the same native SwiftPM + Ghostty-style config philosophy.

## Tech Stack & Build
- **Language / Frameworks:** Native Swift 5.9+, SwiftUI + AppKit (`@Observable`, macOS 14+).
- **Build & Run:** `swift run` from `~/Projects/Seeker` (or `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift run` on standalone macOS 27 Command Line Tools if `SwiftUIMacros` fails).
- **Bundle `.app`:** `./Scripts/build-app.sh` (outputs `dist/Seeker.app` and release zip).
- **Files (`Sources/Seeker/`):**
  - `SeekerApp.swift` — App entry point, commands, window chrome
  - `SeekerStore.swift` — App state, notes/library management (`~/Documents/Seeker/`)
  - `Config.swift` — Ghostty-style config (`~/.config/seeker/config`) with live reload
  - `Themes.swift` — 6 calibrated e-ink paper/night themes, frontlight warmth, paper grain
  - `MarkdownEditorView.swift` — Blank-page editor, shortcuts, preview, outline
  - `LibraryView.swift` — Matte EPUB library grid & drag-and-drop import
  - `ReaderView.swift` — Focused EPUB reader with TOC & chapter navigation
  - `EPUBParser.swift` — Native EPUB parsing
  - `InteractiveBookView.swift` / `WhimsicalScrollView.swift` — Reading surface & scroll physics
  - `SettingsView.swift` — Typography, e-ink surface, and app icon settings

## Planned Next Steps
- Unit tests (`Tests/`) for `EPUBParser` and `Config` parsing.
- Additional reader annotations/bookmarks and export polish.
