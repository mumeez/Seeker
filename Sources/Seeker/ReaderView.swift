import SwiftUI
import AppKit
import SeekerCore

struct ReaderView: View {
    @Bindable var store: SeekerStore
    @State private var keyMonitor: Any? = nil
    @AppStorage(ZenEInk.storageKey) private var zenEInkMode = false
    @AppStorage(ZenEInk.inkCrispnessKey) private var inkCrispness = 0.5
    @State private var zenProgressRevealed = false
    @State private var zenHoveredMargin: Int = 0 // -1 left, 1 right, 0 none

    /// Calibrated e-ink palette (with optional Deep E-Ink Immersion in Zen mode).
    private var theme: SeekerTheme {
        store.theme.calibrated(crispness: inkCrispness, zen: zenEInkMode)
    }

    private var currentChapter: EPUBChapter? {
        store.currentChapter
    }

    private var currentPages: [ReaderPage] {
        store.currentChapterPages
    }

    private var activePage: ReaderPage? {
        guard currentPages.indices.contains(store.currentPageIndex) else { return currentPages.first }
        return currentPages[store.currentPageIndex]
    }

    var body: some View {
        HStack(spacing: 0) {
            if store.showReaderSidebar && !zenEInkMode {
                ReaderSidebarView(store: store)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                Rectangle()
                    .fill(store.theme.border)
                    .frame(width: 1)
            }

            // Active Reading Surface: Zen E-Ink page, Interactive 3D Physical Book, or Focused E-Ink Reader
            if zenEInkMode && currentChapter != nil {
                zenEInkReader
            } else if store.isWhimsicalMode {
                InteractiveBookView(store: store)
            } else {
                standardEInkReader
            }
        }
        .overlay(alignment: .topTrailing) {
            // Quiet Zen E-Ink toggle, just left of the corner flip button
            if !zenEInkMode && !store.isWhimsicalMode && currentChapter != nil {
                ZenEInkToggleButton(store: store)
                    .padding(.top, 8)
                    .padding(.trailing, 52)
                    .transition(.opacity)
            }
        }
        .onAppear { installKeyMonitor() }
        .onDisappear { removeKeyMonitor() }
    }

    // MARK: - Focused E-Ink Reader (Paged & Scroll Modes + Bookmarks)

    private var standardEInkReader: some View {
        let contentMaxWidth: CGFloat = ReadingWidthPreset.isFullWidth(store.columnWidth) ? .infinity : CGFloat(store.columnWidth)
        return ZStack(alignment: .bottom) {
            theme.paper.ignoresSafeArea()

            if let chapter = currentChapter {
                if store.readerPagedMode {
                    // Paged E-Ink Mode (Right / Left arrow keys flip pages!)
                    VStack(spacing: 0) {
                        // Subtle running header + Bookmark button
                        HStack {
                            Text(store.activeBook?.title ?? "")
                                .font(.system(size: 11, design: .serif))
                                .foregroundStyle(theme.inkMuted)
                                .lineLimit(1)
                            Spacer()
                            Text(chapter.title)
                                .font(.system(size: 11, design: .serif))
                                .foregroundStyle(theme.inkMuted)
                                .lineLimit(1)

                            Button {
                                store.toggleBookmarkForCurrentPage()
                            } label: {
                                Image(systemName: store.isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                                    .font(.system(size: 13))
                                    .foregroundStyle(store.isCurrentPageBookmarked ? theme.accent : theme.inkMuted)
                                    .padding(.leading, 8)
                            }
                            .buttonStyle(.plain)
                            .help(store.isCurrentPageBookmarked ? "Remove Bookmark (⌘D)" : "Bookmark Page (⌘D)")
                        }
                        .frame(maxWidth: contentMaxWidth)
                        .padding(.horizontal, 36)
                        .padding(.top, 52)
                        .padding(.bottom, 16)

                        // Current Page Content
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(alignment: .leading, spacing: store.fontSize * 0.72) {
                                if let page = activePage {
                                    ForEach(page.blocks) { block in
                                        renderBlock(block)
                                    }
                                }
                            }
                            .frame(maxWidth: contentMaxWidth, alignment: .leading)
                            .padding(.horizontal, 36)
                            .padding(.bottom, 24)
                            .frame(maxWidth: .infinity)
                        }

                        // Page Navigation Footer
                        HStack {
                            Button {
                                store.previousPage()
                            } label: {
                                Label("Prev Page", systemImage: "chevron.left")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(theme.surface)
                                    .foregroundStyle(canGoBack ? theme.ink : theme.inkMuted.opacity(0.4))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .disabled(!canGoBack)

                            Spacer()

                            Text("Ch. \(store.currentChapterIndex + 1)/\(max(1, store.activeChapters.count))  ·  Page \(store.currentPageIndex + 1)/\(max(1, currentPages.count))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(theme.inkMuted)

                            Spacer()

                            Button {
                                store.nextPage()
                            } label: {
                                HStack(spacing: 4) {
                                    Text("Next Page")
                                    Image(systemName: "chevron.right")
                                }
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(theme.surface)
                                .foregroundStyle(canGoForward ? theme.ink : theme.inkMuted.opacity(0.4))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .disabled(!canGoForward)
                        }
                        .frame(maxWidth: contentMaxWidth)
                        .padding(.horizontal, 36)
                        .padding(.bottom, 18)
                        .padding(.top, 8)
                    }
                } else {
                    // Continuous Scroll Chapter Mode
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: store.fontSize * 0.78) {
                                HStack {
                                    Text(store.activeBook?.title ?? "")
                                        .font(.system(size: 11, design: .serif))
                                        .foregroundStyle(theme.inkMuted)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(chapter.title)
                                        .font(.system(size: 11, design: .serif))
                                        .foregroundStyle(theme.inkMuted)
                                        .lineLimit(1)
                                    Button {
                                        store.toggleBookmarkForCurrentPage()
                                    } label: {
                                        Image(systemName: store.isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                                            .font(.system(size: 13))
                                            .foregroundStyle(store.isCurrentPageBookmarked ? theme.accent : theme.inkMuted)
                                            .padding(.leading, 8)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .id("chapter-top")
                                .padding(.bottom, 14)

                                ForEach(chapter.blocks) { block in
                                    renderBlock(block)
                                }

                                HStack {
                                    Button { store.previousChapter() } label: {
                                        Label("Previous", systemImage: "chevron.left")
                                            .font(.callout.weight(.medium))
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 8)
                                            .background(theme.surface)
                                            .foregroundStyle(store.currentChapterIndex > 0 ? theme.ink : theme.inkMuted.opacity(0.45))
                                            .clipShape(RoundedRectangle(cornerRadius: 7))
                                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(store.currentChapterIndex == 0)

                                    Spacer()

                                    Text("\(store.currentChapterIndex + 1) / \(max(1, store.activeChapters.count))")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(theme.inkMuted)

                                    Spacer()

                                    Button { store.nextChapter() } label: {
                                        HStack(spacing: 5) {
                                            Text("Next")
                                            Image(systemName: "chevron.right")
                                        }
                                        .font(.callout.weight(.medium))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(theme.surface)
                                        .foregroundStyle(store.currentChapterIndex + 1 < store.activeChapters.count ? theme.ink : theme.inkMuted.opacity(0.45))
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(theme.border, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(store.currentChapterIndex + 1 >= store.activeChapters.count)
                                }
                                .padding(.top, 36)
                                .padding(.bottom, 24)
                            }
                            .frame(maxWidth: contentMaxWidth, alignment: .leading)
                            .padding(.horizontal, 36)
                            .padding(.top, 56)
                            .padding(.bottom, 48)
                            .frame(maxWidth: .infinity)
                        }
                        .onChange(of: store.currentChapterIndex) { _, _ in
                            proxy.scrollTo("chapter-top", anchor: .top)
                        }
                    }
                }
            } else {
                VStack(spacing: 12) {
                    Text("No book open")
                        .font(store.font.swiftUIFont(size: 20, weight: .semibold))
                        .foregroundStyle(theme.ink)
                    Button("Open Library") { store.openLibrary() }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(theme.accent)
                        .foregroundStyle(theme.accentForeground)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
            }
        }
    }

    // MARK: - Zen E-Ink Reader (pure page, whisper progress, margin page turns)

    private var zenPageKey: String {
        "\(store.currentChapterIndex)-\(store.currentPageIndex)"
    }

    private var bookProgress: Double {
        let chapters = Double(max(1, store.activeChapters.count))
        let withinChapter = store.readerPagedMode
            ? Double(store.currentPageIndex + 1) / Double(max(1, currentPages.count))
            : 1.0
        return min(1, max(0, (Double(store.currentChapterIndex) + withinChapter) / chapters))
    }

    private var zenEInkReader: some View {
        GeometryReader { geo in
            let column: CGFloat = ReadingWidthPreset.isFullWidth(store.columnWidth)
                ? max(560, geo.size.width - 140)
                : min(max(CGFloat(store.columnWidth), 560), 1080)
            let sideMargin = max(0, (geo.size.width - column) / 2)
            ZStack(alignment: .bottom) {
                theme.paper.ignoresSafeArea()

                if let chapter = currentChapter {
                    if store.readerPagedMode {
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(alignment: .leading, spacing: store.fontSize * 0.74) {
                                if let page = activePage {
                                    ForEach(page.blocks) { block in
                                        renderBlock(block)
                                    }
                                }
                            }
                            .frame(maxWidth: column, alignment: .leading)
                            .padding(.horizontal, 56)
                            .padding(.top, max(72, geo.size.height * 0.11))
                            .padding(.bottom, 72)
                            .frame(maxWidth: .infinity)
                        }
                        .id(zenPageKey)
                        .transition(.opacity)

                        // Click the quiet side margins to turn pages (left = back, right = forward)
                        HStack(spacing: 0) {
                            zenTurnZone(
                                width: max(56, sideMargin),
                                direction: -1,
                                enabled: canGoBack
                            ) { store.previousPage() }
                            Spacer(minLength: 0)
                            zenTurnZone(
                                width: max(56, sideMargin),
                                direction: 1,
                                enabled: canGoForward
                            ) { store.nextPage() }
                        }
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView(.vertical, showsIndicators: false) {
                                VStack(alignment: .leading, spacing: store.fontSize * 0.78) {
                                    Color.clear.frame(height: 0).id("zen-chapter-top")

                                    ForEach(chapter.blocks) { block in
                                        renderBlock(block)
                                    }

                                    HStack {
                                        if store.currentChapterIndex > 0 {
                                            zenWhisperLink("←  Previous chapter") { store.previousChapter() }
                                        }
                                        Spacer()
                                        if store.currentChapterIndex + 1 < store.activeChapters.count {
                                            zenWhisperLink("Next chapter  →") { store.nextChapter() }
                                        }
                                    }
                                    .padding(.top, 48)
                                }
                                .frame(maxWidth: column, alignment: .leading)
                                .padding(.horizontal, 56)
                                .padding(.top, max(72, geo.size.height * 0.11))
                                .padding(.bottom, 96)
                                .frame(maxWidth: .infinity)
                            }
                            .onChange(of: store.currentChapterIndex) { _, _ in
                                proxy.scrollTo("zen-chapter-top", anchor: .top)
                            }
                        }
                    }

                    zenProgressWhisper(chapterTitle: chapter.title)
                }
            }
            // A soft crossfade on page turns, like an e-ink partial refresh
            .animation(.easeInOut(duration: 0.16), value: zenPageKey)
            .onContinuousHover { phase in
                var reveal = false
                if case .active(let location) = phase {
                    reveal = location.y > geo.size.height - 64
                }
                if reveal != zenProgressRevealed {
                    withAnimation(.easeOut(duration: reveal ? 0.2 : 0.5)) { zenProgressRevealed = reveal }
                }
            }
        }
    }

    private func zenTurnZone(width: CGFloat, direction: Int, enabled: Bool, action: @escaping () -> Void) -> some View {
        ZStack {
            Color.clear
            if enabled && zenHoveredMargin == direction {
                Image(systemName: direction < 0 ? "chevron.compact.left" : "chevron.compact.right")
                    .font(.system(size: 20, weight: .ultraLight))
                    .foregroundStyle(theme.inkMuted.opacity(0.32))
                    .transition(.opacity)
            }
        }
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.22)) {
                if hovering {
                    zenHoveredMargin = direction
                } else if zenHoveredMargin == direction {
                    zenHoveredMargin = 0
                }
            }
        }
        .onTapGesture {
            if enabled { action() }
        }
    }

    private func zenWhisperLink(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, design: .serif))
                .tracking(0.4)
                .foregroundStyle(theme.inkMuted.opacity(0.8))
        }
        .buttonStyle(.plain)
    }

    /// Ultra-faint hairline progress at the foot of the page; details whisper in on hover.
    private func zenProgressWhisper(chapterTitle: String) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(chapterTitle)
                    .lineLimit(1)
                Text("·")
                if store.readerPagedMode {
                    Text("p. \(store.currentPageIndex + 1) of \(max(1, currentPages.count))")
                    Text("·")
                } else {
                    Text("Ch. \(store.currentChapterIndex + 1) of \(max(1, store.activeChapters.count))")
                    Text("·")
                }
                Text("\(Int((bookProgress * 100).rounded()))%")
            }
            .font(.system(size: 10.5, design: .serif))
            .tracking(0.3)
            .foregroundStyle(theme.inkMuted.opacity(0.8))
            .frame(maxWidth: 520)
            .opacity(zenProgressRevealed ? 1 : 0)

            GeometryReader { bar in
                ZStack(alignment: .leading) {
                    Rectangle().fill(theme.ink.opacity(zenProgressRevealed ? 0.10 : 0.05))
                    Rectangle()
                        .fill(theme.ink.opacity(zenProgressRevealed ? 0.34 : 0.14))
                        .frame(width: bar.size.width * bookProgress)
                }
            }
            .frame(width: 180, height: 1)
        }
        .padding(.bottom, 16)
        .allowsHitTesting(false)
    }

    private var canGoBack: Bool {
        store.currentPageIndex > 0 || store.currentChapterIndex > 0
    }

    private var canGoForward: Bool {
        store.currentPageIndex + 1 < currentPages.count || store.currentChapterIndex + 1 < store.activeChapters.count
    }

    // MARK: - Rock-Solid AppKit Arrow-Key Monitor (Always Works in Reader & Physical Book Modes)

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard store.mode == .reader, !store.showSettings else { return event }
            // Do not hijack arrow keys if user is typing in a TextField
            if let responder = NSApp.keyWindow?.firstResponder, responder is NSTextView {
                return event
            }

            let step = (store.isWhimsicalMode && store.bookTwoPageSpread) ? 2 : 1
            switch event.keyCode {
            case 124, 121: // Right Arrow, Page Down
                store.nextPage(step: step)
                return nil
            case 123, 116: // Left Arrow, Page Up
                store.previousPage(step: step)
                return nil
            case 49: // Spacebar -> next page (Shift+Space -> previous page)
                if event.modifierFlags.contains(.shift) {
                    store.previousPage(step: step)
                } else {
                    store.nextPage(step: step)
                }
                return nil
            default:
                return event
            }
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    @ViewBuilder
    private func renderBlock(_ block: EPUBBlock) -> some View {
        switch block {
        case .heading(_, let level, let text, let spans):
            let headingSize = level == 1 ? store.fontSize * 1.5 : (level == 2 ? store.fontSize * 1.26 : store.fontSize * 1.12)
            let attr = store.font.attributedString(
                for: spans.isEmpty ? [EPUBInlineSpan(text: text)] : spans,
                size: headingSize,
                baseWeight: .bold,
                inkColor: theme.ink,
                linkColor: theme.accent
            )
            Text(attr)
                .padding(.top, level == 1 ? 12 : 6)
                .padding(.bottom, 4)
                .textSelection(.enabled)

        case .paragraph(_, let text, let spans):
            let highlighted = store.isTextHighlighted(text)
            let attr = store.font.attributedString(
                for: spans.isEmpty ? [EPUBInlineSpan(text: text)] : spans,
                size: store.fontSize,
                inkColor: theme.ink,
                linkColor: theme.accent
            )
            Text(attr)
                .tracking(zenEInkMode ? 0.12 : 0.04)
                .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                .padding(.horizontal, highlighted ? 10 : 0)
                .padding(.vertical, highlighted ? 6 : 0)
                .background(
                    highlighted
                        ? RoundedRectangle(cornerRadius: 5).fill(theme.accent.opacity(0.15))
                        : nil
                )
                .overlay(alignment: .leading) {
                    if highlighted {
                        Rectangle()
                            .fill(theme.accent)
                            .frame(width: 2.5)
                    }
                }
                .textSelection(.enabled)
                .contextMenu {
                    Button(highlighted ? "Remove Highlight" : "Highlight Passage") {
                        store.toggleHighlight(for: text)
                    }
                    Button("Copy Passage") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        store.flashStatus("Copied passage")
                    }
                }

        case .quote(_, let text, let spans):
            let highlighted = store.isTextHighlighted(text)
            let attr = store.font.attributedString(
                for: spans.isEmpty ? [EPUBInlineSpan(text: text)] : spans,
                size: store.fontSize,
                baseItalic: true,
                inkColor: theme.inkMuted,
                linkColor: theme.accent
            )
            HStack(alignment: .top, spacing: 14) {
                Rectangle()
                    .fill(highlighted ? theme.accent : theme.border)
                    .frame(width: 2.5)
                Text(attr)
                    .tracking(zenEInkMode ? 0.10 : 0.03)
                    .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                    .textSelection(.enabled)
            }
            .padding(.horizontal, highlighted ? 8 : 0)
            .padding(.vertical, 6)
            .background(
                highlighted
                    ? RoundedRectangle(cornerRadius: 5).fill(theme.accent.opacity(0.15))
                    : nil
            )
            .contextMenu {
                Button(highlighted ? "Remove Highlight" : "Highlight Quote") {
                    store.toggleHighlight(for: text)
                }
                Button("Copy Quote") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    store.flashStatus("Copied quote")
                }
            }

        case .divider:
            HStack {
                Spacer()
                Text("•  •  •")
                    .font(.caption)
                    .foregroundStyle(theme.inkMuted)
                Spacer()
            }
            .padding(.vertical, 10)
        }
    }
}

// MARK: - Reader Sidebar (TOC + Bookmarks/Highlights + Search + Reader Typography & E-Ink Settings)

private enum ReaderSidebarSection: String, CaseIterable {
    case contents = "TOC"
    case marks = "Notes"
    case search = "Search"
}

struct ReaderSidebarView: View {
    @Bindable var store: SeekerStore
    @AppStorage(ZenEInk.storageKey) private var zenEInkMode = false
    @State private var section: ReaderSidebarSection = .contents

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 52)

            // Back to Library + Bookmark current page
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Button {
                        store.openLibrary()
                    } label: {
                        Label("Library", systemImage: "books.vertical")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(store.theme.paper)
                            .foregroundStyle(store.theme.ink)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.toggleBookmarkForCurrentPage()
                    } label: {
                        Label(store.isCurrentPageBookmarked ? "Saved" : "Bookmark",
                              systemImage: store.isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(store.isCurrentPageBookmarked ? store.theme.accent : store.theme.paper)
                            .foregroundStyle(store.isCurrentPageBookmarked ? store.theme.accentForeground : store.theme.ink)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                if let book = store.activeBook {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.title)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(store.theme.ink)
                            .lineLimit(2)
                        Text(book.author)
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)

            Rectangle().fill(store.theme.border).frame(height: 1)

            // Quick E-Ink Reader Settings
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("READER")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(store.theme.inkMuted)
                    Spacer()
                    Picker("", selection: $store.readerPagedMode) {
                        Text("Paged").tag(true)
                        Text("Scroll").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 116)
                    .onChange(of: store.readerPagedMode) { _, _ in store.saveConfig() }
                }

                Picker("", selection: $store.font) {
                    ForEach(SeekerFont.allCases) { f in
                        Text(f.displayName).tag(f)
                    }
                }
                .labelsHidden()
                .onChange(of: store.font) { _, _ in store.saveConfig() }

                HStack {
                    Text("Size")
                        .font(.caption)
                        .foregroundStyle(store.theme.inkMuted)
                    Spacer()
                    Button("A−") {
                        store.fontSize = max(13, store.fontSize - 1)
                        store.saveConfig()
                    }
                    .buttonStyle(ReaderStepButtonStyle(theme: store.theme))

                    Text("\(Int(store.fontSize))")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(store.theme.ink)
                        .frame(width: 26)

                    Button("A+") {
                        store.fontSize = min(30, store.fontSize + 1)
                        store.saveConfig()
                    }
                    .buttonStyle(ReaderStepButtonStyle(theme: store.theme))
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Width")
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                        Spacer()
                        Text(ReadingWidthPreset.isFullWidth(store.columnWidth) ? "Full" : "\(Int(store.columnWidth)) px")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(store.theme.inkMuted)
                    }
                    HStack(spacing: 4) {
                        ForEach(ReadingWidthPreset.allCases) { preset in
                            let isSelected = ReadingWidthPreset.nearest(to: store.columnWidth) == preset
                            Button {
                                withAnimation(.easeInOut(duration: 0.14)) {
                                    store.columnWidth = preset.columnWidth
                                    store.saveConfig()
                                }
                            } label: {
                                Text(preset.shortName)
                                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                                    .background(isSelected ? store.theme.accent : store.theme.paper)
                                    .foregroundStyle(isSelected ? store.theme.accentForeground : store.theme.ink)
                                    .clipShape(RoundedRectangle(cornerRadius: 5))
                                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(isSelected ? store.theme.accent : store.theme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Warmth")
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                        Spacer()
                        Text("\(Int(store.paperWarmth * 100))%")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(store.theme.inkMuted)
                    }
                    Slider(value: $store.paperWarmth, in: 0...1)
                        .tint(store.theme.accent)
                        .onChange(of: store.paperWarmth) { _, _ in store.saveConfig() }
                }

                HStack(spacing: 5) {
                    ForEach(SeekerTheme.all) { t in
                        let selected = t.id == store.theme.id
                        Button {
                            store.setTheme(t)
                        } label: {
                            Circle()
                                .fill(t.paper)
                                .frame(width: 21, height: 21)
                                .overlay(
                                    Circle().stroke(selected ? store.theme.accent : t.border, lineWidth: selected ? 2.2 : 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .help(t.name)
                    }
                }

                Button {
                    ZenEInk.prepareEntry(store: store)
                    withAnimation(ZenEInk.animation) { zenEInkMode = true }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "leaf")
                            .font(.caption2.weight(.semibold))
                        Text("Zen E-Ink Mode")
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("⌥⌘Z")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(store.theme.inkMuted)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(store.theme.paper)
                    .foregroundStyle(store.theme.ink)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Enter deep, distraction-free Zen E-Ink reading mode (⌥⌘Z)")
            }
            .padding(12)

            Rectangle().fill(store.theme.border).frame(height: 1)

            // Contents / Notes (Bookmarks & Highlights) / Search Switcher
            Picker("", selection: $section) {
                Text("TOC").tag(ReaderSidebarSection.contents)
                Text("Notes (\((store.activeBook?.bookmarks.count ?? 0) + (store.activeBook?.highlights.count ?? 0)))").tag(ReaderSidebarSection.marks)
                Text("Search").tag(ReaderSidebarSection.search)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    if section == .contents {
                        ForEach(store.activeChapters) { ch in
                            let isCurrent = ch.index == store.currentChapterIndex
                            Button {
                                store.selectChapter(ch.index)
                            } label: {
                                Text(ch.title)
                                    .font(.caption.weight(isCurrent ? .semibold : .regular))
                                    .foregroundStyle(isCurrent ? store.theme.ink : store.theme.inkMuted)
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 6)
                                    .background(isCurrent ? store.theme.selection : .clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                        }
                    } else if section == .marks {
                        let bookmarks = store.activeBook?.bookmarks ?? []
                        let highlights = store.activeBook?.highlights ?? []

                        // Export reading notes to Markdown
                        Button {
                            store.exportReadingNotesToMarkdown()
                        } label: {
                            Label("Export Notes to Markdown", systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(store.theme.accent)
                                .foregroundStyle(store.theme.accentForeground)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 4)
                        .padding(.bottom, 6)

                        if highlights.isEmpty && bookmarks.isEmpty {
                            Text("Right-click any passage to highlight, or press ⌘D to bookmark a page.")
                                .font(.caption2)
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 10)
                        }

                        if !highlights.isEmpty {
                            Text("HIGHLIGHTS (\(highlights.count))")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(.horizontal, 6)
                                .padding(.top, 4)

                            ForEach(highlights) { hl in
                                HStack(alignment: .top, spacing: 6) {
                                    Button {
                                        store.jumpToHighlight(hl)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(hl.chapterTitle) · p.\(hl.pageIndex + 1)")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(store.theme.accent)
                                                .lineLimit(1)
                                            Text("“\(hl.quote)”")
                                                .font(.caption2)
                                                .foregroundStyle(store.theme.ink)
                                                .lineLimit(3)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        store.removeHighlight(hl)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(store.theme.inkMuted)
                                            .padding(4)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 7)
                                .background(store.theme.accent.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                        }

                        if !bookmarks.isEmpty {
                            Text("BOOKMARKS (\(bookmarks.count))")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(.horizontal, 6)
                                .padding(.top, 6)

                            ForEach(bookmarks) { bm in
                                HStack(alignment: .top, spacing: 6) {
                                    Button {
                                        store.jumpToBookmark(bm)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(bm.chapterTitle) · p.\(bm.pageIndex + 1)")
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(store.theme.ink)
                                                .lineLimit(1)
                                            Text(bm.snippet)
                                                .font(.caption2)
                                                .foregroundStyle(store.theme.inkMuted)
                                                .lineLimit(2)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        store.removeBookmark(bm)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(store.theme.inkMuted)
                                            .padding(4)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 7)
                                .background(store.theme.paper.opacity(0.6))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    } else {
                        // In-Book Full-Text Search
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption2)
                                .foregroundStyle(store.theme.inkMuted)
                            TextField("Search in book…", text: $store.bookSearchQuery)
                                .textFieldStyle(.plain)
                                .font(.caption)
                                .foregroundStyle(store.theme.ink)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(store.theme.paper)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                        .padding(.horizontal, 4)
                        .padding(.bottom, 6)

                        let results = store.searchActiveBook()
                        if store.bookSearchQuery.trimmingCharacters(in: .whitespaces).count < 2 {
                            Text("Type at least 2 characters to search across all chapters.")
                                .font(.caption2)
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(.horizontal, 8)
                        } else if results.isEmpty {
                            Text("No matches found.")
                                .font(.caption2)
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(.horizontal, 8)
                        } else {
                            ForEach(results) { res in
                                Button {
                                    store.selectChapter(res.chapterIndex, pageIndex: res.pageIndex)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(res.chapterTitle) · p.\(res.pageIndex + 1)")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(store.theme.accent)
                                            .lineLimit(1)
                                        Text(res.snippet)
                                            .font(.caption2)
                                            .foregroundStyle(store.theme.ink)
                                            .lineLimit(3)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 6)
                                    .background(store.theme.paper.opacity(0.65))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 54)
            }
        }
        .frame(width: 248)
        .background(store.theme.sidebar)
    }
}

private struct ReaderStepButtonStyle: ButtonStyle {
    let theme: SeekerTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(theme.paper)
            .foregroundStyle(theme.ink)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(theme.border, lineWidth: 1))
    }
}
