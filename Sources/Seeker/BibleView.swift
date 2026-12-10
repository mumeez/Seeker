import SwiftUI
import AppKit
import SeekerCore

// MARK: - Bible Mode View (Virtual Heirloom Leather Bible + E-Reader Mode + Parallel Split + Study Sidebar)

struct BibleView: View {
    @Bindable var store: SeekerStore
    @Bindable var bible: BibleStore

    @AppStorage("seeker.bible.yappStyle") private var yappStyleRaw: String = LeatherYappStyle.half.rawValue
    @AppStorage("seeker.bible.redLetter") private var isRedLetterEnabled: Bool = false

    @State private var keyMonitor: Any? = nil
    @State private var lastSpreadSize: CGSize = CGSize(width: 960, height: 640)

    // Two-stage 3D page-turn state (prevents inverted text, clipping, and double-turns)
    @State private var activeTurn: ActivePageTurn? = nil
    @State private var turnProgress: Double = 0
    @State private var turnCleanupTask: Task<Void, Never>? = nil

    // Hover states for outer page-turn margins & ribbons
    @State private var hoverLeftEdge: Bool = false
    @State private var hoverRightEdge: Bool = false
    @State private var hoveredRibbonIndex: Int? = nil

    // Verse highlighting & margin note popover state
    @State private var popoverVerseNumber: Int? = nil
    @State private var paragraphHighlightVerse: BibleVerse? = nil
    @State private var draftNoteText: String = ""

    // Offline download popover state
    @State private var showOfflinePopover: Bool = false

    // Sidebar state
    @State private var highlightColorFilter: BibleHighlightColor? = nil
    @State private var searchQuery: String = ""
    @State private var showAllPersonalNotes: Bool = false
    @State private var editingSidebarNoteID: String? = nil
    @State private var sidebarNoteDraft: String = ""

    private var yappStyle: LeatherYappStyle {
        LeatherYappStyle(rawValue: yappStyleRaw) ?? .half
    }

    var body: some View {
        HStack(spacing: 0) {
            // Main Bible Surface
            ZStack {
                if bible.isSplitView {
                    parallelSplitReader
                } else if bible.isVirtualBible {
                    virtualLeatherBible
                } else {
                    eInkBibleReader
                }

                // Floating Bible Top Bar
                VStack {
                    bibleToolbar
                        .padding(.top, 8)
                        .padding(.leading, 78)
                        .padding(.trailing, 54)
                    Spacer()
                }
            }

            // Study Sidebar (Notes / Highlights / Search)
            if bible.showReferencesSidebar {
                Rectangle()
                    .fill(store.theme.border)
                    .frame(width: 1)
                studySidebar
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .onAppear { installKeyMonitor() }
        .onDisappear {
            removeKeyMonitor()
            turnCleanupTask?.cancel()
        }
        .onChange(of: bible.primaryTranslation) { _, _ in
            cancelActiveTurn()
            bible.loadCurrentChapter()
            if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                bible.performSearch(query: searchQuery)
            }
        }
        .onChange(of: searchQuery) { _, newQuery in
            bible.performSearch(query: newQuery)
        }
        .onChange(of: bible.secondaryTranslation) { _, _ in
            bible.loadCurrentChapter()
        }
        .onChange(of: bible.isSplitView) { _, _ in
            cancelActiveTurn()
            bible.loadCurrentChapter()
        }
        .onChange(of: bible.primaryVerses) { _, newVerses in
            reconcileSpreadPosition(for: newVerses)
        }
        .onChange(of: bible.columnLayout) { _, _ in
            cancelActiveTurn()
            reconcileSpreadPosition(for: bible.primaryVerses)
        }
        .onChange(of: bible.textFormat) { _, _ in
            cancelActiveTurn()
            reconcileSpreadPosition(for: bible.primaryVerses)
        }
        .environment(\.openURL, OpenURLAction { url in
            if url.scheme == "seeker-verse",
               let verseNum = Int(url.lastPathComponent),
               let verse = bible.primaryVerses.first(where: { $0.number == verseNum }) {
                paragraphHighlightVerse = verse
                return .handled
            }
            return .systemAction
        })
        .popover(item: $paragraphHighlightVerse) { verse in
            verseHighlightPopoverContent(verse: verse)
        }
    }

    // MARK: - Top Bible Control Bar

    private var bibleToolbar: some View {
        HStack(spacing: 7) {
            // Book Picker
            Menu {
                Section("Old Testament") {
                    ForEach(BibleCanon.books.filter { $0.testament == "OT" }) { b in
                        Button(b.name) {
                            cancelActiveTurn()
                            bible.navigate(book: b.number, chapter: 1)
                        }
                    }
                }
                Section("New Testament") {
                    ForEach(BibleCanon.books.filter { $0.testament == "NT" }) { b in
                        Button(b.name) {
                            cancelActiveTurn()
                            bible.navigate(book: b.number, chapter: 1)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(bible.currentBook.name)
                        .font(.caption.weight(.semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(toolbarBg)
                .foregroundStyle(toolbarFg)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            // Chapter Picker
            Menu {
                ForEach(1...bible.currentBook.chapters, id: \.self) { ch in
                    Button("Chapter \(ch)") {
                        cancelActiveTurn()
                        bible.navigate(book: bible.selectedBookNumber, chapter: ch)
                    }
                }
            } label: {
                HStack(spacing: 3) {
                    Text("Ch. \(bible.selectedChapter)")
                        .font(.caption.weight(.semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(toolbarBg)
                .foregroundStyle(toolbarFg)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            // Primary Translation Picker (KJV / BSB / FBV)
            Menu {
                ForEach(BibleTranslation.allCases) { t in
                    Button {
                        bible.primaryTranslation = t
                    } label: {
                        let readyTag = bible.isTranslationOfflineReady(t) ? " · Offline Ready" : ""
                        if bible.primaryTranslation == t {
                            Label("\(t.fullName)\(readyTag)", systemImage: "checkmark")
                        } else {
                            Text("\(t.fullName)\(readyTag)")
                        }
                    }
                }
                Divider()
                Button {
                    showOfflinePopover = true
                } label: {
                    Label("Offline Downloads…", systemImage: "arrow.down.circle")
                }
            } label: {
                Text(bible.primaryTranslation.displayName)
                    .font(.system(size: 11, weight: .bold, design: .serif))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(toolbarBg)
                    .foregroundStyle(toolbarAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            // Offline Whole-Translation Download Button / Progress Pill / Offline Ready Badge
            Button {
                showOfflinePopover.toggle()
            } label: {
                HStack(spacing: 4) {
                    if let activeDL = bible.downloadingTranslation {
                        ProgressView()
                            .controlSize(.mini)
                            .scaleEffect(0.75)
                        Text("\(activeDL.displayName) \(bible.downloadCompletedCount)/\(bible.downloadTotalCount)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    } else if bible.isTranslationOfflineReady(bible.primaryTranslation) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10.5))
                            .foregroundStyle(isDarkBackdrop ? Color(hex: "#8ED09A") : Color(hex: "#2E7D47"))
                        Text("Offline Ready")
                            .font(.system(size: 10, weight: .semibold))
                    } else {
                        Image(systemName: "arrow.down.circle")
                            .font(.system(size: 11.5))
                    }
                }
                .padding(.horizontal, (bible.downloadingTranslation != nil || bible.isTranslationOfflineReady(bible.primaryTranslation)) ? 8 : 7)
                .frame(height: 26)
                .background(toolbarBg)
                .foregroundStyle(toolbarFg)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Download Full Bible Translations for Offline Reading & Search")
            .popover(isPresented: $showOfflinePopover, arrowEdge: .bottom) {
                offlineDownloadsPopover
            }

            // Secondary Translation Picker (shown in Split Mode)
            if bible.isSplitView {
                Text("vs")
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
                Menu {
                    ForEach(BibleTranslation.allCases) { t in
                        Button {
                            bible.secondaryTranslation = t
                        } label: {
                            if bible.secondaryTranslation == t {
                                Label(t.fullName, systemImage: "checkmark")
                            } else {
                                Text(t.fullName)
                            }
                        }
                    }
                } label: {
                    Text(bible.secondaryTranslation.displayName)
                        .font(.system(size: 11, weight: .bold, design: .serif))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(toolbarBg)
                        .foregroundStyle(toolbarAccent)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            Spacer()

            // Layout Controls (only when NOT in Split Mode)
            if !bible.isSplitView {
                // Single / Double Column Toggle
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        bible.columnLayout = bible.columnLayout == .double ? .single : .double
                    }
                } label: {
                    Image(systemName: bible.columnLayout == .double ? "rectangle.split.2x1" : "rectangle")
                        .font(.system(size: 12))
                        .frame(width: 28, height: 26)
                        .background(toolbarBg)
                        .foregroundStyle(toolbarFg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(bible.columnLayout == .double ? "Double Column (click for Single Column)" : "Single Column (click for Double Column)")

                // Verse-by-Verse / Paragraph Toggle
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        bible.textFormat = bible.textFormat == .verseByVerse ? .paragraph : .verseByVerse
                    }
                } label: {
                    Image(systemName: bible.textFormat == .verseByVerse ? "list.number" : "text.alignleft")
                        .font(.system(size: 12))
                        .frame(width: 28, height: 26)
                        .background(toolbarBg)
                        .foregroundStyle(toolbarFg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(bible.textFormat == .verseByVerse ? "Verse-by-Verse (click for Paragraph)" : "Paragraph Layout (click for Verse-by-Verse)")

                // Heirloom Leather Binding & Yapp Controls (Virtual Bible mode)
                if bible.isVirtualBible {
                    Menu {
                        Section("Heirloom Goatskin") {
                            ForEach(HeirloomBinding.allCases) { b in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        bible.binding = b
                                    }
                                } label: {
                                    if bible.binding == b {
                                        Label(b.rawValue, systemImage: "checkmark")
                                    } else {
                                        Text(b.rawValue)
                                    }
                                }
                            }
                        }
                        Section("Leather Yapp Overhang") {
                            ForEach(LeatherYappStyle.allCases) { style in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.22)) {
                                        yappStyleRaw = style.rawValue
                                    }
                                } label: {
                                    if yappStyle == style {
                                        Label(style.rawValue, systemImage: "checkmark")
                                    } else {
                                        Text(style.rawValue)
                                    }
                                }
                            }
                        }
                        Section("Audio") {
                            Button {
                                store.typewriterSoundEnabled.toggle()
                                store.saveConfig()
                            } label: {
                                if store.typewriterSoundEnabled {
                                    Label("Page-Turn Sounds", systemImage: "checkmark")
                                } else {
                                    Text("Page-Turn Sounds")
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(bible.binding.leatherColors[0])
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(bible.binding.goldFoil, lineWidth: 1))
                            Text("\(bible.binding.rawValue) · \(yappStyle.rawValue)")
                                .font(.caption2.weight(.medium))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(toolbarBg)
                        .foregroundStyle(toolbarFg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Choose Heirloom Goatskin Binding, Yapp Overhang & Page-Turn Sounds")
                } else {
                    // Reading Width / Margins Picker for E-Ink Bible Reader
                    Menu {
                        ForEach(ReadingWidthPreset.allCases) { preset in
                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    store.columnWidth = preset.columnWidth
                                    store.saveConfig()
                                }
                            } label: {
                                if ReadingWidthPreset.nearest(to: store.columnWidth) == preset {
                                    Label(preset.displayName, systemImage: "checkmark")
                                } else {
                                    Text(preset.displayName)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.left.and.right")
                                .font(.system(size: 10))
                            Text(ReadingWidthPreset.nearest(to: store.columnWidth).displayName)
                                .font(.caption2.weight(.medium))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(toolbarBg)
                        .foregroundStyle(toolbarFg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(toolbarBorder, lineWidth: 1))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Adjust Reading Width & Margins")
                }

                // Toggle Virtual Bible ON / OFF
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        bible.isVirtualBible.toggle()
                    }
                } label: {
                    Label(bible.isVirtualBible ? "Virtual" : "E-Ink", systemImage: bible.isVirtualBible ? "book.closed.fill" : "doc.plaintext")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(bible.isVirtualBible ? toolbarAccent.opacity(0.22) : toolbarBg)
                        .foregroundStyle(bible.isVirtualBible ? toolbarAccent : toolbarFg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(bible.isVirtualBible ? toolbarAccent : toolbarBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(bible.isVirtualBible ? "Switch to Regular E-Reader Look" : "Switch to Virtual Heirloom Leather Bible")
            }

            // Red-Letter Edition Toggle (Words of Christ in Rubric Crimson)
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    isRedLetterEnabled.toggle()
                }
            } label: {
                HStack(spacing: 4) {
                    Circle()
                        .fill(BibleRedLetter.crimsonColor(isDark: isDarkBackdrop || (!bible.isVirtualBible && store.theme.isDark)))
                        .frame(width: 7, height: 7)
                    Text("Red")
                        .font(.system(size: 10.5, weight: .semibold, design: .serif))
                }
                .padding(.horizontal, 8)
                .frame(height: 26)
                .background(isRedLetterEnabled ? BibleRedLetter.crimsonColor(isDark: isDarkBackdrop).opacity(isDarkBackdrop ? 0.24 : 0.14) : toolbarBg)
                .foregroundStyle(isRedLetterEnabled ? BibleRedLetter.crimsonColor(isDark: isDarkBackdrop || (!bible.isVirtualBible && store.theme.isDark)) : toolbarFg)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isRedLetterEnabled ? BibleRedLetter.crimsonColor(isDark: isDarkBackdrop).opacity(0.75) : toolbarBorder, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .help(isRedLetterEnabled ? "Red-Letter Edition ON (Words of Christ in Rubric Crimson)" : "Enable Red-Letter Edition (Words of Christ in Rubric Crimson)")

            // Parallel Split Toggle
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    bible.isSplitView.toggle()
                }
            } label: {
                Label("Split", systemImage: "rectangle.split.2x1.fill")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(bible.isSplitView ? store.theme.accent : toolbarBg)
                    .foregroundStyle(bible.isSplitView ? store.theme.accentForeground : toolbarFg)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(bible.isSplitView ? store.theme.accent : toolbarBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Compare Two Translations Side-by-Side (Single-Column Verse-by-Verse)")

            // Study Sidebar Toggle (Notes, Highlights, Search)
            let studyBadgeCount = bible.highlights.count + bible.verseNotes.count
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    bible.showReferencesSidebar.toggle()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "text.book.closed")
                        .font(.system(size: 12))
                    if studyBadgeCount > 0 {
                        Text("\(studyBadgeCount)")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    }
                }
                .padding(.horizontal, studyBadgeCount == 0 ? 7 : 8)
                .frame(height: 26)
                .background(bible.showReferencesSidebar ? store.theme.accent : toolbarBg)
                .foregroundStyle(bible.showReferencesSidebar ? store.theme.accentForeground : toolbarFg)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(bible.showReferencesSidebar ? store.theme.accent : toolbarBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Toggle Study Sidebar (Notes, Highlights & Search)")
        }
    }

    private var isDarkBackdrop: Bool { bible.isVirtualBible && !bible.isSplitView }
    private var toolbarBg: Color { isDarkBackdrop ? Color.black.opacity(0.56) : store.theme.surface }
    private var toolbarFg: Color { isDarkBackdrop ? Color(hex: "#F5ECD9") : store.theme.ink }
    private var toolbarBorder: Color { isDarkBackdrop ? Color.white.opacity(0.26) : store.theme.border }
    private var toolbarAccent: Color { isDarkBackdrop ? bible.binding.goldFoil : store.theme.accent }

    // MARK: - Offline Whole-Translation Download Popover

    private var offlineDownloadsPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Offline Bible Library")
                        .font(.subheadline.weight(.bold))
                    Text("Cache all \(BibleCanon.totalChapters.formatted()) chapters for instant offline reading & search")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            Divider()

            VStack(spacing: 10) {
                ForEach(BibleTranslation.allCases) { translation in
                    let cached = bible.cachedChapterCount(for: translation)
                    let isReady = bible.isTranslationOfflineReady(translation)
                    let isDownloadingThis = bible.downloadingTranslation == translation

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .center, spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 5) {
                                    Text(translation.displayName)
                                        .font(.caption.weight(.bold))
                                    if isReady {
                                        Label("Offline Ready", systemImage: "checkmark.circle.fill")
                                            .font(.system(size: 9.5, weight: .semibold))
                                            .foregroundStyle(Color(hex: "#2E7D47"))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color(hex: "#2E7D47").opacity(0.12))
                                            .clipShape(Capsule())
                                    }
                                }
                                Text("\(translation.fullName) · \(translation.styleSummary)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(translation.licenseSummary)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.tertiary)
                            }

                            Spacer()

                            if isDownloadingThis {
                                Button(role: .destructive) {
                                    bible.cancelOfflineDownload()
                                } label: {
                                    Text("Cancel")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            } else if !isReady {
                                Button {
                                    bible.startOfflineDownload(for: translation)
                                } label: {
                                    Label(cached > 0 ? "Resume" : "Download", systemImage: "arrow.down.circle")
                                        .font(.caption2.weight(.semibold))
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .disabled(bible.downloadingTranslation != nil)
                            }
                        }

                        if isDownloadingThis {
                            ProgressView(
                                value: Double(min(bible.downloadCompletedCount, bible.downloadTotalCount)),
                                total: Double(bible.downloadTotalCount)
                            )
                            .progressViewStyle(.linear)

                            HStack {
                                Text("\(bible.downloadCompletedCount.formatted()) / \(bible.downloadTotalCount.formatted()) chapters")
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if bible.downloadFailedCount > 0 {
                                    Text("\(bible.downloadFailedCount) skipped")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(.orange)
                                }
                            }
                        } else if !isReady {
                            Text("\(cached.formatted()) / \(BibleCanon.totalChapters.formatted()) chapters cached")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(9)
                    .background(Color.primary.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                }
            }

            if let status = bible.downloadStatusMessage {
                Text(status)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Texts provided via Free Use Bible API (bible.helloao.org)")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                Text("Saved locally to ~/Documents/Seeker/BibleCache")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .frame(width: 320)
        .onAppear {
            bible.refreshCachedCounts()
        }
    }

    // MARK: - 1. Virtual Heirloom Leather Bible Spread

    private var virtualLeatherBible: some View {
        ZStack {
            // Warm study desk backdrop
            Color(hex: "#191511").ignoresSafeArea()
            RadialGradient(
                colors: [Color(hex: "#3A2D21").opacity(0.46), Color(hex: "#1F1914").opacity(0.25), Color.black.opacity(0.62)],
                center: .center,
                startRadius: 80,
                endRadius: 820
            )
            .ignoresSafeArea()

            VStack(spacing: 6) {
                Color.clear.frame(height: 40)

                GeometryReader { geo in
                    let horizLip = yappStyle.horizontalLip
                    let vertLip = yappStyle.verticalLip
                    let progress = BibleCanon.readingProgress(book: bible.selectedBookNumber, chapter: bible.selectedChapter)

                    // Generous screen presence: scale up to fill most of the viewport
                    let maxTotalW = min(max(geo.size.width - 24, 520), 1520)
                    let maxTotalH = min(max(geo.size.height - 6, 360), 980)

                    // Noticeably wider red-under-gold art-gilt page-edge block proportional to position in Bible
                    let totalEdgeW = min(48, max(32, maxTotalW * 0.042))
                    let leftEdgeW = max(9, totalEdgeW * CGFloat(0.18 + 0.64 * progress))
                    let rightEdgeW = max(9, totalEdgeW - leftEdgeW)
                    let vertEdgeH: CGFloat = 7

                    let rawSpreadW = max(420, maxTotalW - horizLip * 2 - leftEdgeW - rightEdgeW)
                    let rawSpreadH = max(300, maxTotalH - vertLip * 2 - vertEdgeH * 2)
                    // Keep open-Bible proportions natural on ultra-wide monitors
                    let spreadW = min(rawSpreadW, rawSpreadH * 1.72)
                    let spreadH = rawSpreadH

                    let gutterW: CGFloat = 18
                    let pageW = (spreadW - gutterW) / 2

                    let pageBlockW = spreadW + leftEdgeW + rightEdgeW
                    let pageBlockH = spreadH + vertEdgeH * 2
                    let coverW = pageBlockW + horizLip * 2
                    let coverH = pageBlockH + vertLip * 2

                    // Shift the paper spread horizontally inside the page block so leftEdgeW and rightEdgeW reflect real thickness
                    let spreadOffsetX = (leftEdgeW - rightEdgeW) / 2

                    let pages = computePages(verses: bible.primaryVerses, spreadW: spreadW, spreadH: spreadH)
                    let maxLeftIdx = max(0, ((pages.count - 1) / 2) * 2)
                    let leftIdx = min((bible.spreadPageIndex / 2) * 2, maxLeftIdx)
                    let rightIdx = leftIdx + 1

                    let baseLeftVerses: [BibleVerse] = {
                        if let turn = activeTurn {
                            return turn.forward ? turn.oldLeftVerses : turn.newLeftVerses
                        }
                        return pages.indices.contains(leftIdx) ? pages[leftIdx] : []
                    }()
                    let baseRightVerses: [BibleVerse] = {
                        if let turn = activeTurn {
                            return turn.forward ? turn.newRightVerses : turn.oldRightVerses
                        }
                        return pages.indices.contains(rightIdx) ? pages[rightIdx] : []
                    }()
                    let baseLeftNum = activeTurn.map { $0.forward ? $0.oldLeftPageNum : $0.newLeftPageNum } ?? (leftIdx + 1)
                    let baseRightNum = activeTurn.map { $0.forward ? $0.newRightPageNum : $0.oldRightPageNum } ?? (rightIdx + 1)
                    let baseLeftFirst = activeTurn.map { $0.forward ? $0.oldLeftIsFirst : $0.newLeftIsFirst } ?? (leftIdx == 0)
                    let baseLeftBook = activeTurn.map { $0.forward ? $0.oldBookName : $0.newBookName } ?? bible.currentBook.name
                    let baseLeftCh = activeTurn.map { $0.forward ? $0.oldChapter : $0.newChapter } ?? bible.selectedChapter
                    let baseRightBook = activeTurn.map { $0.forward ? $0.newBookName : $0.oldBookName } ?? bible.currentBook.name
                    let baseRightCh = activeTurn.map { $0.forward ? $0.newChapter : $0.oldChapter } ?? bible.selectedChapter

                    ZStack {
                        // 1. Heirloom Goatskin Leather Cover (Full / Half / No Yapp)
                        HeirloomLeatherCoverView(
                            binding: bible.binding,
                            yappStyle: yappStyle,
                            width: coverW,
                            height: coverH
                        )

                        // 2. Wide Red-Under-Gold Art-Gilt Page Block
                        ZStack {
                            // Top & bottom art-gilt bevel backing
                            RoundedRectangle(cornerRadius: 4)
                                .fill(LinearGradient(
                                    colors: [
                                        Color(hex: "#8E1A20"),
                                        bible.binding.goldFoil.opacity(0.92),
                                        Color(hex: "#9B2024"),
                                        bible.binding.goldFoil.opacity(0.85),
                                        Color(hex: "#7A151A")
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                                .frame(width: pageBlockW, height: pageBlockH)
                                .shadow(color: Color.black.opacity(0.45), radius: 5, y: 3)

                            // Left & Right fanned art-gilt page-edge stacks
                            HStack(spacing: 0) {
                                ArtGiltPageEdgeView(isLeft: true, width: leftEdgeW, height: spreadH, goldFoil: bible.binding.goldFoil)
                                    .frame(width: leftEdgeW, height: spreadH)
                                Spacer(minLength: 0)
                                ArtGiltPageEdgeView(isLeft: false, width: rightEdgeW, height: spreadH, goldFoil: bible.binding.goldFoil)
                                    .frame(width: rightEdgeW, height: spreadH)
                            }
                            .frame(width: pageBlockW, height: spreadH)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                        }

                        // 3. Interactive Three Satin Ribbon Bookmarks
                        satinRibbonsView(spreadH: spreadH, vertLip: vertLip)
                            .offset(x: spreadOffsetX, y: spreadH / 2 + vertEdgeH + 14)

                        // 4. Open Two-Page India Paper Spread (Symmetric Left & Right Pages)
                        ZStack {
                            HStack(spacing: 0) {
                                // Left Page
                                bibleSpreadPage(
                                    verses: baseLeftVerses,
                                    isFirstPageOfChapter: baseLeftFirst,
                                    isLeft: true,
                                    pageNum: baseLeftNum,
                                    bookName: baseLeftBook,
                                    chapterNum: baseLeftCh,
                                    interactive: activeTurn == nil
                                )
                                .frame(width: pageW, height: spreadH)

                                // Center Gutter Spine Shadow & Curved Fold
                                centerGutterView(width: gutterW, height: spreadH)

                                // Right Page
                                bibleSpreadPage(
                                    verses: baseRightVerses,
                                    isFirstPageOfChapter: false,
                                    isLeft: false,
                                    pageNum: baseRightNum,
                                    bookName: baseRightBook,
                                    chapterNum: baseRightCh,
                                    interactive: activeTurn == nil
                                )
                                .frame(width: pageW, height: spreadH)
                            }
                            .frame(width: spreadW, height: spreadH)
                            .background(Color(hex: "#FAF4E6"))
                            .clipShape(RoundedRectangle(cornerRadius: 3))

                            // 5. Crisp Two-Stage 3D Turning Leaf Overlay (Zero inverted text, zero clipping)
                            if let turn = activeTurn {
                                turningLeafOverlay(
                                    turn: turn,
                                    progress: turnProgress,
                                    pageW: pageW,
                                    gutterW: gutterW,
                                    spreadH: spreadH
                                )
                                .allowsHitTesting(false)
                            }

                            // 6. Subtle Outer Margin Click Zones for Page Turning (never blocks verse text)
                            HStack {
                                pageEdgeTurnZone(isLeft: true, isHovered: hoverLeftEdge) {
                                    turnBiblePage(forward: false, spreadW: spreadW, spreadH: spreadH)
                                }
                                .onHover { hoverLeftEdge = $0 }

                                Spacer()

                                pageEdgeTurnZone(isLeft: false, isHovered: hoverRightEdge) {
                                    turnBiblePage(forward: true, spreadW: spreadW, spreadH: spreadH)
                                }
                                .onHover { hoverRightEdge = $0 }
                            }
                            .frame(width: spreadW, height: spreadH)
                        }
                        .offset(x: spreadOffsetX)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onAppear {
                        lastSpreadSize = CGSize(width: spreadW, height: spreadH)
                        reconcileSpreadPosition(for: bible.primaryVerses, spreadW: spreadW, spreadH: spreadH)
                    }
                    .onChange(of: CGSize(width: round(spreadW), height: round(spreadH))) { _, newSize in
                        lastSpreadSize = newSize
                        reconcileSpreadPosition(for: bible.primaryVerses, spreadW: newSize.width, spreadH: newSize.height)
                    }
                }

                // Compact Chapter / Spread Footer
                let totalPages = computePages(verses: bible.primaryVerses, spreadW: lastSpreadSize.width, spreadH: lastSpreadSize.height).count
                let totalSpreads = max(1, (totalPages + 1) / 2)
                let currentSpread = min(totalSpreads, (bible.spreadPageIndex / 2) + 1)

                HStack(spacing: 16) {
                    Button {
                        turnBiblePage(forward: false, spreadW: lastSpreadSize.width, spreadH: lastSpreadSize.height)
                    } label: {
                        Label("Previous", systemImage: "chevron.left")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color(hex: "#E8DFCE"))
                    }
                    .buttonStyle(.plain)
                    .disabled(!bible.canGoPreviousChapter && bible.spreadPageIndex == 0)
                    .opacity((!bible.canGoPreviousChapter && bible.spreadPageIndex == 0) ? 0.4 : 1.0)

                    Text("\(bible.currentBook.name) \(bible.selectedChapter)  ·  Spread \(currentSpread)/\(totalSpreads)  ·  \(bible.primaryTranslation.displayName)  ·  \(bible.binding.rawValue) (\(yappStyle.rawValue))")
                        .font(.system(size: 10.5, design: .serif))
                        .foregroundStyle(bible.binding.goldFoil.opacity(0.9))
                        .lineLimit(1)

                    Button {
                        turnBiblePage(forward: true, spreadW: lastSpreadSize.width, spreadH: lastSpreadSize.height)
                    } label: {
                        HStack(spacing: 4) {
                            Text("Next")
                            Image(systemName: "chevron.right")
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color(hex: "#E8DFCE"))
                    }
                    .buttonStyle(.plain)
                    .disabled(!bible.canGoNextChapter && currentSpread >= totalSpreads)
                    .opacity((!bible.canGoNextChapter && currentSpread >= totalSpreads) ? 0.4 : 1.0)
                }
                .padding(.bottom, 40)
            }
        }
    }

    // MARK: - Two-Stage 3D Page Turn Overlay

    @ViewBuilder
    private func turningLeafOverlay(
        turn: ActivePageTurn,
        progress: Double,
        pageW: CGFloat,
        gutterW: CGFloat,
        spreadH: CGFloat
    ) -> some View {
        let clamped = min(max(progress, 0), 1)
        let isFirstHalf = clamped < 0.5
        let halfProgress = isFirstHalf ? (clamped * 2.0) : ((clamped - 0.5) * 2.0)

        if turn.forward {
            if isFirstHalf {
                // Phase 1: Old right page lifts from right to spine (0° -> -90°)
                let angle = -90.0 * halfProgress
                let shadowOpacity = 0.28 * halfProgress
                HStack(spacing: 0) {
                    Color.clear.frame(width: pageW + gutterW)
                    bibleSpreadPage(
                        verses: turn.oldRightVerses,
                        isFirstPageOfChapter: false,
                        isLeft: false,
                        pageNum: turn.oldRightPageNum,
                        bookName: turn.oldBookName,
                        chapterNum: turn.oldChapter,
                        interactive: false
                    )
                    .overlay(Color.black.opacity(shadowOpacity))
                    .frame(width: pageW, height: spreadH)
                    .rotation3DEffect(
                        .degrees(angle),
                        axis: (x: 0, y: 1, z: 0),
                        anchor: .leading,
                        perspective: 0.42
                    )
                    .shadow(color: Color.black.opacity(0.32 * halfProgress), radius: 10, x: -6)
                }
            } else {
                // Phase 2: New left page settles from spine onto left (+90° -> 0°) — never mirrored!
                let angle = 90.0 * (1.0 - halfProgress)
                let shadowOpacity = 0.28 * (1.0 - halfProgress)
                HStack(spacing: 0) {
                    bibleSpreadPage(
                        verses: turn.newLeftVerses,
                        isFirstPageOfChapter: turn.newLeftIsFirst,
                        isLeft: true,
                        pageNum: turn.newLeftPageNum,
                        bookName: turn.newBookName,
                        chapterNum: turn.newChapter,
                        interactive: false
                    )
                    .overlay(Color.black.opacity(shadowOpacity))
                    .frame(width: pageW, height: spreadH)
                    .rotation3DEffect(
                        .degrees(angle),
                        axis: (x: 0, y: 1, z: 0),
                        anchor: .trailing,
                        perspective: 0.42
                    )
                    .shadow(color: Color.black.opacity(0.30 * (1.0 - halfProgress)), radius: 10, x: 6)
                    Color.clear.frame(width: pageW + gutterW)
                }
            }
        } else {
            if isFirstHalf {
                // Phase 1: Old left page lifts from left to spine (0° -> +90°)
                let angle = 90.0 * halfProgress
                let shadowOpacity = 0.28 * halfProgress
                HStack(spacing: 0) {
                    bibleSpreadPage(
                        verses: turn.oldLeftVerses,
                        isFirstPageOfChapter: turn.oldLeftIsFirst,
                        isLeft: true,
                        pageNum: turn.oldLeftPageNum,
                        bookName: turn.oldBookName,
                        chapterNum: turn.oldChapter,
                        interactive: false
                    )
                    .overlay(Color.black.opacity(shadowOpacity))
                    .frame(width: pageW, height: spreadH)
                    .rotation3DEffect(
                        .degrees(angle),
                        axis: (x: 0, y: 1, z: 0),
                        anchor: .trailing,
                        perspective: 0.42
                    )
                    .shadow(color: Color.black.opacity(0.32 * halfProgress), radius: 10, x: 6)
                    Color.clear.frame(width: pageW + gutterW)
                }
            } else {
                // Phase 2: New right page settles from spine onto right (-90° -> 0°) — never mirrored!
                let angle = -90.0 * (1.0 - halfProgress)
                let shadowOpacity = 0.28 * (1.0 - halfProgress)
                HStack(spacing: 0) {
                    Color.clear.frame(width: pageW + gutterW)
                    bibleSpreadPage(
                        verses: turn.newRightVerses,
                        isFirstPageOfChapter: false,
                        isLeft: false,
                        pageNum: turn.newRightPageNum,
                        bookName: turn.newBookName,
                        chapterNum: turn.newChapter,
                        interactive: false
                    )
                    .overlay(Color.black.opacity(shadowOpacity))
                    .frame(width: pageW, height: spreadH)
                    .rotation3DEffect(
                        .degrees(angle),
                        axis: (x: 0, y: 1, z: 0),
                        anchor: .leading,
                        perspective: 0.42
                    )
                    .shadow(color: Color.black.opacity(0.30 * (1.0 - halfProgress)), radius: 10, x: -6)
                }
            }
        }
    }

    private func pageEdgeTurnZone(isLeft: Bool, isHovered: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                LinearGradient(
                    colors: isLeft
                        ? [Color(hex: "#6B5740").opacity(isHovered ? 0.14 : 0.0), Color.clear]
                        : [Color.clear, Color(hex: "#6B5740").opacity(isHovered ? 0.14 : 0.0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                Image(systemName: isLeft ? "chevron.left" : "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(hex: "#7A2E2A").opacity(isHovered ? 0.78 : 0.0))
            }
            .frame(width: 24)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isLeft ? "Previous Page" : "Next Page")
    }

    // MARK: - Center Gutter Spine & Interactive Satin Ribbons

    private func centerGutterView(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color(hex: "#EADFC9"), location: 0.0),
                    .init(color: Color(hex: "#BFA98B").opacity(0.65), location: 0.28),
                    .init(color: Color.black.opacity(0.34), location: 0.5),
                    .init(color: Color(hex: "#BFA98B").opacity(0.65), location: 0.72),
                    .init(color: Color(hex: "#EADFC9"), location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            // Fine sewn-spine center crease line
            Rectangle()
                .fill(Color.black.opacity(0.35))
                .frame(width: 1)
        }
        .frame(width: width, height: height)
    }

    private func satinRibbonsView(spreadH: CGFloat, vertLip: CGFloat) -> some View {
        let angles: [Double] = [-5.0, 0.5, 5.5]
        let lengths: [CGFloat] = [44, 54, 48]

        return ZStack(alignment: .top) {
            HStack(alignment: .top, spacing: 7) {
                ForEach(Array(bible.binding.ribbonColors.enumerated()), id: \.offset) { idx, col in
                    let bookmark = bible.ribbons.indices.contains(idx) ? bible.ribbons[idx] : BibleRibbonBookmark.defaults[idx]
                    let isHovered = hoveredRibbonIndex == idx
                    let isCurrentHere = bookmark.bookNumber == bible.selectedBookNumber && bookmark.chapter == bible.selectedChapter

                    Button {
                        cancelActiveTurn()
                        bible.jumpToRibbon(idx)
                    } label: {
                        ZStack {
                            RibbonMarkerShape()
                                .fill(LinearGradient(
                                    colors: [col.opacity(0.95), col, col.opacity(0.78)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ))
                            // Woven satin sheen stripe
                            RibbonMarkerShape()
                                .fill(LinearGradient(
                                    colors: [Color.clear, Color.white.opacity(0.22), Color.clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ))
                                .padding(.horizontal, 2)
                            if isCurrentHere {
                                Circle()
                                    .fill(bible.binding.goldFoil)
                                    .frame(width: 3.5, height: 3.5)
                                    .offset(y: -8)
                            }
                        }
                        .frame(width: 10.5, height: lengths[idx] + (isHovered ? 4 : 0))
                        .rotationEffect(.degrees(angles[idx]), anchor: .top)
                        .shadow(color: Color.black.opacity(0.45), radius: 3, y: 2)
                        .animation(.easeOut(duration: 0.14), value: isHovered)
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        hoveredRibbonIndex = hovering ? idx : (hoveredRibbonIndex == idx ? nil : hoveredRibbonIndex)
                    }
                    .contextMenu {
                        Button("Jump to \(bookmark.referenceTitle)") {
                            cancelActiveTurn()
                            bible.jumpToRibbon(idx)
                        }
                        Button("Move Ribbon \(idx + 1) to \(bible.currentBook.name) \(bible.selectedChapter)") {
                            bible.setRibbon(idx, book: bible.selectedBookNumber, chapter: bible.selectedChapter)
                        }
                    }
                    .help("Ribbon \(idx + 1): \(bookmark.referenceTitle) (Click to jump · Right-click to move here)")
                }
            }

            if let idx = hoveredRibbonIndex, bible.ribbons.indices.contains(idx) {
                let bm = bible.ribbons[idx]
                Text("Ribbon \(idx + 1) · \(bm.referenceTitle)")
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .foregroundStyle(Color(hex: "#F5EAD4"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.black.opacity(0.78))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(bible.binding.goldFoil.opacity(0.55), lineWidth: 0.8))
                    .offset(y: -26)
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: - Single Bible Spread Page

    private func bibleSpreadPage(
        verses: [BibleVerse],
        isFirstPageOfChapter: Bool,
        isLeft: Bool,
        pageNum: Int,
        bookName: String,
        chapterNum: Int,
        interactive: Bool
    ) -> some View {
        ZStack {
            // Warm India Bible paper gradient (simulates subtle page curvature)
            LinearGradient(
                stops: isLeft
                    ? [
                        .init(color: Color(hex: "#F5ECDA"), location: 0.0),
                        .init(color: Color(hex: "#FCF7EC"), location: 0.25),
                        .init(color: Color(hex: "#FBF5E8"), location: 0.82),
                        .init(color: Color(hex: "#EDE2CC"), location: 1.0)
                    ]
                    : [
                        .init(color: Color(hex: "#EDE2CC"), location: 0.0),
                        .init(color: Color(hex: "#FBF5E8"), location: 0.18),
                        .init(color: Color(hex: "#FCF7EC"), location: 0.75),
                        .init(color: Color(hex: "#F5ECDA"), location: 1.0)
                    ],
                startPoint: .leading,
                endPoint: .trailing
            )

            // Curved inner gutter shading & specular arch ridge
            HStack {
                if !isLeft {
                    LinearGradient(
                        colors: [Color.black.opacity(0.14), Color.black.opacity(0.04), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 34)
                }
                Spacer()
                if isLeft {
                    LinearGradient(
                        colors: [Color.clear, Color.black.opacity(0.04), Color.black.opacity(0.14)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 34)
                }
            }
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 8) {
                // Running Header
                HStack {
                    if isLeft {
                        Text("\(bookName.uppercased()) \(chapterNum)")
                            .font(.system(size: 9.5, weight: .semibold, design: .serif))
                            .tracking(1.5)
                            .foregroundStyle(Color(hex: "#842525"))
                        Spacer()
                        Text(bible.primaryTranslation.displayName)
                            .font(.system(size: 9, design: .serif))
                            .foregroundStyle(Color(hex: "#7B6E5C"))
                    } else {
                        Text(bible.primaryTranslation.fullName)
                            .font(.system(size: 9, design: .serif))
                            .foregroundStyle(Color(hex: "#7B6E5C"))
                        Spacer()
                        Text("\(pageNum)")
                            .font(.system(size: 9.5, weight: .semibold, design: .serif))
                            .foregroundStyle(Color(hex: "#842525"))
                    }
                }
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color(hex: "#D5C5A8")).frame(height: 0.75)
                }

                if bible.isLoading && verses.isEmpty {
                    Spacer()
                    HStack {
                        Spacer()
                        ProgressView().scaleEffect(0.75)
                        Text("Loading \(bookName) \(chapterNum)…")
                            .font(.caption)
                            .foregroundStyle(Color(hex: "#6B5E4E"))
                        Spacer()
                    }
                    Spacer()
                } else if verses.isEmpty && isLeft, let notice = bible.loadNotice {
                    Spacer()
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(Color(hex: "#6B5E4E"))
                        .multilineTextAlignment(.center)
                        .padding()
                    Spacer()
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 8) {
                            if isFirstPageOfChapter {
                                HStack(alignment: .firstTextBaseline, spacing: 9) {
                                    Text("\(chapterNum)")
                                        .font(.system(size: 34, weight: .bold, design: .serif))
                                        .foregroundStyle(Color(hex: "#8C2323"))
                                    Text(bookName.uppercased())
                                        .font(.system(size: 12.5, weight: .semibold, design: .serif))
                                        .tracking(2.0)
                                        .foregroundStyle(Color(hex: "#3A2F24"))
                                }
                                .padding(.bottom, 2)
                            }

                            renderVersesBlock(
                                verses: verses,
                                bookNumber: bible.selectedBookNumber,
                                chapterNumber: chapterNum,
                                inkColor: Color(hex: "#1E1914"),
                                verseNumColor: Color(hex: "#8C2323"),
                                fontSize: max(13.5, store.fontSize - 3.0),
                                columnLayout: bible.columnLayout,
                                textFormat: bible.textFormat,
                                isDarkSurface: false,
                                showColumnRule: true,
                                interactive: interactive
                            )
                        }
                        .padding(.bottom, 6)
                    }
                }
            }
            .padding(.leading, isLeft ? 28 : 22)
            .padding(.trailing, isLeft ? 22 : 28)
            .padding(.vertical, 18)
        }
    }

    // MARK: - 2. Regular E-Ink Bible Reader (Virtual Bible OFF)

    private var eInkBibleReader: some View {
        ZStack {
            store.theme.paper.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(bible.currentBook.name) \(bible.selectedChapter)")
                            .font(store.font.swiftUIFont(size: store.fontSize * 1.45, weight: .bold))
                            .foregroundStyle(store.theme.ink)
                        Spacer()
                        Text(bible.primaryTranslation.fullName)
                            .font(.caption)
                            .foregroundStyle(store.theme.inkMuted)
                    }
                    .padding(.bottom, 6)

                    if bible.isLoading && bible.primaryVerses.isEmpty {
                        HStack(spacing: 8) {
                            ProgressView().scaleEffect(0.75)
                            Text("Loading chapter…")
                                .font(.callout)
                                .foregroundStyle(store.theme.inkMuted)
                        }
                        .padding(.vertical, 24)
                    } else if bible.primaryVerses.isEmpty, let notice = bible.loadNotice {
                        Text(notice)
                            .font(.callout)
                            .foregroundStyle(store.theme.inkMuted)
                            .padding(.vertical, 24)
                    } else {
                        renderVersesBlock(
                            verses: bible.primaryVerses,
                            bookNumber: bible.selectedBookNumber,
                            chapterNumber: bible.selectedChapter,
                            inkColor: store.theme.ink,
                            verseNumColor: store.theme.accent,
                            fontSize: store.fontSize,
                            columnLayout: bible.columnLayout,
                            textFormat: bible.textFormat,
                            isDarkSurface: store.theme.isDark,
                            showColumnRule: false,
                            interactive: true
                        )
                    }

                    chapterNavFooter
                        .padding(.top, 24)
                }
                .frame(
                    maxWidth: ReadingWidthPreset.isFullWidth(store.columnWidth)
                        ? .infinity
                        : (bible.columnLayout == .double ? max(CGFloat(store.columnWidth), 1080) : CGFloat(store.columnWidth)),
                    alignment: .leading
                )
                .padding(.horizontal, 36)
                .padding(.top, 64)
                .padding(.bottom, 76)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - 3. Parallel Split Mode

    private var parallelSplitReader: some View {
        ZStack {
            store.theme.paper.ignoresSafeArea()

            VStack(spacing: 0) {
                Color.clear.frame(height: 52)

                // Column Headers
                HStack(spacing: 0) {
                    HStack {
                        Text("\(bible.currentBook.name) \(bible.selectedChapter)")
                            .font(store.font.swiftUIFont(size: 16, weight: .bold))
                            .foregroundStyle(store.theme.ink)
                        Spacer()
                        Text(bible.primaryTranslation.fullName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(store.theme.accent)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)

                    Rectangle().fill(store.theme.border).frame(width: 1, height: 32)

                    HStack {
                        Text("\(bible.currentBook.name) \(bible.selectedChapter)")
                            .font(store.font.swiftUIFont(size: 16, weight: .bold))
                            .foregroundStyle(store.theme.ink)
                        Spacer()
                        Text(bible.secondaryTranslation.fullName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(store.theme.accent)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                }
                .background(store.theme.surface.opacity(0.6))

                Rectangle().fill(store.theme.border).frame(height: 1)

                if let secNotice = bible.secondaryLoadNotice {
                    Text("\(bible.secondaryTranslation.displayName): \(secNotice)")
                        .font(.caption2)
                        .foregroundStyle(store.theme.inkMuted)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(store.theme.surface.opacity(0.45))
                }

                // Aligned Verse-by-Verse Rows
                ScrollView {
                    let leftByNum = Dictionary(bible.primaryVerses.map { ($0.number, $0) }, uniquingKeysWith: { first, _ in first })
                    let rightByNum = Dictionary(bible.secondaryVerses.map { ($0.number, $0) }, uniquingKeysWith: { first, _ in first })
                    let allNumbers = Array(Set(bible.primaryVerses.map(\.number) + bible.secondaryVerses.map(\.number))).sorted()

                    VStack(spacing: 0) {
                        if allNumbers.isEmpty {
                            Text(bible.isLoading ? "Loading parallel translations…" : (bible.loadNotice ?? "Select a chapter to compare."))
                                .font(.callout)
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(36)
                        } else {
                            ForEach(allNumbers, id: \.self) { num in
                                let hl = bible.highlightForCurrentChapter(verse: num)
                                let primaryText = leftByNum[num]?.text ?? rightByNum[num]?.text ?? ""
                                let verseModel = BibleVerse(number: num, text: primaryText)

                                HStack(alignment: .top, spacing: 0) {
                                    parallelVerseCell(number: num, text: leftByNum[num]?.text ?? "—")
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Rectangle()
                                        .fill(store.theme.border.opacity(0.55))
                                        .frame(width: 1)

                                    parallelVerseCell(number: num, text: rightByNum[num]?.text ?? "—")
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .background(hl?.color.fill(isDark: store.theme.isDark) ?? Color.clear)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    popoverVerseNumber = (popoverVerseNumber == num) ? nil : num
                                }
                                .popover(isPresented: Binding(
                                    get: { popoverVerseNumber == num },
                                    set: { if !$0 && popoverVerseNumber == num { popoverVerseNumber = nil } }
                                )) {
                                    verseHighlightPopoverContent(verse: verseModel)
                                }
                                .contextMenu {
                                    verseContextMenu(verse: verseModel)
                                }
                                .overlay(alignment: .bottom) {
                                    Rectangle()
                                        .fill(store.theme.border.opacity(0.3))
                                        .frame(height: 0.6)
                                }
                            }
                        }

                        chapterNavFooter
                            .padding(.horizontal, 36)
                            .padding(.top, 24)
                            .padding(.bottom, 76)
                    }
                }
            }
        }
    }

    private func parallelVerseCell(number: Int, text: String) -> some View {
        let hasNote = bible.verseNoteForCurrentChapter(verse: number) != nil
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(number)")
                    .font(.system(size: max(11, store.fontSize - 6), weight: .bold, design: .monospaced))
                    .foregroundStyle(store.theme.accent)
                if hasNote {
                    Circle()
                        .fill(store.theme.accent.opacity(0.8))
                        .frame(width: 4.5, height: 4.5)
                }
            }
            .frame(width: 24, alignment: .trailing)

            styledVerseText(
                book: bible.selectedBookNumber,
                chapter: bible.selectedChapter,
                verse: number,
                text: text,
                inkColor: store.theme.ink,
                isDarkSurface: store.theme.isDark,
                font: store.font.swiftUIFont(size: max(15, store.fontSize - 1))
            )
            .lineSpacing(store.fontSize * (store.lineSpacing - 1.1))
            .textSelection(.enabled)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
    }

    // MARK: - 4. Study Sidebar (Notes / Highlights / Search)

    private var studySidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 50)

            // Header + Export + Close
            HStack(spacing: 8) {
                Text("Study Margin")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(store.theme.ink)
                Spacer()

                Menu {
                    Button {
                        exportBibleStudyToSeekerNote(currentChapterOnly: true)
                    } label: {
                        Label("Export \(bible.currentBook.name) \(bible.selectedChapter) to Seeker Note", systemImage: "doc.text")
                    }
                    Button {
                        exportBibleStudyToSeekerNote(currentChapterOnly: false)
                    } label: {
                        Label("Export All Notes & Highlights to Seeker Note", systemImage: "books.vertical")
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 10.5))
                        Text("Export")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(store.theme.paper.opacity(0.8))
                    .foregroundStyle(store.theme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 0.8))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Export Bible Margin Notes & Highlights to a Seeker Markdown Note")

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        bible.showReferencesSidebar = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(store.theme.inkMuted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)

            // 3-Tab Switcher
            HStack(spacing: 4) {
                ForEach(BibleSidebarTab.allCases) { tab in
                    let isSelected = bible.sidebarTab == tab
                    Button {
                        bible.sidebarTab = tab
                    } label: {
                        HStack(spacing: 3) {
                            Text(tab.rawValue)
                                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                            if tab == .notes && !bible.verseNotes.isEmpty {
                                Text("\(bible.verseNotes.count)")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                            } else if tab == .highlights && !bible.highlights.isEmpty {
                                Text("\(bible.highlights.count)")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(isSelected ? store.theme.accent : store.theme.paper.opacity(0.65))
                        .foregroundStyle(isSelected ? store.theme.accentForeground : store.theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Rectangle().fill(store.theme.border).frame(height: 1)

            switch bible.sidebarTab {
            case .notes:
                notesSidebarContent
            case .highlights:
                highlightsSidebarContent
            case .search:
                searchSidebarContent
            }
        }
        .frame(width: 292)
        .background(store.theme.sidebar)
    }

    private var notesSidebarContent: some View {
        let displayedNotes = showAllPersonalNotes ? bible.sortedVerseNotes : bible.verseNotesForCurrentChapter

        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Personal Margin Notes Section
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text("MY MARGIN NOTES")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(store.theme.inkMuted)

                        Spacer()

                        HStack(spacing: 2) {
                            Button {
                                showAllPersonalNotes = false
                            } label: {
                                Text("Chapter")
                                    .font(.system(size: 9.5, weight: !showAllPersonalNotes ? .semibold : .regular))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(!showAllPersonalNotes ? store.theme.accent.opacity(0.18) : Color.clear)
                                    .foregroundStyle(!showAllPersonalNotes ? store.theme.accent : store.theme.inkMuted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Button {
                                showAllPersonalNotes = true
                            } label: {
                                Text("All (\(bible.verseNotes.count))")
                                    .font(.system(size: 9.5, weight: showAllPersonalNotes ? .semibold : .regular))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(showAllPersonalNotes ? store.theme.accent.opacity(0.18) : Color.clear)
                                    .foregroundStyle(showAllPersonalNotes ? store.theme.accent : store.theme.inkMuted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if displayedNotes.isEmpty {
                        Text(showAllPersonalNotes
                             ? "No margin notes yet. Click or right-click any verse to attach a personal note."
                             : "No margin notes in \(bible.currentBook.name) \(bible.selectedChapter). Click any verse to add one.")
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(store.theme.paper.opacity(0.5))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border.opacity(0.5), lineWidth: 1))
                    } else {
                        ForEach(displayedNotes) { note in
                            let isEditing = editingSidebarNoteID == note.id
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    Image(systemName: "note.text")
                                        .font(.system(size: 10))
                                        .foregroundStyle(store.theme.accent)

                                    Button {
                                        cancelActiveTurn()
                                        bible.navigate(book: note.bookNumber, chapter: note.chapter, verse: note.verse)
                                    } label: {
                                        Text(note.referenceTitle)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(store.theme.ink)
                                    }
                                    .buttonStyle(.plain)

                                    Text(note.translation)
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundStyle(store.theme.inkMuted)

                                    Spacer()

                                    Button {
                                        if isEditing {
                                            editingSidebarNoteID = nil
                                        } else {
                                            editingSidebarNoteID = note.id
                                            sidebarNoteDraft = note.noteText
                                        }
                                    } label: {
                                        Image(systemName: isEditing ? "xmark" : "pencil")
                                            .font(.system(size: 10))
                                            .foregroundStyle(store.theme.inkMuted)
                                    }
                                    .buttonStyle(.plain)
                                    .help(isEditing ? "Cancel Edit" : "Edit Note")

                                    Button {
                                        if editingSidebarNoteID == note.id {
                                            editingSidebarNoteID = nil
                                        }
                                        bible.removeVerseNote(id: note.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 10))
                                            .foregroundStyle(store.theme.inkMuted)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Delete Margin Note")
                                }

                                if isEditing {
                                    TextEditor(text: $sidebarNoteDraft)
                                        .font(.caption)
                                        .scrollContentBackground(.hidden)
                                        .padding(6)
                                        .frame(height: 72)
                                        .background(store.theme.paper)
                                        .clipShape(RoundedRectangle(cornerRadius: 5))
                                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 1))

                                    HStack {
                                        Spacer()
                                        Button("Cancel") {
                                            editingSidebarNoteID = nil
                                        }
                                        .font(.caption2)
                                        .buttonStyle(.plain)
                                        .foregroundStyle(store.theme.inkMuted)

                                        Button("Save") {
                                            bible.setVerseNote(
                                                book: note.bookNumber,
                                                chapter: note.chapter,
                                                verse: note.verse,
                                                verseText: note.versePreview,
                                                noteText: sidebarNoteDraft
                                            )
                                            editingSidebarNoteID = nil
                                        }
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(store.theme.accent)
                                        .foregroundStyle(store.theme.accentForeground)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                        .buttonStyle(.plain)
                                    }
                                } else {
                                    Text(note.noteText)
                                        .font(.caption)
                                        .foregroundStyle(store.theme.ink)
                                        .fixedSize(horizontal: false, vertical: true)

                                    if !note.versePreview.isEmpty {
                                        Text("“\(note.versePreview)”")
                                            .font(.system(size: 10.5, design: .serif))
                                            .italic()
                                            .foregroundStyle(store.theme.inkMuted)
                                            .lineLimit(2)
                                    }
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(store.theme.paper.opacity(0.85))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.accent.opacity(0.28), lineWidth: 1))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                guard !isEditing else { return }
                                cancelActiveTurn()
                                bible.navigate(book: note.bookNumber, chapter: note.chapter, verse: note.verse)
                            }
                        }
                    }
                }

                if !bible.kjvReferencesForCurrentChapter.isEmpty {
                    Divider()

                    Text("\(bible.currentBook.name) \(bible.selectedChapter) · KJV Cross-References & Notes")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(store.theme.inkMuted)

                    ForEach(bible.kjvReferencesForCurrentChapter) { ref in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("v.\(ref.verse)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(store.theme.accent.opacity(0.18))
                                    .foregroundStyle(store.theme.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))

                                Text(ref.kind.uppercased())
                                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(store.theme.inkMuted)

                                Spacer()

                                if let targetBook = ref.targetBookNumber, let targetCh = ref.targetChapter {
                                    Button {
                                        cancelActiveTurn()
                                        bible.navigate(book: targetBook, chapter: targetCh)
                                    } label: {
                                        Label("Go", systemImage: "arrow.right.circle")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(store.theme.accent)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text(ref.label)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(store.theme.ink)

                            Text(ref.detail)
                                .font(.caption2)
                                .foregroundStyle(store.theme.inkMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(store.theme.paper.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border.opacity(0.7), lineWidth: 1))
                    }
                }
            }
            .padding(12)
            .padding(.bottom, 54)
        }
    }

    private var highlightsSidebarContent: some View {
        let filtered = bible.sortedHighlights.filter { item in
            highlightColorFilter == nil || item.color == highlightColorFilter
        }

        return VStack(alignment: .leading, spacing: 0) {
            // Color filter bar
            HStack(spacing: 6) {
                Button {
                    highlightColorFilter = nil
                } label: {
                    Text("All")
                        .font(.system(size: 10, weight: highlightColorFilter == nil ? .bold : .medium))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(highlightColorFilter == nil ? store.theme.accent.opacity(0.2) : Color.clear)
                        .foregroundStyle(highlightColorFilter == nil ? store.theme.accent : store.theme.inkMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                ForEach(BibleHighlightColor.allCases) { color in
                    let active = highlightColorFilter == color
                    Button {
                        highlightColorFilter = active ? nil : color
                    } label: {
                        Circle()
                            .fill(color.swatchColor)
                            .frame(width: 14, height: 14)
                            .overlay(
                                Circle()
                                    .stroke(active ? store.theme.ink : Color.black.opacity(0.18), lineWidth: active ? 2 : 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(color.displayName)
                }

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Rectangle().fill(store.theme.border.opacity(0.6)).frame(height: 1)

            ScrollView {
                if filtered.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "highlighter")
                            .font(.title3)
                            .foregroundStyle(store.theme.inkMuted.opacity(0.7))
                        Text(bible.highlights.isEmpty
                             ? "No highlighted verses yet.\nClick any verse to highlight it."
                             : "No highlights in this color.")
                            .font(.caption)
                            .foregroundStyle(store.theme.inkMuted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 36)
                    .padding(.horizontal, 16)
                } else {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(filtered) { item in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(item.color.swatchColor)
                                        .frame(width: 9, height: 9)

                                    Button {
                                        cancelActiveTurn()
                                        bible.navigate(book: item.bookNumber, chapter: item.chapter, verse: item.verse)
                                    } label: {
                                        Text(item.referenceTitle)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(store.theme.ink)
                                    }
                                    .buttonStyle(.plain)

                                    Text(item.translation)
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundStyle(store.theme.inkMuted)

                                    Spacer()

                                    Button {
                                        bible.removeHighlight(id: item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 10))
                                            .foregroundStyle(store.theme.inkMuted)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Remove Highlight")
                                }

                                Text(item.versePreview)
                                    .font(.caption2)
                                    .foregroundStyle(store.theme.inkMuted)
                                    .lineLimit(3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(item.color.fill(isDark: store.theme.isDark).opacity(0.55))
                            .background(store.theme.paper.opacity(0.7))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border.opacity(0.65), lineWidth: 1))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                cancelActiveTurn()
                                bible.navigate(book: item.bookNumber, chapter: item.chapter, verse: item.verse)
                            }
                        }
                    }
                    .padding(12)
                    .padding(.bottom, 54)
                }
            }
        }
    }

    private var searchSidebarContent: some View {
        let parsedRef = BibleCanon.parseReference(searchQuery)
        let results = bible.searchResults
        let cachedCount = bible.cachedChapterCount(for: bible.primaryTranslation)
        let offlineReady = bible.isTranslationOfflineReady(bible.primaryTranslation)

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(store.theme.inkMuted)
                TextField("Jump (e.g. Rom 8:28) or search…", text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(.caption)
                    .onSubmit {
                        if let ref = parsedRef {
                            cancelActiveTurn()
                            bible.navigate(book: ref.book, chapter: ref.chapter, verse: ref.verse)
                        }
                    }
                if bible.isSearching {
                    ProgressView()
                        .controlSize(.mini)
                        .scaleEffect(0.7)
                } else if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(store.theme.paper)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 6)

            // Offline Cache Status Strip
            HStack(spacing: 6) {
                if offlineReady {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(hex: "#2E7D47"))
                    Text("Offline Ready · All \(BibleCanon.totalChapters.formatted()) \(bible.primaryTranslation.displayName) chapters")
                        .font(.system(size: 9.5))
                        .foregroundStyle(store.theme.inkMuted)
                } else {
                    Text("\(cachedCount.formatted()) / \(BibleCanon.totalChapters.formatted()) \(bible.primaryTranslation.displayName) cached")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(store.theme.inkMuted)
                    Spacer()
                    Button {
                        showOfflinePopover = true
                    } label: {
                        Text(bible.downloadingTranslation == bible.primaryTranslation ? "Downloading…" : "Download All")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(store.theme.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if let ref = parsedRef {
                        let bookName = BibleCanon.book(number: ref.book).name
                        let label = ref.verse.map { "\(bookName) \(ref.chapter):\($0)" } ?? "\(bookName) \(ref.chapter)"
                        Button {
                            cancelActiveTurn()
                            bible.navigate(book: ref.book, chapter: ref.chapter, verse: ref.verse)
                        } label: {
                            HStack {
                                Label("Jump to \(label)", systemImage: "arrow.right.circle.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(store.theme.accent)
                                Spacer()
                            }
                            .padding(10)
                            .background(store.theme.accent.opacity(0.14))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }

                    if searchQuery.trimmingCharacters(in: .whitespaces).count < 2 {
                        Text("Type a passage reference (like “John 3:16” or “Ps 23”) to jump immediately, or type words to search the current chapter and cached offline chapters.")
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                            .padding(.top, 4)
                    } else if results.isEmpty && !bible.isSearching && parsedRef == nil {
                        Text("No matches in cached \(bible.primaryTranslation.displayName) chapters.")
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                            .padding(.top, 4)
                    } else {
                        ForEach(results) { res in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(res.referenceTitle)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(store.theme.accent)
                                Text(res.text)
                                    .font(.caption2)
                                    .foregroundStyle(store.theme.ink)
                                    .lineLimit(3)
                            }
                            .padding(9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(store.theme.paper.opacity(0.75))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border.opacity(0.65), lineWidth: 1))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                cancelActiveTurn()
                                bible.navigate(book: res.bookNumber, chapter: res.chapter, verse: res.verse)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 54)
            }
        }
    }

    // MARK: - Shared Verses Renderer (Single/Double Column × Verse-by-Verse/Paragraph + Red-Letter + Highlighting + Margin Notes)

    private func styledVerseText(
        book: Int,
        chapter: Int,
        verse: Int,
        text: String,
        inkColor: Color,
        isDarkSurface: Bool,
        font: Font
    ) -> Text {
        guard isRedLetterEnabled else {
            return Text(text).font(font).foregroundColor(inkColor)
        }
        let segments = BibleRedLetter.segments(book: book, chapter: chapter, verse: verse, text: text)
        let crimson = BibleRedLetter.crimsonColor(isDark: isDarkSurface)
        var combined = Text("")
        for seg in segments {
            combined = combined + Text(seg.text)
                .font(font)
                .foregroundColor(seg.isRedLetter ? crimson : inkColor)
        }
        return combined
    }

    @ViewBuilder
    private func renderVersesBlock(
        verses: [BibleVerse],
        bookNumber: Int,
        chapterNumber: Int,
        inkColor: Color,
        verseNumColor: Color,
        fontSize: Double,
        columnLayout: BibleColumnLayout,
        textFormat: BibleTextFormat,
        isDarkSurface: Bool,
        showColumnRule: Bool,
        interactive: Bool
    ) -> some View {
        if columnLayout == .double {
            let mid = (verses.count + 1) / 2
            let leftCol = Array(verses.prefix(mid))
            let rightCol = Array(verses.dropFirst(mid))
            HStack(alignment: .top, spacing: showColumnRule ? 12 : 18) {
                renderColumn(
                    leftCol,
                    bookNumber: bookNumber,
                    chapterNumber: chapterNumber,
                    inkColor: inkColor,
                    verseNumColor: verseNumColor,
                    fontSize: fontSize,
                    textFormat: textFormat,
                    isDarkSurface: isDarkSurface,
                    interactive: interactive
                )
                .frame(maxWidth: .infinity, alignment: .leading)

                if showColumnRule && !rightCol.isEmpty {
                    Rectangle()
                        .fill(Color(hex: "#D5C5A8").opacity(0.7))
                        .frame(width: 0.7)
                        .padding(.vertical, 2)
                }

                renderColumn(
                    rightCol,
                    bookNumber: bookNumber,
                    chapterNumber: chapterNumber,
                    inkColor: inkColor,
                    verseNumColor: verseNumColor,
                    fontSize: fontSize,
                    textFormat: textFormat,
                    isDarkSurface: isDarkSurface,
                    interactive: interactive
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            renderColumn(
                verses,
                bookNumber: bookNumber,
                chapterNumber: chapterNumber,
                inkColor: inkColor,
                verseNumColor: verseNumColor,
                fontSize: fontSize,
                textFormat: textFormat,
                isDarkSurface: isDarkSurface,
                interactive: interactive
            )
        }
    }

    @ViewBuilder
    private func renderColumn(
        _ verses: [BibleVerse],
        bookNumber: Int,
        chapterNumber: Int,
        inkColor: Color,
        verseNumColor: Color,
        fontSize: Double,
        textFormat: BibleTextFormat,
        isDarkSurface: Bool,
        interactive: Bool
    ) -> some View {
        if textFormat == .verseByVerse {
            VStack(alignment: .leading, spacing: fontSize * 0.36) {
                ForEach(verses) { v in
                    let hl = bible.highlight(book: bookNumber, chapter: chapterNumber, verse: v.number)
                    let marginNote = bible.verseNote(book: bookNumber, chapter: chapterNumber, verse: v.number)
                    let isFocused = bible.focusedVerseNumber == v.number
                    let bodyFont = store.font.swiftUIFont(size: fontSize)

                    let verseLabel = HStack(alignment: .top, spacing: 4) {
                        (
                            Text("\(v.number) ")
                                .font(.system(size: max(10, fontSize - 4.5), weight: .bold, design: .serif))
                                .foregroundColor(verseNumColor)
                            + styledVerseText(
                                book: bookNumber,
                                chapter: chapterNumber,
                                verse: v.number,
                                text: v.text,
                                inkColor: inkColor,
                                isDarkSurface: isDarkSurface,
                                font: bodyFont
                            )
                        )
                        .lineSpacing(fontSize * 0.34)
                        .frame(maxWidth: .infinity, alignment: .leading)

                        if let marginNote {
                            Image(systemName: "note.text")
                                .font(.system(size: 9.5))
                                .foregroundStyle(verseNumColor.opacity(0.75))
                                .padding(.top, 3)
                                .help("Margin Note: \(marginNote.noteText)")
                        }
                    }
                    .padding(.horizontal, hl != nil || isFocused ? 5 : 2)
                    .padding(.vertical, hl != nil || isFocused ? 2.5 : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(hl?.color.fill(isDark: isDarkSurface) ?? (isFocused ? verseNumColor.opacity(0.09) : Color.clear))
                    )
                    .overlay(alignment: .leading) {
                        if let hl {
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(hl.color.accentEdge)
                                .frame(width: 2.5)
                                .padding(.vertical, 2)
                        }
                    }

                    if interactive {
                        verseLabel
                            .contentShape(Rectangle())
                            .onTapGesture {
                                popoverVerseNumber = (popoverVerseNumber == v.number) ? nil : v.number
                            }
                            .popover(isPresented: Binding(
                                get: { popoverVerseNumber == v.number },
                                set: { if !$0 && popoverVerseNumber == v.number { popoverVerseNumber = nil } }
                            )) {
                                verseHighlightPopoverContent(verse: v)
                            }
                            .contextMenu {
                                verseContextMenu(verse: v)
                            }
                    } else {
                        verseLabel
                    }
                }
            }
        } else {
            // Paragraph layout with inline AttributedString highlights, Red-Letter crimson & clickable verse links
            let attr = buildParagraphAttributedString(
                verses: verses,
                bookNumber: bookNumber,
                chapterNumber: chapterNumber,
                inkColor: inkColor,
                verseNumColor: verseNumColor,
                fontSize: fontSize,
                isDarkSurface: isDarkSurface,
                interactive: interactive
            )
            Text(attr)
                .lineSpacing(fontSize * 0.42)
                .tint(inkColor)
                .contextMenu {
                    if interactive, let first = verses.first {
                        Menu("Verse Actions in Paragraph") {
                            ForEach(verses) { v in
                                Menu("Verse \(v.number)") {
                                    verseContextMenu(verse: v)
                                }
                            }
                        }
                        Button("Copy Verse \(first.number)") {
                            copyVerseToPasteboard(first)
                        }
                    }
                }
        }
    }

    private func buildParagraphAttributedString(
        verses: [BibleVerse],
        bookNumber: Int,
        chapterNumber: Int,
        inkColor: Color,
        verseNumColor: Color,
        fontSize: Double,
        isDarkSurface: Bool,
        interactive: Bool
    ) -> AttributedString {
        var result = AttributedString()
        let numFont = Font.system(size: max(9.5, fontSize - 5), weight: .bold, design: .serif)
        let bodyFont = store.font.swiftUIFont(size: fontSize)
        let crimson = BibleRedLetter.crimsonColor(isDark: isDarkSurface)

        for (idx, v) in verses.enumerated() {
            let hl = bible.highlight(book: bookNumber, chapter: chapterNumber, verse: v.number)
            let hasNote = bible.verseNote(book: bookNumber, chapter: chapterNumber, verse: v.number) != nil
            let linkURL = interactive ? URL(string: "seeker-verse://\(bookNumber)/\(chapterNumber)/\(v.number)") : nil

            if idx > 0 {
                result.append(AttributedString(" "))
            }

            var numPart = AttributedString("\(v.number)\(hasNote ? "·" : "")\u{00A0}")
            numPart.font = numFont
            numPart.foregroundColor = verseNumColor
            numPart.baselineOffset = 3
            if let hl {
                numPart.backgroundColor = hl.color.fill(isDark: isDarkSurface)
            }
            if let linkURL {
                numPart.link = linkURL
            }
            result.append(numPart)

            let segments: [(text: String, isRedLetter: Bool)] = isRedLetterEnabled
                ? BibleRedLetter.segments(book: bookNumber, chapter: chapterNumber, verse: v.number, text: v.text)
                : [(v.text, false)]

            for seg in segments {
                var bodyPart = AttributedString(seg.text)
                bodyPart.font = bodyFont
                bodyPart.foregroundColor = seg.isRedLetter ? crimson : inkColor
                if let hl {
                    bodyPart.backgroundColor = hl.color.fill(isDark: isDarkSurface)
                }
                if let linkURL {
                    bodyPart.link = linkURL
                }
                result.append(bodyPart)
            }
        }
        return result
    }

    // MARK: - Highlight & Margin Note Popover + Context Menu

    private func verseHighlightPopoverContent(verse: BibleVerse) -> some View {
        let existing = bible.highlightForCurrentChapter(verse: verse.number)
        let existingNote = bible.verseNoteForCurrentChapter(verse: verse.number)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(bible.currentBook.name) \(bible.selectedChapter):\(verse.number)")
                    .font(.caption.weight(.bold))
                Spacer()
                Text(bible.primaryTranslation.displayName)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            // Highlight Swatches
            HStack(spacing: 10) {
                ForEach(BibleHighlightColor.allCases) { color in
                    let isSelected = existing?.color == color
                    Button {
                        if isSelected {
                            bible.removeHighlight(book: bible.selectedBookNumber, chapter: bible.selectedChapter, verse: verse.number)
                        } else {
                            bible.setHighlight(
                                book: bible.selectedBookNumber,
                                chapter: bible.selectedChapter,
                                verse: verse.number,
                                text: verse.text,
                                color: color
                            )
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(color.swatchColor)
                                .frame(width: 24, height: 24)
                                .overlay(Circle().stroke(Color.black.opacity(0.2), lineWidth: 1))
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(Color.black.opacity(0.75))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .help(color.displayName)
                }
            }

            Divider()

            // Personal Margin Note Editor
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Margin Note", systemImage: "note.text")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if existingNote != nil {
                        Button(role: .destructive) {
                            bible.removeVerseNote(book: bible.selectedBookNumber, chapter: bible.selectedChapter, verse: verse.number)
                            draftNoteText = ""
                        } label: {
                            Text("Clear Note")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .buttonStyle(.plain)
                    }
                }

                ZStack(alignment: .topLeading) {
                    TextEditor(text: $draftNoteText)
                        .font(.caption)
                        .scrollContentBackground(.hidden)
                        .padding(5)
                        .frame(height: 68)
                        .background(Color.primary.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.14), lineWidth: 1))

                    if draftNoteText.isEmpty {
                        Text("Write a reflection or cross-reference…")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        copyVerseToPasteboard(verse)
                        popoverVerseNumber = nil
                        paragraphHighlightVerse = nil
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                            .font(.caption2.weight(.medium))
                    }
                    .buttonStyle(.plain)

                    if existing != nil {
                        Button(role: .destructive) {
                            bible.removeHighlight(book: bible.selectedBookNumber, chapter: bible.selectedChapter, verse: verse.number)
                        } label: {
                            Text("Un-highlight")
                                .font(.caption2.weight(.medium))
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Button {
                        bible.setVerseNote(
                            book: bible.selectedBookNumber,
                            chapter: bible.selectedChapter,
                            verse: verse.number,
                            verseText: verse.text,
                            noteText: draftNoteText
                        )
                        popoverVerseNumber = nil
                        paragraphHighlightVerse = nil
                    } label: {
                        Text("Save Note")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
        }
        .padding(12)
        .frame(width: 264)
        .id("\(bible.selectedBookNumber)-\(bible.selectedChapter)-\(verse.number)")
        .onAppear {
            draftNoteText = bible.verseNoteForCurrentChapter(verse: verse.number)?.noteText ?? ""
        }
    }

    @ViewBuilder
    private func verseContextMenu(verse: BibleVerse) -> some View {
        let existing = bible.highlightForCurrentChapter(verse: verse.number)
        let existingNote = bible.verseNoteForCurrentChapter(verse: verse.number)

        Button(existingNote == nil ? "Add Margin Note…" : "Edit Margin Note…") {
            if bible.textFormat == .paragraph && !bible.isSplitView {
                paragraphHighlightVerse = verse
            } else {
                popoverVerseNumber = verse.number
            }
        }

        if existingNote != nil {
            Button("Remove Margin Note") {
                bible.removeVerseNote(book: bible.selectedBookNumber, chapter: bible.selectedChapter, verse: verse.number)
            }
        }

        Divider()

        ForEach(BibleHighlightColor.allCases) { color in
            Button {
                bible.setHighlight(
                    book: bible.selectedBookNumber,
                    chapter: bible.selectedChapter,
                    verse: verse.number,
                    text: verse.text,
                    color: color
                )
            } label: {
                if existing?.color == color {
                    Label("Highlight: \(color.displayName)", systemImage: "checkmark")
                } else {
                    Text("Highlight: \(color.displayName)")
                }
            }
        }

        if existing != nil {
            Button("Remove Highlight") {
                bible.removeHighlight(book: bible.selectedBookNumber, chapter: bible.selectedChapter, verse: verse.number)
            }
        }

        Divider()

        Button("Copy \(bible.currentBook.name) \(bible.selectedChapter):\(verse.number)") {
            copyVerseToPasteboard(verse)
        }

        Menu("Place Ribbon Here") {
            ForEach(0..<3, id: \.self) { idx in
                Button("Ribbon \(idx + 1) (currently \(bible.ribbons[idx].referenceTitle))") {
                    bible.setRibbon(idx, book: bible.selectedBookNumber, chapter: bible.selectedChapter)
                }
            }
        }
    }

    private func exportBibleStudyToSeekerNote(currentChapterOnly: Bool) {
        let (suggestedTitle, content) = bible.buildStudyMarkdown(currentChapterOnly: currentChapterOnly)
        let forbidden = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let sanitized = suggestedTitle
            .components(separatedBy: forbidden)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let baseName = sanitized.isEmpty ? "Bible Study Notes" : sanitized

        store.flushPendingNoteSaveIfNeeded(silent: true)

        var target = store.notesDirectoryURL.appendingPathComponent("\(baseName).md")
        var counter = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = store.notesDirectoryURL.appendingPathComponent("\(baseName) \(counter).md")
            counter += 1
        }

        do {
            try FileManager.default.createDirectory(at: store.notesDirectoryURL, withIntermediateDirectories: true)
            try content.write(to: target, atomically: true, encoding: .utf8)
            store.activeNoteURL = target
            store.editorText = content
            store.hasUnsavedChanges = false
            store.loadNotesList()
            store.mode = .editor
            store.editorFocusTrigger += 1
            store.flashStatus("Exported Bible study notes to \(target.lastPathComponent)")
        } catch {
            store.flashStatus("Export failed: \(error.localizedDescription)")
        }
    }

    private func copyVerseToPasteboard(_ verse: BibleVerse) {
        let formatted = "\(bible.currentBook.name) \(bible.selectedChapter):\(verse.number) (\(bible.primaryTranslation.displayName)) — \(verse.text)"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(formatted, forType: .string)
    }

    private var chapterNavFooter: some View {
        HStack {
            Button { bible.previousChapter() } label: {
                Label("Previous Chapter", systemImage: "chevron.left")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(store.theme.surface)
                    .foregroundStyle(store.theme.ink)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!bible.canGoPreviousChapter)
            .opacity(bible.canGoPreviousChapter ? 1.0 : 0.45)

            Spacer()

            Text("\(bible.currentBook.name) \(bible.selectedChapter) / \(bible.currentBook.chapters)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(store.theme.inkMuted)

            Spacer()

            Button { bible.nextChapter() } label: {
                HStack(spacing: 4) {
                    Text("Next Chapter")
                    Image(systemName: "chevron.right")
                }
                .font(.caption.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(store.theme.surface)
                .foregroundStyle(store.theme.ink)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!bible.canGoNextChapter)
            .opacity(bible.canGoNextChapter ? 1.0 : 0.45)
        }
    }

    // MARK: - Dynamic Viewport-Aware Pagination & Page Turning

    private func computePages(verses: [BibleVerse], spreadW: CGFloat, spreadH: CGFloat) -> [[BibleVerse]] {
        guard !verses.isEmpty else { return [[]] }
        let fontSize = max(13.5, store.fontSize - 3.0)
        let pageW = max(200, (spreadW - 18) / 2 - 50)
        let usableH = max(200, spreadH - 74)

        let avgCharW = fontSize * 0.49
        let lineH = fontSize * 1.56
        let charsPerLine = max(22, Double(pageW) / avgCharW)
        let linesPerPage = max(12, Double(usableH) / lineH)

        let columnFactor = bible.columnLayout == .double ? 0.92 : 1.0
        let formatFactor = bible.textFormat == .paragraph ? 1.16 : 0.90
        let maxChars = max(420, Int(charsPerLine * linesPerPage * columnFactor * formatFactor))

        var pages: [[BibleVerse]] = []
        var current: [BibleVerse] = []
        var chars = 0
        let verseOverhead = bible.textFormat == .verseByVerse ? Int(charsPerLine * 0.48) : 6

        for v in verses {
            let firstPagePenalty = pages.isEmpty && current.isEmpty ? Int(charsPerLine * 2.2) : 0
            let cost = v.text.count + verseOverhead + firstPagePenalty
            if !current.isEmpty && chars + cost > maxChars {
                pages.append(current)
                current = []
                chars = 0
            }
            current.append(v)
            chars += cost
        }
        if !current.isEmpty { pages.append(current) }
        return pages
    }

    private func reconcileSpreadPosition(
        for verses: [BibleVerse],
        spreadW: CGFloat? = nil,
        spreadH: CGFloat? = nil
    ) {
        let w = spreadW ?? lastSpreadSize.width
        let h = spreadH ?? lastSpreadSize.height
        let pages = computePages(verses: verses, spreadW: w, spreadH: h)
        let maxLeftIdx = max(0, ((pages.count - 1) / 2) * 2)

        if bible.pendingJumpToLastSpread && !verses.isEmpty {
            bible.spreadPageIndex = maxLeftIdx
            bible.pendingJumpToLastSpread = false
            return
        }

        if let targetVerse = bible.focusedVerseNumber, !verses.isEmpty {
            if let pageIdx = pages.firstIndex(where: { page in page.contains(where: { $0.number == targetVerse }) }) {
                bible.spreadPageIndex = (pageIdx / 2) * 2
            }
            return
        }

        if bible.spreadPageIndex > maxLeftIdx {
            bible.spreadPageIndex = maxLeftIdx
        }
    }

    private func cancelActiveTurn() {
        turnCleanupTask?.cancel()
        turnCleanupTask = nil
        activeTurn = nil
        turnProgress = 0
    }

    private func turnBiblePage(forward: Bool, spreadW: CGFloat, spreadH: CGFloat) {
        popoverVerseNumber = nil
        paragraphHighlightVerse = nil

        // If a page turn is currently mid-flight, finish it cleanly before starting the next turn
        if activeTurn != nil {
            cancelActiveTurn()
        }

        let pages = computePages(verses: bible.primaryVerses, spreadW: spreadW, spreadH: spreadH)
        let maxLeftIdx = max(0, ((pages.count - 1) / 2) * 2)
        let currentLeftIdx = min((bible.spreadPageIndex / 2) * 2, maxLeftIdx)
        let currentRightIdx = currentLeftIdx + 1

        if forward {
            if currentLeftIdx + 2 < pages.count {
                let nextLeftIdx = currentLeftIdx + 2
                let nextRightIdx = nextLeftIdx + 1
                if store.typewriterSoundEnabled {
                    TypewriterSoundEngine.shared.playPageTurn(profile: .heirloomBible, volume: store.typewriterVolume, forward: true)
                }
                startTurnAnimation(
                    forward: true,
                    oldLeft: pages.indices.contains(currentLeftIdx) ? pages[currentLeftIdx] : [],
                    oldRight: pages.indices.contains(currentRightIdx) ? pages[currentRightIdx] : [],
                    oldLeftNum: currentLeftIdx + 1,
                    oldRightNum: currentRightIdx + 1,
                    oldLeftFirst: currentLeftIdx == 0,
                    newLeft: pages.indices.contains(nextLeftIdx) ? pages[nextLeftIdx] : [],
                    newRight: pages.indices.contains(nextRightIdx) ? pages[nextRightIdx] : [],
                    newLeftNum: nextLeftIdx + 1,
                    newRightNum: nextRightIdx + 1,
                    newLeftFirst: false
                )
                bible.spreadPageIndex = nextLeftIdx
            } else if bible.canGoNextChapter {
                if store.typewriterSoundEnabled {
                    TypewriterSoundEngine.shared.playPageTurn(profile: .heirloomBible, volume: store.typewriterVolume, forward: true)
                }
                bible.nextChapter()
            }
        } else {
            if currentLeftIdx - 2 >= 0 {
                let prevLeftIdx = currentLeftIdx - 2
                let prevRightIdx = prevLeftIdx + 1
                if store.typewriterSoundEnabled {
                    TypewriterSoundEngine.shared.playPageTurn(profile: .heirloomBible, volume: store.typewriterVolume, forward: false)
                }
                startTurnAnimation(
                    forward: false,
                    oldLeft: pages.indices.contains(currentLeftIdx) ? pages[currentLeftIdx] : [],
                    oldRight: pages.indices.contains(currentRightIdx) ? pages[currentRightIdx] : [],
                    oldLeftNum: currentLeftIdx + 1,
                    oldRightNum: currentRightIdx + 1,
                    oldLeftFirst: currentLeftIdx == 0,
                    newLeft: pages.indices.contains(prevLeftIdx) ? pages[prevLeftIdx] : [],
                    newRight: pages.indices.contains(prevRightIdx) ? pages[prevRightIdx] : [],
                    newLeftNum: prevLeftIdx + 1,
                    newRightNum: prevRightIdx + 1,
                    newLeftFirst: prevLeftIdx == 0
                )
                bible.spreadPageIndex = prevLeftIdx
            } else if bible.canGoPreviousChapter {
                if store.typewriterSoundEnabled {
                    TypewriterSoundEngine.shared.playPageTurn(profile: .heirloomBible, volume: store.typewriterVolume, forward: false)
                }
                bible.previousChapter(openAtLastSpread: true)
            }
        }
    }

    private func startTurnAnimation(
        forward: Bool,
        oldLeft: [BibleVerse],
        oldRight: [BibleVerse],
        oldLeftNum: Int,
        oldRightNum: Int,
        oldLeftFirst: Bool,
        newLeft: [BibleVerse],
        newRight: [BibleVerse],
        newLeftNum: Int,
        newRightNum: Int,
        newLeftFirst: Bool
    ) {
        let bookName = bible.currentBook.name
        let ch = bible.selectedChapter

        activeTurn = ActivePageTurn(
            forward: forward,
            oldLeftVerses: oldLeft,
            oldRightVerses: oldRight,
            oldLeftPageNum: oldLeftNum,
            oldRightPageNum: oldRightNum,
            oldLeftIsFirst: oldLeftFirst,
            oldBookName: bookName,
            oldChapter: ch,
            newLeftVerses: newLeft,
            newRightVerses: newRight,
            newLeftPageNum: newLeftNum,
            newRightPageNum: newRightNum,
            newLeftIsFirst: newLeftFirst,
            newBookName: bookName,
            newChapter: ch
        )
        turnProgress = 0

        withAnimation(.easeInOut(duration: 0.32)) {
            turnProgress = 1.0
        }

        turnCleanupTask?.cancel()
        turnCleanupTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard !Task.isCancelled else { return }
            activeTurn = nil
            turnProgress = 0
        }
    }

    // MARK: - Keyboard Navigation

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard store.mode == .bible, !store.showSettings else { return event }
            if let responder = NSApp.keyWindow?.firstResponder, responder is NSTextView {
                return event
            }
            switch event.keyCode {
            case 124, 121: // Right Arrow / Page Down
                if bible.isVirtualBible && !bible.isSplitView {
                    turnBiblePage(forward: true, spreadW: lastSpreadSize.width, spreadH: lastSpreadSize.height)
                } else {
                    bible.nextChapter()
                }
                return nil
            case 123, 116: // Left Arrow / Page Up
                if bible.isVirtualBible && !bible.isSplitView {
                    turnBiblePage(forward: false, spreadW: lastSpreadSize.width, spreadH: lastSpreadSize.height)
                } else {
                    bible.previousChapter()
                }
                return nil
            default:
                return event
            }
        }
    }

    private func removeKeyMonitor() {
        if let m = keyMonitor {
            NSEvent.removeMonitor(m)
            keyMonitor = nil
        }
    }
}

// MARK: - Active Page Turn Snapshot

private struct ActivePageTurn {
    let forward: Bool
    let oldLeftVerses: [BibleVerse]
    let oldRightVerses: [BibleVerse]
    let oldLeftPageNum: Int
    let oldRightPageNum: Int
    let oldLeftIsFirst: Bool
    let oldBookName: String
    let oldChapter: Int
    let newLeftVerses: [BibleVerse]
    let newRightVerses: [BibleVerse]
    let newLeftPageNum: Int
    let newRightPageNum: Int
    let newLeftIsFirst: Bool
    let newBookName: String
    let newChapter: Int
}

// MARK: - Heirloom Goatskin Leather Cover (Grain, Yapp Overhang, Perimeter Stitching, Gilt Line)

private struct HeirloomLeatherCoverView: View {
    let binding: HeirloomBinding
    let yappStyle: LeatherYappStyle
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let radius = yappStyle.cornerRadius

        ZStack {
            // Base goatskin leather gradient
            RoundedRectangle(cornerRadius: radius)
                .fill(LinearGradient(
                    colors: binding.leatherColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            // Subtle goatskin pebbling & natural leather sheen
            Canvas { context, size in
                var seed: UInt64 = 0x5C40_01E2
                func nextRand() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    return CGFloat((seed >> 33) & 0xFFFF) / 65535.0
                }
                let count = 1400
                for _ in 0..<count {
                    let x = nextRand() * size.width
                    let y = nextRand() * size.height
                    let r = 0.6 + nextRand() * 1.15
                    let light = nextRand() > 0.5
                    let rect = CGRect(x: x, y: y, width: r, height: r)
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .color(light ? Color.white.opacity(0.032) : Color.black.opacity(0.065))
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .allowsHitTesting(false)

            // Soft bevel highlight on top-left & shadow on bottom-right
            RoundedRectangle(cornerRadius: radius)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.16), Color.clear, Color.black.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )

            // Perimeter stitching (goatskin leather stitching)
            if yappStyle != .none {
                RoundedRectangle(cornerRadius: max(4, radius - 3))
                    .stroke(
                        binding.stitchColor.opacity(0.85),
                        style: StrokeStyle(lineWidth: 0.9, dash: [3.2, 2.4])
                    )
                    .padding(4.5)
            }

            // Inner leather paste-down / liner step
            if yappStyle != .none {
                RoundedRectangle(cornerRadius: max(4, radius - 6))
                    .fill(binding.linerColor.opacity(0.55))
                    .padding(yappStyle == .full ? 11 : 7)
            }

            // Gold-tooled gilt line around perimeter
            RoundedRectangle(cornerRadius: max(4, radius - 5))
                .stroke(binding.goldFoil.opacity(yappStyle == .none ? 0.45 : 0.62), lineWidth: 1.0)
                .padding(yappStyle == .full ? 9.5 : (yappStyle == .half ? 7 : 3))

            // Subtle blind-stamped corner pleats for Full Yapp
            if yappStyle.showCornerPleats {
                FullYappCornerPleats(color: Color.black.opacity(0.28), highlight: Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: radius))
                    .allowsHitTesting(false)
            }
        }
        .frame(width: width, height: height)
        .shadow(color: Color.black.opacity(0.68), radius: yappStyle.shadowRadius, y: yappStyle.shadowY)
    }
}

private struct FullYappCornerPleats: View {
    let color: Color
    let highlight: Color

    var body: some View {
        Canvas { context, size in
            let pleatLen: CGFloat = 18
            let corners: [(CGPoint, CGPoint, CGPoint)] = [
                (CGPoint(x: 4, y: 12), CGPoint(x: 12, y: 4), CGPoint(x: pleatLen, y: pleatLen)),
                (CGPoint(x: size.width - 4, y: 12), CGPoint(x: size.width - 12, y: 4), CGPoint(x: size.width - pleatLen, y: pleatLen)),
                (CGPoint(x: 4, y: size.height - 12), CGPoint(x: 12, y: size.height - 4), CGPoint(x: pleatLen, y: size.height - pleatLen)),
                (CGPoint(x: size.width - 4, y: size.height - 12), CGPoint(x: size.width - 12, y: size.height - 4), CGPoint(x: size.width - pleatLen, y: size.height - pleatLen))
            ]
            for (p1, p2, inner) in corners {
                var s1 = Path()
                s1.move(to: p1)
                s1.addLine(to: inner)
                context.stroke(s1, with: .color(color), lineWidth: 1.2)

                var s2 = Path()
                s2.move(to: p2)
                s2.addLine(to: inner)
                context.stroke(s2, with: .color(highlight), lineWidth: 0.9)
            }
        }
    }
}

// MARK: - Wide Red-Under-Gold Art-Gilt Fanned Page Edges

private struct ArtGiltPageEdgeView: View {
    let isLeft: Bool
    let width: CGFloat
    let height: CGFloat
    let goldFoil: Color

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)

            // 1. Rich crimson-red undercoat (classic red-under-gold art-gilt dye)
            let baseGradient = Gradient(colors: isLeft
                ? [Color(hex: "#7C151B"), Color(hex: "#B0282C"), Color(hex: "#C73934"), Color(hex: "#E6C26E")]
                : [Color(hex: "#E6C26E"), Color(hex: "#C73934"), Color(hex: "#B0282C"), Color(hex: "#7C151B")]
            )
            context.fill(
                Path(rect),
                with: .linearGradient(
                    baseGradient,
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: size.width, y: 0)
                )
            )

            // 2. Burnished gold leaf sheen catching light vertically along the fanned edges
            let goldSheen = Gradient(stops: [
                .init(color: Color(hex: "#F6DC8C").opacity(0.62), location: 0.0),
                .init(color: Color(hex: "#C89836").opacity(0.45), location: 0.24),
                .init(color: Color(hex: "#FFE6A1").opacity(0.68), location: 0.48),
                .init(color: Color(hex: "#9E6E1E").opacity(0.42), location: 0.76),
                .init(color: Color(hex: "#ECC76E").opacity(0.58), location: 1.0)
            ])
            context.fill(
                Path(rect),
                with: .linearGradient(
                    goldSheen,
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )

            // 3. Individual fanned India-paper page striations
            let spacing: CGFloat = 1.85
            var x: CGFloat = 1.2
            var idx = 0
            while x < size.width - 0.8 {
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: size.height))
                let isHighlight = idx % 2 == 0
                context.stroke(
                    line,
                    with: .color(isHighlight ? Color(hex: "#FFF3D2").opacity(0.28) : Color(hex: "#5C0D12").opacity(0.32)),
                    lineWidth: 0.65
                )
                x += spacing
                idx += 1
            }

            // 4. Inner shadow right where the open top page meets the lower stack
            let innerShadow = Gradient(colors: isLeft
                ? [Color.clear, Color.black.opacity(0.22)]
                : [Color.black.opacity(0.22), Color.clear]
            )
            let shadowRect = CGRect(
                x: isLeft ? max(0, size.width - 4) : 0,
                y: 0,
                width: min(4, size.width),
                height: size.height
            )
            context.fill(
                Path(shadowRect),
                with: .linearGradient(
                    innerShadow,
                    startPoint: CGPoint(x: shadowRect.minX, y: 0),
                    endPoint: CGPoint(x: shadowRect.maxX, y: 0)
                )
            )
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Satin Bible Ribbon Shape

private struct RibbonMarkerShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - 6.5))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
