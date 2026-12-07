import SwiftUI
import AppKit

struct ReaderView: View {
    @Bindable var store: SeekerStore
    @State private var keyMonitor: Any? = nil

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
            if store.showReaderSidebar {
                ReaderSidebarView(store: store)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                Rectangle()
                    .fill(store.theme.border)
                    .frame(width: 1)
            }

            // Active Reading Surface: Interactive 3D Physical Book OR Focused E-Ink Reader
            if store.isWhimsicalMode {
                InteractiveBookView(store: store)
            } else {
                standardEInkReader
            }
        }
        .onAppear { installKeyMonitor() }
        .onDisappear { removeKeyMonitor() }
    }

    // MARK: - Focused E-Ink Reader (Paged & Scroll Modes + Bookmarks)

    private var standardEInkReader: some View {
        ZStack(alignment: .bottom) {
            store.theme.paper.ignoresSafeArea()

            if let chapter = currentChapter {
                if store.readerPagedMode {
                    // Paged E-Ink Mode (Right / Left arrow keys flip pages!)
                    VStack(spacing: 0) {
                        // Subtle running header + Bookmark button
                        HStack {
                            Text(store.activeBook?.title ?? "")
                                .font(.system(size: 11, design: .serif))
                                .foregroundStyle(store.theme.inkMuted)
                                .lineLimit(1)
                            Spacer()
                            Text(chapter.title)
                                .font(.system(size: 11, design: .serif))
                                .foregroundStyle(store.theme.inkMuted)
                                .lineLimit(1)

                            Button {
                                store.toggleBookmarkForCurrentPage()
                            } label: {
                                Image(systemName: store.isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                                    .font(.system(size: 13))
                                    .foregroundStyle(store.isCurrentPageBookmarked ? store.theme.accent : store.theme.inkMuted)
                                    .padding(.leading, 8)
                            }
                            .buttonStyle(.plain)
                            .help(store.isCurrentPageBookmarked ? "Remove Bookmark (⌘D)" : "Bookmark Page (⌘D)")
                        }
                        .frame(maxWidth: store.columnWidth)
                        .padding(.horizontal, 48)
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
                            .frame(maxWidth: store.columnWidth, alignment: .leading)
                            .padding(.horizontal, 48)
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
                                    .background(store.theme.surface)
                                    .foregroundStyle(canGoBack ? store.theme.ink : store.theme.inkMuted.opacity(0.4))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .disabled(!canGoBack)

                            Spacer()

                            Text("Ch. \(store.currentChapterIndex + 1)/\(max(1, store.activeChapters.count))  ·  Page \(store.currentPageIndex + 1)/\(max(1, currentPages.count))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)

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
                                .background(store.theme.surface)
                                .foregroundStyle(canGoForward ? store.theme.ink : store.theme.inkMuted.opacity(0.4))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .disabled(!canGoForward)
                        }
                        .frame(maxWidth: store.columnWidth)
                        .padding(.horizontal, 48)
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
                                        .foregroundStyle(store.theme.inkMuted)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(chapter.title)
                                        .font(.system(size: 11, design: .serif))
                                        .foregroundStyle(store.theme.inkMuted)
                                        .lineLimit(1)
                                    Button {
                                        store.toggleBookmarkForCurrentPage()
                                    } label: {
                                        Image(systemName: store.isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                                            .font(.system(size: 13))
                                            .foregroundStyle(store.isCurrentPageBookmarked ? store.theme.accent : store.theme.inkMuted)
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
                                            .background(store.theme.surface)
                                            .foregroundStyle(store.currentChapterIndex > 0 ? store.theme.ink : store.theme.inkMuted.opacity(0.45))
                                            .clipShape(RoundedRectangle(cornerRadius: 7))
                                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(store.currentChapterIndex == 0)

                                    Spacer()

                                    Text("\(store.currentChapterIndex + 1) / \(max(1, store.activeChapters.count))")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(store.theme.inkMuted)

                                    Spacer()

                                    Button { store.nextChapter() } label: {
                                        HStack(spacing: 5) {
                                            Text("Next")
                                            Image(systemName: "chevron.right")
                                        }
                                        .font(.callout.weight(.medium))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(store.theme.surface)
                                        .foregroundStyle(store.currentChapterIndex + 1 < store.activeChapters.count ? store.theme.ink : store.theme.inkMuted.opacity(0.45))
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(store.currentChapterIndex + 1 >= store.activeChapters.count)
                                }
                                .padding(.top, 36)
                                .padding(.bottom, 24)
                            }
                            .frame(maxWidth: store.columnWidth, alignment: .leading)
                            .padding(.horizontal, 48)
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
                        .foregroundStyle(store.theme.ink)
                    Button("Open Library") { store.openLibrary() }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(store.theme.accent)
                        .foregroundStyle(store.theme.accentForeground)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
            }
        }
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
        case .heading(_, let level, let text):
            Text(text)
                .font(store.font.swiftUIFont(
                    size: level == 1 ? store.fontSize * 1.5 : (level == 2 ? store.fontSize * 1.26 : store.fontSize * 1.12),
                    weight: .bold
                ))
                .foregroundStyle(store.theme.ink)
                .padding(.top, level == 1 ? 12 : 6)
                .padding(.bottom, 4)
                .textSelection(.enabled)

        case .paragraph(_, let text):
            let highlighted = store.isTextHighlighted(text)
            Text(text)
                .font(store.font.swiftUIFont(size: store.fontSize))
                .foregroundStyle(store.theme.ink)
                .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                .padding(.horizontal, highlighted ? 10 : 0)
                .padding(.vertical, highlighted ? 6 : 0)
                .background(
                    highlighted
                        ? RoundedRectangle(cornerRadius: 5).fill(store.theme.accent.opacity(0.15))
                        : nil
                )
                .overlay(alignment: .leading) {
                    if highlighted {
                        Rectangle()
                            .fill(store.theme.accent)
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

        case .quote(_, let text):
            let highlighted = store.isTextHighlighted(text)
            HStack(alignment: .top, spacing: 14) {
                Rectangle()
                    .fill(highlighted ? store.theme.accent : store.theme.border)
                    .frame(width: 2.5)
                Text(text)
                    .font(store.font.swiftUIFont(size: store.fontSize).italic())
                    .foregroundStyle(store.theme.inkMuted)
                    .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                    .textSelection(.enabled)
            }
            .padding(.horizontal, highlighted ? 8 : 0)
            .padding(.vertical, 6)
            .background(
                highlighted
                    ? RoundedRectangle(cornerRadius: 5).fill(store.theme.accent.opacity(0.15))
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
                    .foregroundStyle(store.theme.inkMuted)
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

                HStack(spacing: 6) {
                    ForEach(SeekerTheme.all) { t in
                        let selected = t.id == store.theme.id
                        Button {
                            store.setTheme(t)
                        } label: {
                            Circle()
                                .fill(t.paper)
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle().stroke(selected ? store.theme.accent : t.border, lineWidth: selected ? 2.2 : 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .help(t.name)
                    }
                }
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
