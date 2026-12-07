import SwiftUI
import AppKit

@main
struct SeekerApp: App {
    @NSApplicationDelegateAdaptor(SeekerAppDelegate.self) private var appDelegate
    @State private var store = SeekerStore()
    @State private var bibleStore = BibleStore()

    var body: some Scene {
        WindowGroup {
            SeekerRootView(store: store, bibleStore: bibleStore)
                .frame(minWidth: 720, minHeight: 500)
                .preferredColorScheme(store.theme.isDark ? .dark : .light)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1060, height: 740)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Blank Note") { store.newBlankNote() }
                    .keyboardShortcut("n", modifiers: .command)

                Button("Open Markdown File…") { store.openExternalMarkdownFile() }
                    .keyboardShortcut("o", modifiers: .command)

                Button("Add EPUB Books…") {
                    store.mode = .library
                    store.promptAddBooks()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button("Save Note") { store.saveActiveNote() }
                    .keyboardShortcut("s", modifiers: .command)

                Button("Save Note As…") { store.saveActiveNoteAs() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { store.showSettings.toggle() }
                    .keyboardShortcut(",", modifiers: .command)

                Button("Reload Config") { store.reloadConfig() }
                    .keyboardShortcut(",", modifiers: [.command, .shift])
            }

            CommandMenu("Seeker") {
                Button("Flip Editor / E-Reader") {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        store.toggleEditorAndReader()
                    }
                }
                .keyboardShortcut("e", modifiers: .command)

                Button("Toggle Sidebar") {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        if store.mode == .editor {
                            store.showEditorSidebar.toggle()
                        } else if store.mode == .reader {
                            store.showReaderSidebar.toggle()
                        }
                    }
                }
                .keyboardShortcut("\\", modifiers: .command)

                Button("Toggle Markdown Preview") {
                    if store.mode == .editor {
                        store.showMarkdownPreview.toggle()
                    }
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Button("Open Book Library") {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        store.openLibrary()
                    }
                }
                .keyboardShortcut("l", modifiers: .command)

                Button("Open Bible Mode") {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        store.toggleBibleMode()
                    }
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])

                Divider()

                Button("Toggle Bookmark") {
                    if store.mode == .reader {
                        store.toggleBookmarkForCurrentPage()
                    }
                }
                .keyboardShortcut("d", modifiers: .command)

                Button("Toggle Typewriter / Book Mode") {
                    if store.mode == .editor || store.mode == .reader {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            store.toggleWhimsicalMode()
                        }
                    }
                }
                .keyboardShortcut("w", modifiers: [.command, .shift])
            }
        }
    }
}

final class SeekerAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

// MARK: - Root Container with Minimal Floating E-Ink Controls

struct SeekerRootView: View {
    @Bindable var store: SeekerStore
    @Bindable var bibleStore: BibleStore

    var body: some View {
        ZStack {
            // Active Mode Surface
            Group {
                switch store.mode {
                case .editor:
                    MarkdownEditorView(store: store)
                case .library:
                    LibraryView(store: store)
                case .reader:
                    ReaderView(store: store)
                case .bible:
                    BibleView(store: store, bible: bibleStore)
                }
            }

            // Minimal Corner HUD:
            // - Top-left: Sidebar toggle (Editor sidebar / Reader settings & TOC)
            // - Top-right: Flip between Editor & E-Reader
            // - Bottom-left: Persistent Settings Gear (always visible)
            VStack {
                HStack {
                    // Top-left sidebar toggle (visible in Editor and Reader; hidden in Library)
                    if store.mode == .editor {
                        MinimalCornerButton(
                            systemImage: "sidebar.left",
                            isActive: store.showEditorSidebar,
                            theme: store.theme,
                            helpText: "Toggle Editor Sidebar (⌘\\)"
                        ) {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                store.showEditorSidebar.toggle()
                            }
                        }
                    } else if store.mode == .reader {
                        MinimalCornerButton(
                            systemImage: "sidebar.left",
                            isActive: store.showReaderSidebar,
                            theme: store.theme,
                            helpText: "Toggle Reader Settings & Contents (⌘\\)"
                        ) {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                store.showReaderSidebar.toggle()
                            }
                        }
                    }

                    Spacer()

                    // Top-right mode flip button (Editor <-> E-Reader)
                    MinimalCornerButton(
                        systemImage: store.mode == .editor ? "book" : "square.and.pencil",
                        isActive: false,
                        theme: store.theme,
                        helpText: store.mode == .editor ? "Switch to E-Reader (⌘E)" : "Switch to Markdown Editor (⌘E)"
                    ) {
                        withAnimation(.easeInOut(duration: 0.14)) {
                            store.toggleEditorAndReader()
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.leading, 78)
                .padding(.trailing, 14)

                Spacer()

                ZStack(alignment: .bottom) {
                    // Bottom-Center Bible Mode Tab (Always accessible!)
                    BibleBottomTab(
                        isActive: store.mode == .bible,
                        theme: store.theme,
                        isDarkSurface: store.mode == .bible && bibleStore.isVirtualBible && !bibleStore.isSplitView
                    ) {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            store.toggleBibleMode()
                        }
                    }

                    HStack(alignment: .bottom, spacing: 8) {
                        // Bottom-left persistent Settings Gear (always visible!)
                        MinimalCornerButton(
                            systemImage: "gearshape",
                            isActive: store.showSettings,
                            theme: store.theme,
                            helpText: "Settings (⌘,)"
                        ) {
                            store.showSettings.toggle()
                        }

                        if let status = store.statusMessage {
                            Text(status)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(store.theme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                                .transition(.opacity)
                        }

                        Spacer()

                        // Bottom-right Mode Controls + Toggle Button (Mechanical Typewriter in Editor, Physical Book in Reader)
                        if store.mode == .editor || store.mode == .reader {
                            if store.isWhimsicalMode {
                                MinimalCornerButton(
                                    systemImage: "slider.horizontal.3",
                                    isActive: store.showWhimsicalControls,
                                    theme: store.theme,
                                    helpText: store.mode == .editor ? "Typewriter Controls" : "Book Controls"
                                ) {
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        store.showWhimsicalControls.toggle()
                                    }
                                }
                            }

                            MinimalCornerButton(
                                systemImage: store.mode == .editor ? "keyboard" : "book.pages",
                                isActive: store.isWhimsicalMode,
                                theme: store.theme,
                                helpText: store.mode == .editor
                                    ? (store.isWhimsicalMode ? "Exit Mechanical Typewriter Mode (⌘⇧W)" : "Mechanical Typewriter Mode (⌘⇧W)")
                                    : (store.isWhimsicalMode ? "Exit Physical Book Mode (⌘⇧W)" : "Interactive Book Mode (⌘⇧W)")
                            ) {
                                withAnimation(.easeInOut(duration: 0.22)) {
                                    store.toggleWhimsicalMode()
                                }
                            }
                        }
                    }
                }
                .padding(.bottom, 12)
                .padding(.horizontal, 14)
            }

            // Authentic E-Ink Paper Grain & Frontlight Warmth Overlay
            EInkSurfaceOverlay(
                theme: store.theme,
                warmth: store.paperWarmth,
                grain: store.paperGrain
            )

            // Settings Modal (Diver-style)
            if store.showSettings {
                SettingsView(store: store)
                    .transition(.opacity)
                    .zIndex(50)
            }
        }
        .background(WindowStyleConfigurator(theme: store.theme))
    }
}

// MARK: - Bottom-Center Bible Mode Tab

private struct BibleBottomTab: View {
    let isActive: Bool
    let theme: SeekerTheme
    let isDarkSurface: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: isActive ? "book.closed.fill" : "book.closed")
                    .font(.system(size: 11.5, weight: .semibold))
                Text("Bible")
                    .font(.system(size: 11.5, weight: .semibold, design: .serif))
                    .tracking(0.6)
            }
            .foregroundStyle(
                isActive
                    ? (isDarkSurface ? Color(hex: "#E5C168") : theme.accentForeground)
                    : (isDarkSurface ? Color(hex: "#E8DFCE").opacity(0.85) : (isHovered ? theme.ink : theme.inkMuted))
            )
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(
                        isActive
                            ? (isDarkSurface ? Color.black.opacity(0.55) : theme.accent)
                            : (isHovered ? theme.surface : theme.surface.opacity(0.72))
                    )
            )
            .overlay(
                Capsule()
                    .stroke(
                        isActive
                            ? (isDarkSurface ? Color(hex: "#E5C168").opacity(0.65) : theme.accent)
                            : theme.border.opacity(isHovered ? 0.95 : 0.65),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(isActive ? "Exit Bible Mode (⌘⇧B)" : "Open Bible Mode (⌘⇧B)")
    }
}

// MARK: - Minimal E-Ink Corner Button

private struct MinimalCornerButton: View {
    let systemImage: String
    let isActive: Bool
    let theme: SeekerTheme
    let helpText: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(isActive || isHovered ? theme.ink : theme.inkMuted.opacity(0.75))
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(isActive ? theme.selection : (isHovered ? theme.surface : Color.clear))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(isActive || isHovered ? theme.border : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(helpText)
    }
}

// MARK: - Clean Window Chrome Configurator

private struct WindowStyleConfigurator: NSViewRepresentable {
    let theme: SeekerTheme

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configureWindow(view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configureWindow(nsView.window)
        }
    }

    private func configureWindow(_ window: NSWindow?) {
        guard let window else { return }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.backgroundColor = theme.nsPaper
        window.standardWindowButton(.closeButton)?.isHidden = false
        window.standardWindowButton(.miniaturizeButton)?.isHidden = false
        window.standardWindowButton(.zoomButton)?.isHidden = false
    }
}
