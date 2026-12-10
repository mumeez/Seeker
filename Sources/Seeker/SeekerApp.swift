import SwiftUI
import AppKit

@main
struct SeekerApp: App {
    @NSApplicationDelegateAdaptor(SeekerAppDelegate.self) private var appDelegate
    @State private var store = SeekerStore()
    @State private var bibleStore = BibleStore()
    @AppStorage(ZenEInk.storageKey) private var zenEInkMode = false

    var body: some Scene {
        WindowGroup {
            SeekerRootView(store: store, bibleStore: bibleStore)
                .frame(minWidth: 720, minHeight: 500)
                .preferredColorScheme(store.theme.isDark ? .dark : .light)
                .onAppear {
                    appDelegate.attachStore(store)
                }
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
                        if zenEInkMode { zenEInkMode = false }
                        withAnimation(.easeInOut(duration: 0.22)) {
                            store.toggleWhimsicalMode()
                        }
                    }
                }
                .keyboardShortcut("w", modifiers: [.command, .shift])

                Divider()

                // ⌥⌘Z (not ⌘⇧Z, which is the system Redo shortcut in the editor)
                Button(zenEInkMode ? "Exit Zen E-Ink Mode" : "Enter Zen E-Ink Mode") {
                    if !zenEInkMode {
                        if store.mode != .editor && store.mode != .reader {
                            store.mode = .editor
                            store.editorFocusTrigger += 1
                        }
                        ZenEInk.prepareEntry(store: store)
                    }
                    withAnimation(ZenEInk.animation) {
                        zenEInkMode.toggle()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command, .option])
            }
        }
    }
}

final class SeekerAppDelegate: NSObject, NSApplicationDelegate {
    weak var store: SeekerStore?
    private var pendingOpenURLs: [URL] = []

    func attachStore(_ store: SeekerStore) {
        self.store = store
        if !pendingOpenURLs.isEmpty {
            let queued = pendingOpenURLs
            pendingOpenURLs = []
            store.handleExternalOpenURLs(queued)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard !urls.isEmpty else { return }
        if let store {
            store.handleExternalOpenURLs(urls)
        } else {
            pendingOpenURLs.append(contentsOf: urls)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        store?.flushPendingNoteSaveIfNeeded(silent: true)
        return .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

// MARK: - Root Container with Minimal Floating E-Ink Controls

struct SeekerRootView: View {
    @Bindable var store: SeekerStore
    @Bindable var bibleStore: BibleStore

    @AppStorage(ZenEInk.storageKey) private var zenEInkMode = false
    @AppStorage(ZenEInk.paperMatteKey) private var paperMatte = 0.5
    @AppStorage(ZenEInk.inkCrispnessKey) private var inkCrispness = 0.5
    @State private var zenExitRevealed = false
    @State private var zenHintVisible = false
    @State private var escMonitor: Any? = nil

    /// Zen only takes over the Markdown editor and the in-book E-Reader.
    private var zenActive: Bool {
        zenEInkMode && (store.mode == .editor || store.mode == .reader)
    }

    private var activeTheme: SeekerTheme {
        store.theme.calibrated(crispness: inkCrispness, zen: zenActive)
    }

    /// Library shelf and closed hardcovers keep cover artwork in full, rich colour.
    private var protectsColorArt: Bool {
        store.mode == .library || (store.mode == .reader && store.isWhimsicalMode && store.isBookCoverClosed)
    }

    /// True whenever the active reading/writing surface renders a dark desk, CRT terminal, or dark theme
    /// so floating corner buttons and the bottom Bible tab always maintain crisp contrast.
    private var isDarkChromeSurface: Bool {
        if store.mode == .bible && bibleStore.isVirtualBible && !bibleStore.isSplitView {
            return true
        }
        if store.mode == .editor && store.isWhimsicalMode {
            return true
        }
        return store.theme.isDark
    }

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
            // (Entirely hidden in Zen E-Ink Mode)
            if !zenActive {
            VStack {
                HStack {
                    // Top-left sidebar toggle (visible in Editor and Reader; hidden in Library)
                    if store.mode == .editor {
                        MinimalCornerButton(
                            systemImage: "sidebar.left",
                            isActive: store.showEditorSidebar,
                            theme: store.theme,
                            isDarkSurface: isDarkChromeSurface,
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
                            isDarkSurface: isDarkChromeSurface,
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
                        isDarkSurface: isDarkChromeSurface,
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
                    // Bottom-Center Bible Mode Tab (optional via Settings -> Show Bible Tab)
                    if store.showBibleTab || store.mode == .bible {
                        BibleBottomTab(
                            isActive: store.mode == .bible,
                            theme: store.theme,
                            isDarkSurface: isDarkChromeSurface
                        ) {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                store.toggleBibleMode()
                            }
                        }
                    }

                    HStack(alignment: .bottom, spacing: 8) {
                        // Bottom-left persistent Settings Gear (always visible!)
                        MinimalCornerButton(
                            systemImage: "gearshape",
                            isActive: store.showSettings,
                            theme: store.theme,
                            isDarkSurface: isDarkChromeSurface,
                            helpText: "Settings (⌘,)"
                        ) {
                            store.showSettings.toggle()
                        }

                        if let status = store.statusMessage {
                            Text(status)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(isDarkChromeSurface ? Color(hex: "#F2E9D8") : store.theme.inkMuted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(isDarkChromeSurface ? Color.black.opacity(0.62) : store.theme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(isDarkChromeSurface ? Color.white.opacity(0.24) : store.theme.border, lineWidth: 1))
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
                                    isDarkSurface: isDarkChromeSurface,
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
                                isDarkSurface: isDarkChromeSurface,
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
            .transition(.opacity)
            }

            // Authentic E-Ink Paper Grain, Frontlight Warmth & Ambient Falloff
            EInkSurfaceOverlay(
                theme: activeTheme,
                warmth: store.paperWarmth,
                grain: store.paperGrain,
                matte: paperMatte,
                protectsColorArt: protectsColorArt,
                isZen: zenActive
            )

            // Zen E-Ink: whisper status + hover-to-reveal exit pill (never trapped)
            if zenActive {
                zenChrome
                    .transition(.opacity)
                    .zIndex(40)
            }

            // Settings Modal (Diver-style)
            if store.showSettings {
                SettingsView(store: store)
                    .transition(.opacity)
                    .zIndex(50)
            }
        }
        .background(
            WindowStyleConfigurator(
                theme: activeTheme,
                hidesTrafficLights: zenActive && !zenExitRevealed && !zenHintVisible
            )
        )
        .onContinuousHover { phase in
            guard zenActive else { return }
            switch phase {
            case .active(let location):
                // Reveal only when the pointer drifts into the top band of the window
                let reveal = location.y < 64
                if reveal != zenExitRevealed {
                    withAnimation(.easeOut(duration: reveal ? 0.18 : 0.45)) { zenExitRevealed = reveal }
                }
            case .ended:
                if zenExitRevealed {
                    withAnimation(.easeOut(duration: 0.45)) { zenExitRevealed = false }
                }
            }
        }
        .onChange(of: zenActive) { _, active in
            if active { flashZenHint() } else { zenExitRevealed = false; zenHintVisible = false }
        }
        .onChange(of: store.mode) { _, newMode in
            // Leaving the page (Library / Bible) ends the immersion session
            if newMode == .library || newMode == .bible, zenEInkMode {
                zenEInkMode = false
            }
        }
        .onAppear {
            installEscMonitor()
            if zenActive { flashZenHint() }
        }
        .onDisappear { removeEscMonitor() }
    }

    // MARK: - Zen E-Ink Chrome

    private var zenChrome: some View {
        let zt = activeTheme
        return ZStack {
            VStack {
                HStack {
                    Spacer()
                    Button {
                        withAnimation(ZenEInk.animation) { zenEInkMode = false }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "leaf")
                                .font(.system(size: 10.5, weight: .regular))
                            Text(zenHintVisible && !zenExitRevealed ? "Zen E-Ink" : "Exit Zen")
                                .font(.system(size: 11, weight: .medium, design: .serif))
                                .tracking(0.4)
                            Text("esc")
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .overlay(RoundedRectangle(cornerRadius: 3.5).stroke(zt.border, lineWidth: 0.8))
                        }
                        .foregroundStyle(zt.inkMuted)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(zt.surface.opacity(0.92)))
                        .overlay(Capsule().stroke(zt.border.opacity(0.8), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .help("Exit Zen E-Ink Mode (Esc or ⌥⌘Z)")
                    .opacity(zenExitRevealed ? 1 : (zenHintVisible ? 0.85 : 0))
                    .allowsHitTesting(zenExitRevealed || zenHintVisible)
                }
                .padding(.top, 10)
                .padding(.trailing, 14)

                Spacer()

                if let status = store.statusMessage {
                    Text(status)
                        .font(.system(size: 10.5, design: .serif))
                        .foregroundStyle(zt.inkMuted.opacity(0.7))
                        .padding(.bottom, 22)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func flashZenHint() {
        withAnimation(.easeOut(duration: 0.25)) { zenHintVisible = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation(.easeInOut(duration: 0.9)) { zenHintVisible = false }
        }
    }

    // MARK: - Esc exits Zen

    private func installEscMonitor() {
        removeEscMonitor()
        let store = self.store
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == 53,
                  UserDefaults.standard.bool(forKey: ZenEInk.storageKey),
                  !store.showSettings,
                  store.mode == .editor || store.mode == .reader
            else { return event }
            withAnimation(ZenEInk.animation) {
                UserDefaults.standard.set(false, forKey: ZenEInk.storageKey)
            }
            return nil
        }
    }

    private func removeEscMonitor() {
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
    }
}

// MARK: - Zen E-Ink Mode (shared state helpers & quiet toggle)

enum ZenEInk {
    static let storageKey = "seeker.zenEInkMode"
    static let paperMatteKey = "seeker.paperMatte"
    static let inkCrispnessKey = "seeker.inkCrispness"
    static let focusDimKey = "seeker.zenFocusDim"
    static let animation = Animation.easeInOut(duration: 0.32)

    /// Zen owns the whole surface, so leave Typewriter / Physical Book mode first.
    static func prepareEntry(store: SeekerStore) {
        if store.isWhimsicalMode {
            store.toggleWhimsicalMode()
        }
        store.showWhimsicalControls = false
    }
}

/// Quiet corner toggle placed inside the Markdown editor and the in-book E-Reader.
struct ZenEInkToggleButton: View {
    @Bindable var store: SeekerStore
    @AppStorage(ZenEInk.storageKey) private var zenEInkMode = false
    @State private var isHovered = false

    var body: some View {
        Button {
            if !zenEInkMode { ZenEInk.prepareEntry(store: store) }
            withAnimation(ZenEInk.animation) { zenEInkMode.toggle() }
        } label: {
            Image(systemName: "leaf")
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(isHovered ? store.theme.ink : store.theme.inkMuted.opacity(0.75))
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(isHovered ? store.theme.surface : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(isHovered ? store.theme.border : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Zen E-Ink Mode — deep immersion (⌥⌘Z)")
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
                    : (isDarkSurface ? Color(hex: "#F2E9D8").opacity(isHovered ? 1.0 : 0.90) : (isHovered ? theme.ink : theme.inkMuted))
            )
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(
                        isActive
                            ? (isDarkSurface ? Color.black.opacity(0.65) : theme.accent)
                            : (isDarkSurface
                                ? Color.black.opacity(isHovered ? 0.62 : 0.48)
                                : (isHovered ? theme.surface : theme.surface.opacity(0.85)))
                    )
            )
            .overlay(
                Capsule()
                    .stroke(
                        isActive
                            ? (isDarkSurface ? Color(hex: "#E5C168").opacity(0.75) : theme.accent)
                            : (isDarkSurface
                                ? Color.white.opacity(isHovered ? 0.42 : 0.26)
                                : theme.border.opacity(isHovered ? 0.95 : 0.78)),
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
    var isDarkSurface: Bool = false
    let helpText: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(
                    isDarkSurface
                        ? (isActive ? Color(hex: "#E5C168") : Color(hex: "#F2E9D8").opacity(isHovered ? 1.0 : 0.88))
                        : (isActive || isHovered ? theme.ink : theme.inkMuted.opacity(0.82))
                )
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(
                            isDarkSurface
                                ? Color.black.opacity(isActive ? 0.65 : (isHovered ? 0.56 : 0.42))
                                : (isActive ? theme.selection : (isHovered ? theme.surface : Color.clear))
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(
                            isDarkSurface
                                ? (isActive ? Color(hex: "#E5C168").opacity(0.70) : Color.white.opacity(isHovered ? 0.36 : 0.22))
                                : (isActive || isHovered ? theme.border : Color.clear),
                            lineWidth: 1
                        )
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
    var hidesTrafficLights: Bool = false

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
        window.standardWindowButton(.closeButton)?.isHidden = hidesTrafficLights
        window.standardWindowButton(.miniaturizeButton)?.isHidden = hidesTrafficLights
        window.standardWindowButton(.zoomButton)?.isHidden = hidesTrafficLights
    }
}
