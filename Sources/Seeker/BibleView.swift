import SwiftUI
import AppKit

// MARK: - Bible Mode View (Virtual Schuyler Leather Bible + E-Reader Mode + Parallel Split + KJV References)

struct BibleView: View {
    @Bindable var store: SeekerStore
    @Bindable var bible: BibleStore
    @State private var keyMonitor: Any? = nil

    var body: some View {
        HStack(spacing: 0) {
            // Main Bible Surface
            ZStack {
                if bible.isSplitView {
                    // Parallel Split Mode: Clean E-Reader aesthetic, single-column verse-by-verse side-by-side
                    parallelSplitReader
                } else if bible.isVirtualBible {
                    // Default Virtual Schuyler Leather Bible with gilded edges, ribbons, and page turns
                    virtualSchuylerBible
                } else {
                    // Regular E-Ink Reader Look (Single or Double Column, Verse-by-Verse or Paragraph)
                    eInkBibleReader
                }

                // Floating Bible Top Bar (Book, Chapter, Version, Split, Virtual Toggle, References Toggle)
                VStack {
                    bibleToolbar
                        .padding(.top, 8)
                        .padding(.leading, 78)
                        .padding(.trailing, 54)
                    Spacer()
                }
            }

            // Optional KJV References & Footnotes Sidebar
            if bible.showReferencesSidebar {
                Rectangle()
                    .fill(store.theme.border)
                    .frame(width: 1)
                kjvReferencesSidebar
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .onAppear { installKeyMonitor() }
        .onDisappear { removeKeyMonitor() }
        .onChange(of: bible.primaryTranslation) { _, _ in bible.loadCurrentChapter() }
        .onChange(of: bible.secondaryTranslation) { _, _ in bible.loadCurrentChapter() }
        .onChange(of: bible.isSplitView) { _, _ in bible.loadCurrentChapter() }
    }

    // MARK: - Top Bible Control Bar

    private var bibleToolbar: some View {
        HStack(spacing: 8) {
            // Book Picker
            Menu {
                Section("Old Testament") {
                    ForEach(BibleCanon.books.filter { $0.testament == "OT" }) { b in
                        Button(b.name) { bible.navigate(book: b.number, chapter: 1) }
                    }
                }
                Section("New Testament") {
                    ForEach(BibleCanon.books.filter { $0.testament == "NT" }) { b in
                        Button(b.name) { bible.navigate(book: b.number, chapter: 1) }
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
                    Button("Chapter \(ch)") { bible.navigate(book: bible.selectedBookNumber, chapter: ch) }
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

            // Primary Translation Picker (1611 KJV / BSB / NLT)
            Menu {
                ForEach(BibleTranslation.allCases) { t in
                    Button {
                        bible.primaryTranslation = t
                    } label: {
                        if bible.primaryTranslation == t {
                            Label(t.fullName, systemImage: "checkmark")
                        } else {
                            Text(t.fullName)
                        }
                    }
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

            // Layout Controls (only when NOT in Split Mode, since Split Mode is always single-column verse-by-verse)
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

                // Schuyler Leather Binding Picker (when in Virtual Bible mode)
                if bible.isVirtualBible {
                    Menu {
                        ForEach(SchuylerBinding.allCases) { b in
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
                    } label: {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(bible.binding.leatherColors[0])
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(bible.binding.goldFoil, lineWidth: 1))
                            Text(bible.binding.rawValue)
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
                    .help("Choose Schuyler Leather Binding")
                }

                // Toggle Virtual Bible ON / OFF (Regular E-Reader Look)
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
                .help(bible.isVirtualBible ? "Switch to Regular E-Reader Look" : "Switch to Virtual Schuyler Bible")
            }

            // Parallel Split Toggle (Side-by-Side 2 Versions)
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

            // KJV References & Footnotes Sidebar Toggle
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    bible.showReferencesSidebar.toggle()
                }
            } label: {
                Image(systemName: "text.book.closed")
                    .font(.system(size: 12))
                    .frame(width: 28, height: 26)
                    .background(bible.showReferencesSidebar ? store.theme.accent : toolbarBg)
                    .foregroundStyle(bible.showReferencesSidebar ? store.theme.accentForeground : toolbarFg)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(bible.showReferencesSidebar ? store.theme.accent : toolbarBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Toggle KJV Cross-References & 1611 Footnotes")
        }
    }

    private var isDarkBackdrop: Bool { bible.isVirtualBible && !bible.isSplitView }
    private var toolbarBg: Color { isDarkBackdrop ? Color.black.opacity(0.45) : store.theme.surface }
    private var toolbarFg: Color { isDarkBackdrop ? Color(hex: "#F2E9D8") : store.theme.ink }
    private var toolbarBorder: Color { isDarkBackdrop ? Color.white.opacity(0.18) : store.theme.border }
    private var toolbarAccent: Color { isDarkBackdrop ? bible.binding.goldFoil : store.theme.accent }

    // MARK: - 1. Virtual Schuyler Leather Bible Spread

    private var virtualSchuylerBible: some View {
        ZStack {
            // Warm study desk backdrop
            Color(hex: "#1E1915").ignoresSafeArea()
            RadialGradient(
                colors: [Color(hex: "#382C22").opacity(0.42), Color.clear, Color.black.opacity(0.55)],
                center: .center,
                startRadius: 90,
                endRadius: 680
            )
            .ignoresSafeArea()

            VStack(spacing: 10) {
                Spacer(minLength: 46)

                // Open Schuyler Goatskin Bible with Yapp Leather Overhang & Art-Gilt Page Block
                GeometryReader { geo in
                    let spreadW = min(geo.size.width - 52, 980)
                    let spreadH = min(geo.size.height - 16, 620)
                    let pages = paginateVerses(bible.primaryVerses, maxCharsPerPage: bible.columnLayout == .double ? 1280 : 1080)
                    let safeIdx = min(bible.spreadPageIndex, max(0, pages.count - 1))
                    let leftIdx = (safeIdx / 2) * 2
                    let rightIdx = leftIdx + 1

                    ZStack {
                        // Goatskin Leather Cover with Yapp Overhang & Gold Perimeter Tooling
                        RoundedRectangle(cornerRadius: 12)
                            .fill(LinearGradient(
                                colors: bible.binding.leatherColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            .frame(width: spreadW + 26, height: spreadH + 22)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(bible.binding.goldFoil.opacity(0.55), lineWidth: 1.2)
                                    .padding(5)
                            )
                            .shadow(color: Color.black.opacity(0.65), radius: 24, y: 12)

                        // Red-Under-Gold Art-Gilt Page Block Edges
                        RoundedRectangle(cornerRadius: 5)
                            .fill(LinearGradient(
                                colors: [bible.binding.artGiltEdge, bible.binding.goldFoil.opacity(0.85), bible.binding.artGiltEdge],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .frame(width: spreadW + 10, height: spreadH + 8)

                        // Two-Page Bible Paper Spread
                        HStack(spacing: 0) {
                            bibleSpreadPage(
                                verses: pages.indices.contains(leftIdx) ? pages[leftIdx] : [],
                                isFirstPageOfChapter: leftIdx == 0,
                                isLeft: true,
                                pageNum: leftIdx + 1
                            )
                            .frame(width: spreadW / 2, height: spreadH)

                            // Center Gutter Spine Shadow
                            ZStack {
                                LinearGradient(
                                    colors: [Color.black.opacity(0.22), Color.black.opacity(0.06), Color.black.opacity(0.24)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            }
                            .frame(width: 14, height: spreadH)

                            bibleSpreadPage(
                                verses: pages.indices.contains(rightIdx) ? pages[rightIdx] : [],
                                isFirstPageOfChapter: false,
                                isLeft: false,
                                pageNum: rightIdx + 1
                            )
                            .frame(width: spreadW / 2 - 14, height: spreadH)
                        }
                        .background(Color(hex: "#FBF6EA"))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .id("\(bible.selectedBookNumber)-\(bible.selectedChapter)-\(leftIdx)-\(bible.pageTurnNonce)")
                        .transition(.opacity)

                        // Three Schuyler Satin Ribbon Markers hanging from the bottom center
                        HStack(spacing: 8) {
                            ForEach(Array(bible.binding.ribbonColors.enumerated()), id: \.offset) { idx, col in
                                RibbonMarkerShape()
                                    .fill(col)
                                    .frame(width: 9, height: CGFloat(38 + idx * 7))
                                    .shadow(color: Color.black.opacity(0.35), radius: 2, y: 2)
                            }
                        }
                        .offset(y: spreadH / 2 + 16)
                        .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                // Subtle Chapter / Spread Footer
                HStack(spacing: 14) {
                    Button {
                        turnBiblePage(forward: false)
                    } label: {
                        Label("Previous", systemImage: "chevron.left")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color(hex: "#E8DFCE"))
                    }
                    .buttonStyle(.plain)

                    Text("\(bible.currentBook.name) \(bible.selectedChapter)  ·  \(bible.primaryTranslation.displayName)  ·  Schuyler \(bible.binding.rawValue)")
                        .font(.system(size: 10.5, design: .serif))
                        .foregroundStyle(bible.binding.goldFoil.opacity(0.9))

                    Button {
                        turnBiblePage(forward: true)
                    } label: {
                        HStack(spacing: 4) {
                            Text("Next")
                            Image(systemName: "chevron.right")
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color(hex: "#E8DFCE"))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 52)
            }
        }
    }

    private func bibleSpreadPage(verses: [BibleVerse], isFirstPageOfChapter: Bool, isLeft: Bool, pageNum: Int) -> some View {
        ZStack {
            Color(hex: "#FBF6EA")

            // Subtle inner gutter shading
            HStack {
                if !isLeft {
                    LinearGradient(colors: [Color.black.opacity(0.10), Color.clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 24)
                }
                Spacer()
                if isLeft {
                    LinearGradient(colors: [Color.clear, Color.black.opacity(0.10)], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 24)
                }
            }
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 8) {
                // Schuyler Running Header
                HStack {
                    if isLeft {
                        Text("\(bible.currentBook.name.uppercased()) \(bible.selectedChapter)")
                            .font(.system(size: 9.5, weight: .semibold, design: .serif))
                            .tracking(1.4)
                            .foregroundStyle(Color(hex: "#7A2E2A"))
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
                            .foregroundStyle(Color(hex: "#7A2E2A"))
                    }
                }
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color(hex: "#D9CCB4")).frame(height: 0.7)
                }

                if bible.isLoading && verses.isEmpty {
                    Spacer()
                    HStack {
                        Spacer()
                        ProgressView().scaleEffect(0.75)
                        Text("Loading \(bible.currentBook.name) \(bible.selectedChapter)…")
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
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text("\(bible.selectedChapter)")
                                        .font(.system(size: 32, weight: .bold, design: .serif))
                                        .foregroundStyle(Color(hex: "#8A2424"))
                                    Text(bible.currentBook.name.uppercased())
                                        .font(.system(size: 12, weight: .semibold, design: .serif))
                                        .tracking(1.8)
                                        .foregroundStyle(Color(hex: "#3B3126"))
                                }
                                .padding(.bottom, 2)
                            }

                            renderVersesBlock(
                                verses: verses,
                                inkColor: Color(hex: "#1E1914"),
                                verseNumColor: Color(hex: "#8A2424"),
                                fontSize: max(13.5, store.fontSize - 3.5),
                                columnLayout: bible.columnLayout,
                                textFormat: bible.textFormat
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            turnBiblePage(forward: !isLeft)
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
                            inkColor: store.theme.ink,
                            verseNumColor: store.theme.accent,
                            fontSize: store.fontSize,
                            columnLayout: bible.columnLayout,
                            textFormat: bible.textFormat
                        )
                    }

                    chapterNavFooter
                        .padding(.top, 24)
                }
                .frame(maxWidth: bible.columnLayout == .double ? 920 : store.columnWidth, alignment: .leading)
                .padding(.horizontal, 48)
                .padding(.top, 64)
                .padding(.bottom, 76)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - 3. Parallel Split Mode (Regular E-Reader Look, Single-Column Verse-by-Verse Side-by-Side)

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

                // Aligned Verse-by-Verse Rows
                ScrollView {
                    let maxCount = max(bible.primaryVerses.count, bible.secondaryVerses.count)
                    let leftByNum = Dictionary(uniqueKeysWithValues: bible.primaryVerses.map { ($0.number, $0) })
                    let rightByNum = Dictionary(uniqueKeysWithValues: bible.secondaryVerses.map { ($0.number, $0) })
                    let allNumbers = Array(Set(bible.primaryVerses.map(\.number) + bible.secondaryVerses.map(\.number))).sorted()

                    VStack(spacing: 0) {
                        if maxCount == 0 {
                            Text(bible.isLoading ? "Loading parallel translations…" : (bible.loadNotice ?? "Select a chapter to compare."))
                                .font(.callout)
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(36)
                        } else {
                            ForEach(allNumbers, id: \.self) { num in
                                HStack(alignment: .top, spacing: 0) {
                                    // Left Translation Verse (Single Column, Verse-by-Verse)
                                    parallelVerseCell(number: num, text: leftByNum[num]?.text ?? "—")
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Rectangle()
                                        .fill(store.theme.border.opacity(0.55))
                                        .frame(width: 1)

                                    // Right Translation Verse (Single Column, Verse-by-Verse)
                                    parallelVerseCell(number: num, text: rightByNum[num]?.text ?? "—")
                                        .frame(maxWidth: .infinity, alignment: .leading)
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
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number)")
                .font(.system(size: max(11, store.fontSize - 6), weight: .bold, design: .monospaced))
                .foregroundStyle(store.theme.accent)
                .frame(width: 24, alignment: .trailing)
            Text(text)
                .font(store.font.swiftUIFont(size: max(15, store.fontSize - 1)))
                .foregroundStyle(store.theme.ink)
                .lineSpacing(store.fontSize * (store.lineSpacing - 1.1))
                .textSelection(.enabled)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
    }

    // MARK: - 4. KJV Cross-References & 1611 Footnotes Sidebar

    private var kjvReferencesSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 52)

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Label("KJV References & Notes", systemImage: "text.book.closed")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(store.theme.ink)
                    Spacer()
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

                Text("\(bible.currentBook.name) \(bible.selectedChapter) · 1611 KJV Study Margin")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(store.theme.inkMuted)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)

            Rectangle().fill(store.theme.border).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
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
                .padding(12)
                .padding(.bottom, 54)
            }
        }
        .frame(width: 280)
        .background(store.theme.sidebar)
    }

    // MARK: - Shared Verses Renderer (Single/Double Column × Verse-by-Verse/Paragraph)

    @ViewBuilder
    private func renderVersesBlock(
        verses: [BibleVerse],
        inkColor: Color,
        verseNumColor: Color,
        fontSize: Double,
        columnLayout: BibleColumnLayout,
        textFormat: BibleTextFormat
    ) -> some View {
        if columnLayout == .double {
            let mid = (verses.count + 1) / 2
            let leftCol = Array(verses.prefix(mid))
            let rightCol = Array(verses.dropFirst(mid))
            HStack(alignment: .top, spacing: 18) {
                renderColumn(leftCol, inkColor: inkColor, verseNumColor: verseNumColor, fontSize: fontSize, textFormat: textFormat)
                    .frame(maxWidth: .infinity, alignment: .leading)
                renderColumn(rightCol, inkColor: inkColor, verseNumColor: verseNumColor, fontSize: fontSize, textFormat: textFormat)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            renderColumn(verses, inkColor: inkColor, verseNumColor: verseNumColor, fontSize: fontSize, textFormat: textFormat)
        }
    }

    @ViewBuilder
    private func renderColumn(
        _ verses: [BibleVerse],
        inkColor: Color,
        verseNumColor: Color,
        fontSize: Double,
        textFormat: BibleTextFormat
    ) -> some View {
        if textFormat == .verseByVerse {
            VStack(alignment: .leading, spacing: fontSize * 0.42) {
                ForEach(verses) { v in
                    (
                        Text("\(v.number) ")
                            .font(.system(size: max(10, fontSize - 4.5), weight: .bold, design: .serif))
                            .foregroundColor(verseNumColor)
                        + Text(v.text)
                            .font(store.font.swiftUIFont(size: fontSize))
                            .foregroundColor(inkColor)
                    )
                    .lineSpacing(fontSize * 0.34)
                    .textSelection(.enabled)
                }
            }
        } else {
            // Paragraph layout: flowing prose with subtle inline verse numerals
            let combined = verses.reduce(Text("")) { acc, v in
                let prefix = v.number == verses.first?.number ? "" : " "
                return acc
                    + Text("\(prefix)\(v.number)\u{00A0}")
                        .font(.system(size: max(9.5, fontSize - 5), weight: .bold, design: .serif))
                        .foregroundColor(verseNumColor)
                        .baselineOffset(3)
                    + Text(v.text)
                        .font(store.font.swiftUIFont(size: fontSize))
                        .foregroundColor(inkColor)
            }
            combined
                .lineSpacing(fontSize * 0.4)
                .textSelection(.enabled)
        }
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
        }
    }

    // MARK: - Virtual Bible Pagination & Keyboard Turning

    private func paginateVerses(_ verses: [BibleVerse], maxCharsPerPage: Int) -> [[BibleVerse]] {
        guard !verses.isEmpty else { return [[]] }
        var pages: [[BibleVerse]] = []
        var current: [BibleVerse] = []
        var chars = 0
        for v in verses {
            let cost = v.text.count + 24
            if !current.isEmpty && chars + cost > maxCharsPerPage {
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

    private func turnBiblePage(forward: Bool) {
        let pages = paginateVerses(bible.primaryVerses, maxCharsPerPage: bible.columnLayout == .double ? 1280 : 1080)
        if forward {
            if bible.spreadPageIndex + 2 < pages.count {
                bible.lastTurnDirection = 1
                bible.spreadPageIndex += 2
                bible.pageTurnNonce += 1
            } else {
                bible.nextChapter()
            }
        } else {
            if bible.spreadPageIndex - 2 >= 0 {
                bible.lastTurnDirection = -1
                bible.spreadPageIndex -= 2
                bible.pageTurnNonce += 1
            } else {
                bible.previousChapter()
            }
        }
    }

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
                    turnBiblePage(forward: true)
                } else {
                    bible.nextChapter()
                }
                return nil
            case 123, 116: // Left Arrow / Page Up
                if bible.isVirtualBible && !bible.isSplitView {
                    turnBiblePage(forward: false)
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

// MARK: - Satin Bible Ribbon Shape

private struct RibbonMarkerShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - 6))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
