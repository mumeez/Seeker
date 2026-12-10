import SwiftUI
import AppKit
import SeekerCore

// MARK: - Interactive 3D Physical Book Reader

struct InteractiveBookView: View {
    @Bindable var store: SeekerStore

    @AppStorage("seeker.zenEInkMode") private var zenEInkMode = false
    @AppStorage(ZenEInk.inkCrispnessKey) private var inkCrispness = 0.5

    // Local viewport-aware pagination & spread position
    @State private var localChapterIndex: Int = 0
    @State private var localPageIndex: Int = 0
    @State private var lastKnownPageCount: Int = 1
    @State private var lastPageMetrics: BookPageMetrics = .defaultMetrics
    @State private var lastSyncedStoreChapter: Int = -1
    @State private var lastSyncedStorePage: Int = -1
    @State private var lastHandledTurnNonce: Int = -1

    // Two-stage 3D page-turn animation state
    @State private var activeTurn: ActiveBookTurn? = nil
    @State private var turnProgress: Double = 0
    @State private var turnCleanupTask: Task<Void, Never>? = nil

    // Cover interaction state
    @State private var coverOpenAngle: Double = 0
    @State private var isOpeningCover: Bool = false
    @State private var isHoveringCover: Bool = false

    // Quiet hover states
    @State private var hoverLeftEdge: Bool = false
    @State private var hoverRightEdge: Bool = false
    @State private var hoverRibbon: Bool = false
    @State private var zenChromeRevealed: Bool = false

    // Local keyboard monitor (coordinated with ReaderView to avoid double turns)
    @State private var keyMonitor: Any? = nil

    private var theme: SeekerTheme {
        store.theme.calibrated(crispness: inkCrispness, zen: zenEInkMode)
    }

    private var currentChapter: EPUBChapter? {
        guard store.activeChapters.indices.contains(localChapterIndex) else { return store.currentChapter }
        return store.activeChapters[localChapterIndex]
    }

    private var externalNavState: ExternalBookNavState {
        ExternalBookNavState(
            bookID: store.activeBook?.id,
            chapterIndex: store.currentChapterIndex,
            pageIndex: store.currentPageIndex,
            turnNonce: store.pageTurnAnimationNonce
        )
    }

    private var layoutInvalidationKey: BookLayoutKey {
        BookLayoutKey(
            bookID: store.activeBook?.id,
            twoPage: store.bookTwoPageSpread,
            fontRaw: store.font.rawValue,
            fontSizeSteps: Int((store.fontSize * 2).rounded()),
            lineSpacingSteps: Int((store.lineSpacing * 20).rounded()),
            widthBucket: Int((lastPageMetrics.pageWidth / 12).rounded()),
            heightBucket: Int((lastPageMetrics.pageHeight / 12).rounded())
        )
    }

    var body: some View {
        ZStack {
            // 1. Calm Physical Reading Desk Backdrop
            readingDeskBackdrop

            // 2. Generous Responsive Book Stage
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: zenEInkMode ? 14 : 36)

                GeometryReader { geo in
                    let metrics = computeStageMetrics(for: geo.size)
                    let pages = computeBookPages(chapterIndex: localChapterIndex, metrics: metrics.pageMetrics)
                    let clampedLeftIdx = clampedSpreadStartIndex(localPageIndex, pagesCount: pages.count)
                    let rightIdx = clampedLeftIdx + 1
                    let progress = continuousReadingProgress(pagesCount: pages.count, activePageIdx: clampedLeftIdx)

                    ZStack {
                        if store.isBookCoverClosed {
                            closedCoverView(
                                width: metrics.closedCoverWidth,
                                height: metrics.closedCoverHeight
                            )
                            .transition(.scale(scale: 0.96).combined(with: .opacity))
                        } else {
                            openBookStageView(
                                metrics: metrics,
                                pages: pages,
                                leftIdx: clampedLeftIdx,
                                rightIdx: rightIdx,
                                readingProgress: progress
                            )
                            .transition(.scale(scale: 0.97).combined(with: .opacity))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onAppear {
                        lastPageMetrics = metrics.pageMetrics
                        syncFromStoreInitially(metrics: metrics.pageMetrics)
                    }
                    .onChange(of: metrics.pageMetrics) { oldMetrics, newMetrics in
                        let oldPagesCount = computeBookPages(chapterIndex: localChapterIndex, metrics: oldMetrics).count
                        lastPageMetrics = newMetrics
                        reconcilePageAfterLayoutChange(oldPagesCount: oldPagesCount, newMetrics: newMetrics)
                    }
                }

                // 3. Quiet Desk Status & Navigation Bar (fades out cleanly in Zen E-Ink Mode)
                if !zenEInkMode {
                    deskFooterBar
                        .padding(.bottom, 42)
                        .transition(.opacity)
                } else {
                    Color.clear
                        .frame(height: 16)
                }
            }

            // 4. Compact Book Controls Card (hidden in Zen unless explicitly revealed)
            if store.showWhimsicalControls && (!zenEInkMode || zenChromeRevealed) {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        BookControlsCard(
                            store: store,
                            onCloseCoverToggle: {
                                toggleCoverAnimated()
                            }
                        )
                        .padding(.trailing, 14)
                        .padding(.bottom, 52)
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // 5. Zen E-Ink Mode Hover-to-Reveal Quiet Controls / Exit Pill
            if zenEInkMode {
                zenHoverControlsOverlay
            }
        }
        .onAppear {
            installKeyMonitor()
        }
        .onDisappear {
            removeKeyMonitor()
            cancelActiveTurn(snapImmediately: true)
        }
        .onChange(of: externalNavState) { oldVal, newVal in
            handleExternalNavChange(old: oldVal, new: newVal)
        }
        .onChange(of: layoutInvalidationKey) { _, _ in
            // Preserve proportional reading spot cleanly whenever font, spacing, or spread changes
            let pages = computeBookPages(chapterIndex: localChapterIndex, metrics: lastPageMetrics)
            let newCount = max(1, pages.count)
            let mapped = mapPageIndex(
                localPageIndex,
                fromCount: max(1, lastKnownPageCount),
                toCount: newCount
            )
            let aligned = clampedSpreadStartIndex(mapped, pagesCount: pages.count)
            lastKnownPageCount = newCount
            if aligned != localPageIndex {
                cancelActiveTurn(snapImmediately: true)
                localPageIndex = aligned
                syncLocalPositionToStore(pagesCount: pages.count)
            }
        }
        .onChange(of: zenEInkMode) { _, isZen in
            if isZen {
                store.showWhimsicalControls = false
                zenChromeRevealed = false
            }
        }
    }

    // MARK: - Reading Desk Backdrop

    private var readingDeskBackdrop: some View {
        ZStack {
            // Base matte desk surface
            (theme.isDark ? Color(hex: "#121110") : Color(hex: "#CDC6B9"))
                .ignoresSafeArea()

            // Overhead warm desk-lamp light pool centered on the book
            RadialGradient(
                stops: theme.isDark
                    ? [
                        .init(color: Color(hex: "#29251F").opacity(0.65), location: 0.0),
                        .init(color: Color(hex: "#171512").opacity(0.45), location: 0.55),
                        .init(color: Color.black.opacity(0.55), location: 1.0)
                    ]
                    : [
                        .init(color: Color(hex: "#E5DFD2").opacity(0.62), location: 0.0),
                        .init(color: Color(hex: "#C8C0B1").opacity(0.32), location: 0.58),
                        .init(color: Color(hex: "#9B9384").opacity(0.38), location: 1.0)
                    ],
                center: .center,
                startRadius: 90,
                endRadius: 840
            )
            .ignoresSafeArea()

            // Subtle tactile desk linen/grain
            Image(nsImage: PaperGrainTexture.einkMatte)
                .resizable(resizingMode: .tile)
                .opacity(theme.isDark ? 0.04 : 0.055)
                .blendMode(theme.isDark ? .screen : .softLight)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    // MARK: - Zen Hover-to-Reveal Chrome

    private var zenHoverControlsOverlay: some View {
        VStack {
            HStack {
                Spacer()
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            store.showWhimsicalControls.toggle()
                        }
                    } label: {
                        Label("Book", systemImage: "slider.horizontal.3")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(theme.surface.opacity(0.92))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(ZenEInk.animation) {
                            zenEInkMode = false
                        }
                    } label: {
                        Label("Exit Zen", systemImage: "leaf")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(theme.surface.opacity(0.92))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .opacity(zenChromeRevealed || store.showWhimsicalControls ? 1.0 : 0.0)
                .padding(.top, 12)
                .padding(.trailing, 16)
                .padding(.leading, 24)
                .padding(.bottom, 16)
                .contentShape(Rectangle())
                .onHover { hovering in
                    withAnimation(.easeInOut(duration: 0.2)) {
                        zenChromeRevealed = hovering
                    }
                }
            }
            Spacer()
        }
    }

    // MARK: - Desk Footer Bar

    private var deskFooterBar: some View {
        let pages = computeBookPages(chapterIndex: localChapterIndex, metrics: lastPageMetrics)
        let clampedIdx = clampedSpreadStartIndex(localPageIndex, pagesCount: pages.count)
        let totalPages = max(1, pages.count)
        let canPrev = !store.isBookCoverClosed && (clampedIdx > 0 || localChapterIndex > 0)
        let canNext = store.isBookCoverClosed
            || (clampedIdx + pageStep < pages.count)
            || (localChapterIndex + 1 < store.activeChapters.count)
        let progressPct = Int((continuousReadingProgress(pagesCount: pages.count, activePageIdx: clampedIdx) * 100).rounded())

        return HStack(spacing: 14) {
            // Mini Full-Color Cover Toggle Pill
            if let book = store.activeBook {
                Button {
                    toggleCoverAnimated()
                } label: {
                    HStack(spacing: 6) {
                        if let coverImg = store.coverImage(for: book) {
                            Image(nsImage: coverImg)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 15, height: 21)
                                .clipShape(RoundedRectangle(cornerRadius: 2))
                                .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color.black.opacity(0.2), lineWidth: 0.5))
                        } else {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(LinearGradient(colors: store.bookBindingStyle.coverColors, startPoint: .top, endPoint: .bottom))
                                .frame(width: 15, height: 21)
                                .overlay(RoundedRectangle(cornerRadius: 2).stroke(store.bookBindingStyle.foilColor.opacity(0.5), lineWidth: 0.5))
                        }
                        Text(store.isBookCoverClosed ? "Open" : "Cover")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundStyle(deskLabelColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(deskPillBackground)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(deskPillBorder, lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .help(store.isBookCoverClosed ? "Open Hardcover" : "Close Hardcover")
            }

            Button {
                turnBookPage(forward: false)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(deskLabelColor)
                    .frame(width: 24, height: 24)
                    .background(deskPillBackground)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(deskPillBorder, lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .disabled(!canPrev && store.isBookCoverClosed)
            .opacity(store.isBookCoverClosed ? 0.35 : 1.0)
            .help("Previous Page (←)")

            // Quiet chapter / page / percentage indicator
            Group {
                if store.isBookCoverClosed {
                    Text("\(store.activeBook?.title ?? "Untitled")  ·  \(store.activeBook?.author ?? "")")
                } else if store.bookTwoPageSpread {
                    let rightDisplay = min(totalPages, clampedIdx + 2)
                    let pageLabel = (clampedIdx + 1 == rightDisplay)
                        ? "p. \(clampedIdx + 1) / \(totalPages)"
                        : "pp. \(clampedIdx + 1)–\(rightDisplay) / \(totalPages)"
                    Text("Ch. \(localChapterIndex + 1)/\(max(1, store.activeChapters.count))  ·  \(pageLabel)  ·  \(progressPct)%")
                } else {
                    Text("Ch. \(localChapterIndex + 1)/\(max(1, store.activeChapters.count))  ·  p. \(clampedIdx + 1) / \(totalPages)  ·  \(progressPct)%")
                }
            }
            .font(.system(size: 11, design: .serif))
            .foregroundStyle(deskMutedLabelColor)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: 420)

            Button {
                turnBookPage(forward: true)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(deskLabelColor)
                    .frame(width: 24, height: 24)
                    .background(deskPillBackground)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(deskPillBorder, lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .disabled(!canNext)
            .opacity(canNext ? 1.0 : 0.35)
            .help("Next Page (→ or Space)")
        }
        .padding(.top, 8)
    }

    private var deskLabelColor: Color {
        theme.isDark ? Color(hex: "#DDD6C8") : Color(hex: "#322D26")
    }

    private var deskMutedLabelColor: Color {
        theme.isDark ? Color(hex: "#ADA494") : Color(hex: "#524A3E")
    }

    private var deskPillBackground: Color {
        theme.isDark ? Color.white.opacity(0.07) : Color.white.opacity(0.45)
    }

    private var deskPillBorder: Color {
        theme.isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.12)
    }

    // MARK: - Interactive Closed Hardcover (Full Rich Color Artwork)

    private func closedCoverView(width: CGFloat, height: CGFloat) -> some View {
        let binding = store.bookBindingStyle
        let coverShape = UnevenRoundedRectangle(
            topLeadingRadius: 3,
            bottomLeadingRadius: 3,
            bottomTrailingRadius: 10,
            topTrailingRadius: 10
        )
        let blockThickness: CGFloat = min(22, max(14, width * 0.04))

        return ZStack(alignment: .leading) {
            // Back hardcover board slightly protruding behind page block
            coverShape
                .fill(LinearGradient(colors: binding.coverColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: width, height: height)
                .offset(x: blockThickness + 2, y: 5)
                .shadow(color: .black.opacity(0.48 * store.bookShadowIntensity + 0.14), radius: 34, x: 14, y: 20)

            // Thick cream/ivory fore-edge page block between front & back boards
            BookPageEdgeStackView(
                isLeft: false,
                isDarkTheme: theme.isDark,
                width: blockThickness + 6,
                height: height - 14
            )
            .frame(width: blockThickness + 6, height: height - 14)
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: 2,
                    bottomLeadingRadius: 2,
                    bottomTrailingRadius: 6,
                    topTrailingRadius: 6
                )
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 2,
                    bottomLeadingRadius: 2,
                    bottomTrailingRadius: 6,
                    topTrailingRadius: 6
                )
                .stroke(Color.black.opacity(0.18), lineWidth: 0.75)
            )
            .offset(x: width - 8, y: 2)

            // Front Hardcover Board (Full Rich Color Cover Artwork!)
            ZStack {
                if let book = store.activeBook, let coverImg = store.coverImage(for: book) {
                    // Full, rich, un-desaturated cover art
                    Image(nsImage: coverImg)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: width, height: height)
                        .clipped()

                    // Ultra-subtle printed paper-jacket sheen (preserves full color fidelity)
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.07), location: 0.0),
                            .init(color: Color.clear, location: 0.38),
                            .init(color: Color.black.opacity(0.08), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .allowsHitTesting(false)
                } else {
                    // Tactile cloth / leather bound hardcover with blind tooling & foil stamping
                    HardcoverTextureCanvas(binding: binding)

                    // Outer blind-tooled frame
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(binding.foilColor.opacity(0.45), lineWidth: 1.4)
                        .padding(.leading, 38)
                        .padding(.trailing, 24)
                        .padding(.vertical, 24)

                    // Inner hairline rule
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(binding.foilColor.opacity(0.22), lineWidth: 0.75)
                        .padding(.leading, 44)
                        .padding(.trailing, 30)
                        .padding(.vertical, 30)

                    VStack(spacing: 20) {
                        Rectangle()
                            .fill(binding.foilColor.opacity(0.65))
                            .frame(width: 56, height: 1.2)

                        Text(store.activeBook?.title ?? "Untitled Book")
                            .font(store.font.swiftUIFont(size: min(36, max(24, width * 0.072)), weight: .bold))
                            .foregroundStyle(binding.foilColor)
                            .multilineTextAlignment(.center)
                            .shadow(color: .black.opacity(0.45), radius: 1, y: 1)
                            .padding(.horizontal, 44)

                        if let author = store.activeBook?.author, !author.isEmpty {
                            Text(author.uppercased())
                                .font(.system(size: min(14, max(11, width * 0.028)), weight: .medium, design: .serif))
                                .tracking(2.2)
                                .foregroundStyle(binding.foilColor.opacity(0.84))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 44)
                        }

                        Rectangle()
                            .fill(binding.foilColor.opacity(0.65))
                            .frame(width: 56, height: 1.2)
                    }
                    .padding(.leading, 14)
                }

                // Authentic French-groove spine hinge crease along left edge
                HStack(spacing: 0) {
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.36), location: 0.0),
                            .init(color: Color.white.opacity(0.16), location: 0.26),
                            .init(color: Color.black.opacity(0.08), location: 0.50),
                            .init(color: Color.black.opacity(0.30), location: 0.72),
                            .init(color: Color.white.opacity(0.14), location: 0.84),
                            .init(color: Color.clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 28)
                    Spacer()
                }
                .allowsHitTesting(false)

                // Subtle top/edge rim highlight
                coverShape
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.24), Color.black.opacity(0.28)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )

                // Quiet open prompt (hidden in Zen mode)
                if !zenEInkMode {
                    VStack {
                        Spacer()
                        Text("Click, drag, or press → to open")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Color.white.opacity(0.92))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.52))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 0.75))
                            .padding(.bottom, 22)
                            .opacity(isHoveringCover ? 1.0 : 0.78)
                    }
                }
            }
            .frame(width: width, height: height)
            .clipShape(coverShape)
            .shadow(color: .black.opacity(0.34 * store.bookShadowIntensity + 0.10), radius: 14, x: 4, y: 8)
            .rotation3DEffect(
                .degrees(coverOpenAngle + (isHoveringCover && !isOpeningCover ? -4.5 : 0)),
                axis: (x: 0, y: 1, z: 0),
                anchor: .leading,
                perspective: 0.36
            )
        }
        .offset(x: -blockThickness / 2)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.22)) {
                isHoveringCover = hovering
            }
        }
        .onTapGesture {
            openCoverAnimated()
        }
        .gesture(
            DragGesture(minimumDistance: 16)
                .onChanged { val in
                    guard !isOpeningCover else { return }
                    if val.translation.width < 0 {
                        coverOpenAngle = max(-78, Double(val.translation.width) * 0.35)
                    }
                }
                .onEnded { val in
                    guard !isOpeningCover else { return }
                    if val.translation.width < -48 {
                        openCoverAnimated()
                    } else {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                            coverOpenAngle = 0
                        }
                    }
                }
        )
    }

    private func openCoverAnimated() {
        guard store.isBookCoverClosed, !isOpeningCover else { return }
        isOpeningCover = true
        let dur = min(0.42, max(0.24, store.bookFlipDuration * 0.85))
        withAnimation(.timingCurve(0.28, 0.04, 0.22, 1.0, duration: dur)) {
            coverOpenAngle = -96
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(dur * 740)))
            withAnimation(.easeOut(duration: 0.2)) {
                store.isBookCoverClosed = false
            }
            coverOpenAngle = 0
            isOpeningCover = false
        }
    }

    private func toggleCoverAnimated() {
        if store.isBookCoverClosed {
            openCoverAnimated()
        } else {
            cancelActiveTurn(snapImmediately: true)
            withAnimation(.easeInOut(duration: 0.24)) {
                store.isBookCoverClosed = true
            }
        }
    }

    // MARK: - Open Physical Book Spread Stage

    private func openBookStageView(
        metrics: BookStageMetrics,
        pages: [ReaderPage],
        leftIdx: Int,
        rightIdx: Int,
        readingProgress: Double
    ) -> some View {
        let binding = store.bookBindingStyle
        let shadowAmt = store.bookShadowIntensity

        // Compute left/right page-stack thicknesses proportional to reading progress
        let totalEdgeW = metrics.totalEdgeWidth
        let leftEdgeW: CGFloat = store.bookTwoPageSpread
            ? max(7, totalEdgeW * CGFloat(0.14 + 0.72 * readingProgress))
            : 4
        let rightEdgeW: CGFloat = store.bookTwoPageSpread
            ? max(7, totalEdgeW - leftEdgeW)
            : max(10, totalEdgeW * CGFloat(0.32 + 0.54 * (1.0 - readingProgress)))

        let vertEdgeH: CGFloat = 6
        let spreadW = metrics.spreadWidth
        let spreadH = metrics.spreadHeight
        let gutterW = metrics.gutterWidth
        let pageW = metrics.pageMetrics.pageWidth

        let pageBlockW = spreadW + leftEdgeW + rightEdgeW
        let pageBlockH = spreadH + vertEdgeH * 2
        let boardW = pageBlockW + metrics.boardOverhangH * 2
        let boardH = pageBlockH + metrics.boardOverhangV * 2

        // Shift top open sheet horizontally across the page block so left/right stacks reflect real depth
        let spreadOffsetX = (leftEdgeW - rightEdgeW) / 2

        // Determine static base pages underneath any in-flight turning leaf
        let chapterTitle = currentChapter?.title ?? ""
        let baseLeftPage: ReaderPage? = {
            if let turn = activeTurn {
                if turn.isTwoPage {
                    return turn.forward ? turn.oldLeftPage : turn.newLeftPage
                } else {
                    return turn.forward ? turn.newLeftPage : turn.oldLeftPage
                }
            }
            return pages.indices.contains(leftIdx) ? pages[leftIdx] : nil
        }()
        let baseRightPage: ReaderPage? = {
            if let turn = activeTurn {
                return turn.forward ? turn.newRightPage : turn.oldRightPage
            }
            return pages.indices.contains(rightIdx) ? pages[rightIdx] : nil
        }()
        let baseLeftNum: Int = {
            if let turn = activeTurn {
                if turn.isTwoPage {
                    return turn.forward ? turn.oldLeftNum : turn.newLeftNum
                } else {
                    return turn.forward ? turn.newLeftNum : turn.oldLeftNum
                }
            }
            return leftIdx + 1
        }()
        let baseRightNum: Int = {
            if let turn = activeTurn {
                return turn.forward ? turn.newRightNum : turn.oldRightNum
            }
            return rightIdx + 1
        }()
        let baseLeftChapterTitle: String = {
            if let turn = activeTurn {
                if turn.isTwoPage {
                    return turn.forward ? turn.oldChapterTitle : turn.newChapterTitle
                } else {
                    return turn.forward ? turn.newChapterTitle : turn.oldChapterTitle
                }
            }
            return chapterTitle
        }()
        let baseRightChapterTitle: String = {
            if let turn = activeTurn {
                return turn.forward ? turn.newChapterTitle : turn.oldChapterTitle
            }
            return chapterTitle
        }()

        return ZStack {
            // 1. Tactile Cloth / Leather Hardcover Boards with Rounded Corners & Drop Shadow
            HardcoverBoardsView(
                binding: binding,
                width: boardW,
                height: boardH,
                isTwoPage: store.bookTwoPageSpread,
                spineCenterOffsetX: spreadOffsetX,
                shadowIntensity: shadowAmt,
                isDarkDesk: theme.isDark
            )

            // 2. Thick Layered Cream/Ivory Bookblock Page Edges
            ZStack {
                // Top & bottom warm ivory textblock bevel backing
                RoundedRectangle(cornerRadius: 4)
                    .fill(
                        LinearGradient(
                            colors: theme.isDark
                                ? [Color(hex: "#272521"), Color(hex: "#1E1D1A"), Color(hex: "#2A2823")]
                                : [Color(hex: "#E4DAC6"), Color(hex: "#CFC2A9"), Color(hex: "#DDD2BC")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: pageBlockW, height: pageBlockH)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.black.opacity(theme.isDark ? 0.45 : 0.16), lineWidth: 0.75)
                    )
                    .shadow(color: .black.opacity(0.32 * shadowAmt + 0.08), radius: 6, y: 3)

                // Left & right layered page-edge stacks with individual sheet striations
                HStack(spacing: 0) {
                    BookPageEdgeStackView(
                        isLeft: true,
                        isDarkTheme: theme.isDark,
                        width: leftEdgeW,
                        height: spreadH
                    )
                    .frame(width: leftEdgeW, height: spreadH)

                    Spacer(minLength: 0)

                    BookPageEdgeStackView(
                        isLeft: false,
                        isDarkTheme: theme.isDark,
                        width: rightEdgeW,
                        height: spreadH
                    )
                    .frame(width: rightEdgeW, height: spreadH)
                }
                .frame(width: pageBlockW, height: spreadH)
                .clipShape(RoundedRectangle(cornerRadius: 3))
            }

            // 3. Woven Cloth Headband & Tailband peeking at top & bottom of center spine
            if store.bookTwoPageSpread {
                VStack {
                    SpineHeadbandView(accentColor: binding.ribbonColor, foilColor: binding.foilColor)
                        .offset(x: spreadOffsetX, y: -1)
                    Spacer()
                    SpineHeadbandView(accentColor: binding.ribbonColor, foilColor: binding.foilColor)
                        .offset(x: spreadOffsetX, y: 1)
                }
                .frame(width: pageBlockW, height: pageBlockH + 4)
                .allowsHitTesting(false)
            }

            // 4. Open Bound Paper Spread
            ZStack {
                if store.bookTwoPageSpread {
                    HStack(spacing: 0) {
                        // Left Page
                        BookPageFaceView(
                            page: baseLeftPage,
                            pageNumber: baseLeftNum,
                            isLeftPage: true,
                            isSinglePage: false,
                            bookTitle: store.activeBook?.title ?? "",
                            chapterTitle: baseLeftChapterTitle,
                            theme: theme,
                            font: store.font,
                            fontSize: store.fontSize,
                            lineSpacing: store.lineSpacing,
                            paperGrain: store.paperGrain,
                            shadowIntensity: shadowAmt,
                            interactive: activeTurn == nil
                        )
                        .frame(width: pageW, height: spreadH)

                        // Curved Center Spine Gutter
                        BookSpineGutterView(
                            width: gutterW,
                            height: spreadH,
                            theme: theme,
                            shadowIntensity: shadowAmt
                        )

                        // Right Page
                        BookPageFaceView(
                            page: baseRightPage,
                            pageNumber: baseRightNum,
                            isLeftPage: false,
                            isSinglePage: false,
                            bookTitle: store.activeBook?.title ?? "",
                            chapterTitle: baseRightChapterTitle,
                            theme: theme,
                            font: store.font,
                            fontSize: store.fontSize,
                            lineSpacing: store.lineSpacing,
                            paperGrain: store.paperGrain,
                            shadowIntensity: shadowAmt,
                            interactive: activeTurn == nil
                        )
                        .frame(width: pageW, height: spreadH)
                    }
                    .frame(width: spreadW, height: spreadH)
                    .background(theme.paper)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    .overlay(
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(theme.border.opacity(0.65), lineWidth: 0.75)
                    )
                } else {
                    // Single-page physical bound sheet
                    BookPageFaceView(
                        page: baseLeftPage,
                        pageNumber: baseLeftNum,
                        isLeftPage: false,
                        isSinglePage: true,
                        bookTitle: store.activeBook?.title ?? "",
                        chapterTitle: baseLeftChapterTitle,
                        theme: theme,
                        font: store.font,
                        fontSize: store.fontSize,
                        lineSpacing: store.lineSpacing,
                        paperGrain: store.paperGrain,
                        shadowIntensity: shadowAmt,
                        interactive: activeTurn == nil
                    )
                    .frame(width: spreadW, height: spreadH)
                    .background(theme.paper)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(theme.border.opacity(0.65), lineWidth: 0.75)
                    )
                }

                // 5. Smooth Two-Stage 3D Turning Leaf Overlay (Animatable, Zero Mirrored Text, Zero Clipping)
                if let turn = activeTurn {
                    BookTurningLeafView(
                        turn: turn,
                        progress: turnProgress,
                        pageWidth: pageW,
                        gutterWidth: gutterW,
                        spreadHeight: spreadH,
                        bookTitle: store.activeBook?.title ?? "",
                        theme: theme,
                        font: store.font,
                        fontSize: store.fontSize,
                        lineSpacing: store.lineSpacing,
                        paperGrain: store.paperGrain,
                        shadowIntensity: shadowAmt
                    )
                    .frame(width: spreadW, height: spreadH)
                    .allowsHitTesting(false)
                }

                // 6. Subtle Outer-Margin Click Zones (never interferes with body text selection!)
                HStack(spacing: 0) {
                    outerPageTurnZone(isLeft: true, isHovered: hoverLeftEdge) {
                        turnBookPage(forward: false)
                    }
                    .onHover { hoverLeftEdge = $0 }

                    Spacer(minLength: 0)

                    outerPageTurnZone(isLeft: false, isHovered: hoverRightEdge) {
                        turnBookPage(forward: true)
                    }
                    .onHover { hoverRightEdge = $0 }
                }
                .frame(width: spreadW, height: spreadH)

                // 7. Tasteful Woven Bookmark Ribbon Tracking User's Spot
                wovenBookmarkRibbonOverlay(
                    binding: binding,
                    spreadW: spreadW,
                    spreadH: spreadH
                )
            }
            .offset(x: spreadOffsetX)
            .simultaneousGesture(
                DragGesture(minimumDistance: 36)
                    .onEnded { val in
                        // Strictly require predominantly horizontal swipe so text selection/scroll isn't hijacked
                        let dx = val.translation.width
                        let dy = val.translation.height
                        guard abs(dx) > 52, abs(dx) > abs(dy) * 1.6 else { return }
                        if dx < 0 {
                            turnBookPage(forward: true)
                        } else {
                            turnBookPage(forward: false)
                        }
                    }
            )
        }
    }

    // MARK: - Subtle Outer-Margin Click Zones

    private func outerPageTurnZone(isLeft: Bool, isHovered: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                LinearGradient(
                    colors: isLeft
                        ? [theme.inkMuted.opacity(isHovered ? 0.11 : 0.0), Color.clear]
                        : [Color.clear, theme.inkMuted.opacity(isHovered ? 0.11 : 0.0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                Image(systemName: isLeft ? "chevron.left" : "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.inkMuted.opacity(isHovered ? 0.72 : 0.0))
            }
            .frame(width: 30)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isLeft ? "Previous Page (←)" : "Next Page (→)")
    }

    // MARK: - Tasteful Woven Bookmark Ribbon

    private func wovenBookmarkRibbonOverlay(
        binding: BookBindingStyle,
        spreadW: CGFloat,
        spreadH: CGFloat
    ) -> some View {
        let isBookmarked = store.isCurrentPageBookmarked
        let ribbonHeight: CGFloat = isBookmarked
            ? (hoverRibbon ? 96 : 86)
            : (hoverRibbon ? 44 : 26)
        let ribbonWidth: CGFloat = 20

        return VStack {
            HStack {
                if store.bookTwoPageSpread {
                    Spacer()
                }
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
                        store.toggleBookmarkForCurrentPage()
                    }
                } label: {
                    WovenRibbonShapeView(
                        color: binding.ribbonColor,
                        isActive: isBookmarked,
                        width: ribbonWidth,
                        height: ribbonHeight
                    )
                    .padding(.horizontal, 6)
                    .padding(.bottom, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(.easeOut(duration: 0.18)) {
                        hoverRibbon = hovering
                    }
                }
                .help(isBookmarked ? "Bookmarked — Click to remove (⌘D) · Right-click for bookmarks" : "Place Bookmark Ribbon Here (⌘D)")
                .contextMenu {
                    Button(isBookmarked ? "Remove Bookmark on This Page" : "Bookmark This Page") {
                        store.toggleBookmarkForCurrentPage()
                    }
                    if let bookmarks = store.activeBook?.bookmarks, !bookmarks.isEmpty {
                        Divider()
                        ForEach(bookmarks) { bm in
                            Button("\(bm.chapterTitle) · p. \(bm.pageIndex + 1)") {
                                store.selectChapter(bm.chapterIndex, pageIndex: bm.pageIndex)
                            }
                        }
                    }
                }
                .padding(.leading, store.bookTwoPageSpread ? 0 : 28)

                Spacer()
            }
            Spacer()
        }
        .frame(width: spreadW, height: spreadH)
    }

    // MARK: - Responsive Sizing & Dynamic Pagination Engine

    private var pageStep: Int {
        store.bookTwoPageSpread ? 2 : 1
    }

    private func computeStageMetrics(for available: CGSize) -> BookStageMetrics {
        let horizontalPad: CGFloat = 28
        let verticalPad: CGFloat = 10
        let boardOverhangH: CGFloat = 12
        let boardOverhangV: CGFloat = 11
        let vertEdgeH: CGFloat = 6

        if store.bookTwoPageSpread {
            let maxTotalW = min(max(available.width - horizontalPad, 540), 1460)
            let maxTotalH = min(max(available.height - verticalPad, 380), 940)
            let totalEdgeW = min(44, max(24, maxTotalW * 0.036))

            let rawSpreadW = max(440, maxTotalW - boardOverhangH * 2 - totalEdgeW)
            let rawSpreadH = max(320, maxTotalH - boardOverhangV * 2 - vertEdgeH * 2)
            // Classic open trade hardcover ratio (~1.55–1.66) so ultra-wide displays stay shapely
            let spreadW = min(rawSpreadW, rawSpreadH * 1.66)
            let spreadH = rawSpreadH
            let gutterW: CGFloat = 22
            let pageW = max(200, (spreadW - gutterW) / 2)

            let closedH = min(max(available.height - 44, 400), 820)
            let closedW = min(max(available.width - 100, 280), closedH * 0.68)

            return BookStageMetrics(
                spreadWidth: spreadW,
                spreadHeight: spreadH,
                gutterWidth: gutterW,
                totalEdgeWidth: totalEdgeW,
                boardOverhangH: boardOverhangH,
                boardOverhangV: boardOverhangV,
                pageMetrics: BookPageMetrics(pageWidth: pageW, pageHeight: spreadH),
                closedCoverWidth: closedW,
                closedCoverHeight: closedH
            )
        } else {
            let maxTotalW = min(max(available.width - 40, 420), 820)
            let maxTotalH = min(max(available.height - verticalPad, 380), 940)
            let totalEdgeW = min(26, max(16, maxTotalW * 0.032))

            let rawPageW = max(340, maxTotalW - boardOverhangH * 2 - totalEdgeW)
            let rawPageH = max(320, maxTotalH - boardOverhangV * 2 - vertEdgeH * 2)
            let pageW = min(rawPageW, rawPageH * 0.78)
            let pageH = rawPageH

            let closedH = min(max(available.height - 44, 400), 820)
            let closedW = min(max(available.width - 100, 280), closedH * 0.68)

            return BookStageMetrics(
                spreadWidth: pageW,
                spreadHeight: pageH,
                gutterWidth: 0,
                totalEdgeWidth: totalEdgeW,
                boardOverhangH: boardOverhangH,
                boardOverhangV: boardOverhangV,
                pageMetrics: BookPageMetrics(pageWidth: pageW, pageHeight: pageH),
                closedCoverWidth: closedW,
                closedCoverHeight: closedH
            )
        }
    }

    private func computeBookPages(chapterIndex: Int, metrics: BookPageMetrics) -> [ReaderPage] {
        guard store.activeChapters.indices.contains(chapterIndex) else { return [] }
        let chapter = store.activeChapters[chapterIndex]
        return BookPaginator.paginate(
            chapter: chapter,
            pageWidth: metrics.pageWidth,
            pageHeight: metrics.pageHeight,
            font: store.font,
            fontSize: store.fontSize,
            lineSpacing: store.lineSpacing
        )
    }

    private func clampedSpreadStartIndex(_ rawIndex: Int, pagesCount: Int) -> Int {
        guard pagesCount > 0 else { return 0 }
        let clamped = min(max(rawIndex, 0), pagesCount - 1)
        if store.bookTwoPageSpread {
            return (clamped / 2) * 2
        }
        return clamped
    }

    private func continuousReadingProgress(pagesCount: Int, activePageIdx: Int) -> Double {
        let totalChapters = max(1, store.activeChapters.count)
        let chapterFrac: Double
        if pagesCount > 1 {
            let maxStart = store.bookTwoPageSpread ? max(1, ((pagesCount - 1) / 2) * 2) : (pagesCount - 1)
            chapterFrac = min(1.0, max(0.0, Double(activePageIdx) / Double(maxStart)))
        } else {
            chapterFrac = 0.5
        }
        let overall = (Double(localChapterIndex) + chapterFrac) / Double(totalChapters)
        return min(max(overall, 0.03), 0.97)
    }

    // MARK: - Store Synchronization (Seamless with Sidebar TOC, Bookmarks, Search & ReaderView Keys)

    private func syncFromStoreInitially(metrics: BookPageMetrics) {
        localChapterIndex = min(max(store.currentChapterIndex, 0), max(0, store.activeChapters.count - 1))
        let localPages = computeBookPages(chapterIndex: localChapterIndex, metrics: metrics)
        let storePagesCount = max(1, store.pagesForChapter(localChapterIndex).count)
        let mappedLocal = mapPageIndex(
            store.currentPageIndex,
            fromCount: storePagesCount,
            toCount: max(1, localPages.count)
        )
        localPageIndex = clampedSpreadStartIndex(mappedLocal, pagesCount: localPages.count)
        lastKnownPageCount = max(1, localPages.count)
        lastSyncedStoreChapter = store.currentChapterIndex
        lastSyncedStorePage = store.currentPageIndex
        lastHandledTurnNonce = store.pageTurnAnimationNonce
    }

    private func reconcilePageAfterLayoutChange(oldPagesCount: Int, newMetrics: BookPageMetrics) {
        cancelActiveTurn(snapImmediately: true)
        let newPages = computeBookPages(chapterIndex: localChapterIndex, metrics: newMetrics)
        let mapped = mapPageIndex(
            localPageIndex,
            fromCount: max(1, oldPagesCount),
            toCount: max(1, newPages.count)
        )
        localPageIndex = clampedSpreadStartIndex(mapped, pagesCount: newPages.count)
        lastKnownPageCount = max(1, newPages.count)
        syncLocalPositionToStore(pagesCount: newPages.count)
    }

    private func mapPageIndex(_ index: Int, fromCount: Int, toCount: Int) -> Int {
        guard fromCount > 1, toCount > 1 else { return 0 }
        let ratio = Double(min(max(index, 0), fromCount - 1)) / Double(fromCount - 1)
        return Int((ratio * Double(toCount - 1)).rounded())
    }

    private func syncLocalPositionToStore(pagesCount: Int) {
        lastKnownPageCount = max(1, pagesCount)
        let storePages = store.pagesForChapter(localChapterIndex)
        var mappedStorePage = mapPageIndex(
            localPageIndex,
            fromCount: max(1, pagesCount),
            toCount: max(1, storePages.count)
        )
        if localPageIndex > 0 && mappedStorePage == 0 && storePages.count > 1 {
            mappedStorePage = 1
        }

        lastSyncedStoreChapter = localChapterIndex
        lastSyncedStorePage = mappedStorePage

        if store.currentChapterIndex != localChapterIndex {
            store.currentChapterIndex = localChapterIndex
        }
        if store.currentPageIndex != mappedStorePage {
            store.currentPageIndex = mappedStorePage
        }
        let frac = pagesCount > 0 ? Double(localPageIndex) / Double(pagesCount) : 0.0
        store.updateActiveBookProgress(
            chapterIndex: localChapterIndex,
            pageIndex: mappedStorePage,
            scrollFraction: frac
        )
    }

    private func handleExternalNavChange(old: ExternalBookNavState, new: ExternalBookNavState) {
        // 1. Different book opened
        if old.bookID != new.bookID {
            cancelActiveTurn(snapImmediately: true)
            syncFromStoreInitially(metrics: lastPageMetrics)
            return
        }

        // 2. Keyboard turn arrived via ReaderView's monitor (nonce changed)
        if new.turnNonce != lastHandledTurnNonce {
            lastHandledTurnNonce = new.turnNonce
            let forward = store.lastTurnDirection > 0
            // Ignore store's coarse page index; advance our true dynamic pagination instead
            turnBookPage(forward: forward)
            return
        }

        // 3. External jump (Sidebar TOC, Bookmark click, Search result, Chapter button)
        if new.chapterIndex != lastSyncedStoreChapter || new.pageIndex != lastSyncedStorePage {
            cancelActiveTurn(snapImmediately: true)
            localChapterIndex = min(max(new.chapterIndex, 0), max(0, store.activeChapters.count - 1))
            let localPages = computeBookPages(chapterIndex: localChapterIndex, metrics: lastPageMetrics)
            let storePagesCount = max(1, store.pagesForChapter(localChapterIndex).count)
            let mappedLocal = mapPageIndex(
                new.pageIndex,
                fromCount: storePagesCount,
                toCount: max(1, localPages.count)
            )
            localPageIndex = clampedSpreadStartIndex(mappedLocal, pagesCount: localPages.count)
            lastKnownPageCount = max(1, localPages.count)
            lastSyncedStoreChapter = new.chapterIndex
            lastSyncedStorePage = new.pageIndex
        }
    }

    // MARK: - Smooth Two-Stage Page Turning & Rapid-Turn Cancellation

    private func cancelActiveTurn(snapImmediately: Bool = true) {
        turnCleanupTask?.cancel()
        turnCleanupTask = nil
        guard activeTurn != nil || turnProgress != 0 else { return }
        if snapImmediately {
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                activeTurn = nil
                turnProgress = 0
            }
        } else {
            activeTurn = nil
            turnProgress = 0
        }
    }

    private func turnBookPage(forward: Bool) {
        // Cover closed handling
        if store.isBookCoverClosed {
            if forward {
                openCoverAnimated()
            }
            return
        }

        // Clean rapid-turn cancellation: snap-finish any in-flight leaf before starting the next
        if activeTurn != nil {
            cancelActiveTurn(snapImmediately: true)
        }

        let currentPages = computeBookPages(chapterIndex: localChapterIndex, metrics: lastPageMetrics)
        let curLeftIdx = clampedSpreadStartIndex(localPageIndex, pagesCount: currentPages.count)
        let curRightIdx = curLeftIdx + 1
        let curChapterTitle = currentChapter?.title ?? ""
        let step = pageStep

        let targetChapterIdx: Int
        let targetLeftIdx: Int
        let targetPages: [ReaderPage]

        if forward {
            if curLeftIdx + step < currentPages.count {
                targetChapterIdx = localChapterIndex
                targetPages = currentPages
                targetLeftIdx = clampedSpreadStartIndex(curLeftIdx + step, pagesCount: targetPages.count)
            } else if localChapterIndex + 1 < store.activeChapters.count {
                targetChapterIdx = localChapterIndex + 1
                targetPages = computeBookPages(chapterIndex: targetChapterIdx, metrics: lastPageMetrics)
                targetLeftIdx = 0
            } else {
                // Reached end of book — ensure store stays aligned
                syncLocalPositionToStore(pagesCount: currentPages.count)
                return
            }
        } else {
            if curLeftIdx - step >= 0 {
                targetChapterIdx = localChapterIndex
                targetPages = currentPages
                targetLeftIdx = clampedSpreadStartIndex(curLeftIdx - step, pagesCount: targetPages.count)
            } else if curLeftIdx > 0 {
                targetChapterIdx = localChapterIndex
                targetPages = currentPages
                targetLeftIdx = 0
            } else if localChapterIndex > 0 {
                targetChapterIdx = localChapterIndex - 1
                targetPages = computeBookPages(chapterIndex: targetChapterIdx, metrics: lastPageMetrics)
                let lastIdx = max(0, targetPages.count - 1)
                targetLeftIdx = clampedSpreadStartIndex(lastIdx, pagesCount: targetPages.count)
            } else {
                // Before very first page -> gently close cover
                withAnimation(.easeInOut(duration: 0.25)) {
                    store.isBookCoverClosed = true
                }
                return
            }
        }

        let targetRightIdx = targetLeftIdx + 1
        let targetChapterTitle = store.activeChapters.indices.contains(targetChapterIdx)
            ? store.activeChapters[targetChapterIdx].title
            : curChapterTitle

        if store.typewriterSoundEnabled {
            TypewriterSoundEngine.shared.playPageTurn(
                profile: .book,
                volume: store.typewriterVolume,
                forward: forward
            )
        }

        let snapshot = ActiveBookTurn(
            forward: forward,
            isTwoPage: store.bookTwoPageSpread,
            oldLeftPage: currentPages.indices.contains(curLeftIdx) ? currentPages[curLeftIdx] : nil,
            oldRightPage: currentPages.indices.contains(curRightIdx) ? currentPages[curRightIdx] : nil,
            oldLeftNum: curLeftIdx + 1,
            oldRightNum: curRightIdx + 1,
            oldChapterTitle: curChapterTitle,
            newLeftPage: targetPages.indices.contains(targetLeftIdx) ? targetPages[targetLeftIdx] : nil,
            newRightPage: targetPages.indices.contains(targetRightIdx) ? targetPages[targetRightIdx] : nil,
            newLeftNum: targetLeftIdx + 1,
            newRightNum: targetRightIdx + 1,
            newChapterTitle: targetChapterTitle
        )

        // Commit target position immediately so rapid presses always advance monotonically
        localChapterIndex = targetChapterIdx
        localPageIndex = targetLeftIdx
        syncLocalPositionToStore(pagesCount: targetPages.count)

        // Start smooth display-linked 3D two-stage turn animation
        var resetTx = Transaction()
        resetTx.disablesAnimations = true
        withTransaction(resetTx) {
            activeTurn = snapshot
            turnProgress = 0.0
        }

        let duration = min(0.85, max(0.24, store.bookFlipDuration))
        withAnimation(.timingCurve(0.32, 0.04, 0.24, 1.0, duration: duration)) {
            turnProgress = 1.0
        }

        turnCleanupTask?.cancel()
        turnCleanupTask = Task { @MainActor in
            let ms = Int((duration * 1000).rounded()) + 30
            try? await Task.sleep(for: .milliseconds(ms))
            guard !Task.isCancelled else { return }
            cancelActiveTurn(snapImmediately: true)
        }
    }

    // MARK: - Keyboard Navigation

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard store.mode == .reader, store.isWhimsicalMode, !store.showSettings else {
                return event
            }
            if let responder = NSApp.keyWindow?.firstResponder, responder is NSTextView {
                return event
            }

            switch event.keyCode {
            case 124, 121: // Right Arrow, Page Down
                turnBookPage(forward: true)
                return nil
            case 123, 116: // Left Arrow, Page Up
                turnBookPage(forward: false)
                return nil
            case 49: // Space (Shift+Space -> previous)
                if event.modifierFlags.contains(.shift) {
                    turnBookPage(forward: false)
                } else {
                    turnBookPage(forward: true)
                }
                return nil
            case 53: // Escape -> close controls or exit Zen mode
                if store.showWhimsicalControls {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        store.showWhimsicalControls = false
                    }
                    return nil
                } else if zenEInkMode {
                    withAnimation(ZenEInk.animation) {
                        zenEInkMode = false
                    }
                    return nil
                }
                return event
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
}

// MARK: - Layout Metrics & Navigation State Models

private struct BookPageMetrics: Equatable {
    let pageWidth: CGFloat
    let pageHeight: CGFloat

    static let defaultMetrics = BookPageMetrics(pageWidth: 520, pageHeight: 740)

    static func == (lhs: BookPageMetrics, rhs: BookPageMetrics) -> Bool {
        abs(lhs.pageWidth - rhs.pageWidth) < 6 && abs(lhs.pageHeight - rhs.pageHeight) < 6
    }
}

private struct BookStageMetrics {
    let spreadWidth: CGFloat
    let spreadHeight: CGFloat
    let gutterWidth: CGFloat
    let totalEdgeWidth: CGFloat
    let boardOverhangH: CGFloat
    let boardOverhangV: CGFloat
    let pageMetrics: BookPageMetrics
    let closedCoverWidth: CGFloat
    let closedCoverHeight: CGFloat
}

private struct ExternalBookNavState: Equatable {
    let bookID: String?
    let chapterIndex: Int
    let pageIndex: Int
    let turnNonce: Int
}

private struct BookLayoutKey: Equatable {
    let bookID: String?
    let twoPage: Bool
    let fontRaw: String
    let fontSizeSteps: Int
    let lineSpacingSteps: Int
    let widthBucket: Int
    let heightBucket: Int
}

private struct ActiveBookTurn {
    let forward: Bool
    let isTwoPage: Bool
    let oldLeftPage: ReaderPage?
    let oldRightPage: ReaderPage?
    let oldLeftNum: Int
    let oldRightNum: Int
    let oldChapterTitle: String
    let newLeftPage: ReaderPage?
    let newRightPage: ReaderPage?
    let newLeftNum: Int
    let newRightNum: Int
    let newChapterTitle: String
}

// MARK: - Viewport- & Font-Size-Aware Book Paginator

private enum BookPaginator {
    static func paginate(
        chapter: EPUBChapter,
        pageWidth: CGFloat,
        pageHeight: CGFloat,
        font: SeekerFont,
        fontSize: Double,
        lineSpacing: Double
    ) -> [ReaderPage] {
        let innerMargin = max(26, min(46, pageWidth * 0.082))
        let outerMargin = max(26, min(48, pageWidth * 0.086))
        let textW = max(160, pageWidth - innerMargin - outerMargin)
        // Header (~30pt) + footer (~26pt) + top/bottom margins (~56pt)
        let rawTextH = max(180, pageHeight - 116)
        // 11% breathing cushion so CoreText wrapping never clips or requires scrolling
        let maxHeight = rawTextH * 0.89

        let bodySize = max(13.0, fontSize - 0.5)
        let charWidthFactor: Double = switch font {
        case .mono: 0.62
        case .sans: 0.50
        case .georgia: 0.50
        default: 0.47
        }
        let charsPerLine = max(22, Int((Double(textW) / (bodySize * charWidthFactor)).rounded(.down)))
        let bodyLineH = bodySize * max(1.26, lineSpacing)
        let paraGap = bodySize * 0.62

        func heightForBlock(_ block: EPUBBlock, isTopOfPage: Bool) -> CGFloat {
            switch block {
            case .heading(_, let level, let text, _):
                let hSize = level == 1 ? bodySize * 1.42 : bodySize * 1.18
                let hChars = max(14, Int((Double(textW) / (hSize * 0.54)).rounded(.down)))
                let lines = max(1, Int(ceil(Double(max(1, text.count)) / Double(hChars))))
                let topExtra: CGFloat = isTopOfPage ? (level == 1 ? 18 : 6) : (level == 1 ? 26 : 16)
                let ornamentExtra: CGFloat = level == 1 ? 20 : 8
                return topExtra + CGFloat(lines) * CGFloat(hSize * 1.30) + ornamentExtra + CGFloat(paraGap)

            case .paragraph(_, let text, _):
                let lines = max(1, Int(ceil(Double(max(1, text.count)) / Double(charsPerLine))))
                return CGFloat(lines) * CGFloat(bodyLineH) + CGFloat(paraGap)

            case .quote(_, let text, _):
                let qChars = max(18, charsPerLine - 5)
                let lines = max(1, Int(ceil(Double(max(1, text.count)) / Double(qChars))))
                return CGFloat(lines) * CGFloat(bodyLineH) + CGFloat(paraGap) + 8

            case .divider:
                return 30
            }
        }

        var pages: [ReaderPage] = []
        var currentBlocks: [EPUBBlock] = []
        var currentHeight: CGFloat = 0

        func flushPage() {
            guard !currentBlocks.isEmpty else { return }
            pages.append(ReaderPage(
                id: "bch\(chapter.index)-p\(pages.count)",
                pageIndex: pages.count,
                blocks: currentBlocks
            ))
            currentBlocks = []
            currentHeight = 0
        }

        for block in chapter.blocks {
            let blockH = heightForBlock(block, isTopOfPage: currentBlocks.isEmpty)

            // Orphan heading protection: never leave a heading alone at the bottom of a page
            if case .heading = block,
               !currentBlocks.isEmpty,
               currentHeight + blockH + CGFloat(bodyLineH * 2.5) > maxHeight {
                flushPage()
            }

            if !currentBlocks.isEmpty && (currentHeight + blockH > maxHeight) {
                // If it's a paragraph and there's meaningful room left (>= 3 lines), split cleanly
                if case .paragraph(let id, let text, _) = block {
                    let remainingH = maxHeight - currentHeight - CGFloat(paraGap)
                    let remainingLines = Int(floor(Double(remainingH) / bodyLineH))
                    let maxPageLines = max(4, Int(floor(Double(maxHeight - CGFloat(paraGap)) / bodyLineH)))

                    if remainingLines >= 3 {
                        let firstBudget = max(charsPerLine * 2, remainingLines * charsPerLine)
                        let fullBudget = max(charsPerLine * 4, maxPageLines * charsPerLine)
                        let parts = splitTextNicely(text, firstChunkChars: firstBudget, subsequentChunkChars: fullBudget)
                        for (idx, chunk) in parts.enumerated() {
                            let partBlock = EPUBBlock.paragraph(id: "\(id)-p\(idx)", text: chunk)
                            let partH = heightForBlock(partBlock, isTopOfPage: currentBlocks.isEmpty)
                            if !currentBlocks.isEmpty && currentHeight + partH > maxHeight {
                                flushPage()
                            }
                            currentBlocks.append(partBlock)
                            currentHeight += heightForBlock(partBlock, isTopOfPage: currentBlocks.count == 1)
                        }
                        continue
                    }
                }
                flushPage()
            }

            // Handle single massive paragraph taller than an entire page
            if case .paragraph(let id, let text, _) = block, blockH > maxHeight {
                let maxPageLines = max(4, Int(floor(Double(maxHeight - CGFloat(paraGap)) / bodyLineH)))
                let fullBudget = max(charsPerLine * 4, maxPageLines * charsPerLine)
                let parts = splitTextNicely(text, firstChunkChars: fullBudget, subsequentChunkChars: fullBudget)
                for (idx, chunk) in parts.enumerated() {
                    let partBlock = EPUBBlock.paragraph(id: "\(id)-s\(idx)", text: chunk)
                    let partH = heightForBlock(partBlock, isTopOfPage: currentBlocks.isEmpty)
                    if !currentBlocks.isEmpty && currentHeight + partH > maxHeight {
                        flushPage()
                    }
                    currentBlocks.append(partBlock)
                    currentHeight += heightForBlock(partBlock, isTopOfPage: currentBlocks.count == 1)
                }
            } else {
                currentBlocks.append(block)
                currentHeight += heightForBlock(block, isTopOfPage: currentBlocks.count == 1)
            }
        }
        flushPage()

        if pages.isEmpty {
            pages.append(ReaderPage(id: "bch\(chapter.index)-empty", pageIndex: 0, blocks: []))
        }
        return pages
    }

    private static func splitTextNicely(
        _ text: String,
        firstChunkChars: Int,
        subsequentChunkChars: Int
    ) -> [String] {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }

        var chunks: [String] = []
        var currentWords: [String] = []
        var currentLen = 0
        var budget = firstChunkChars

        for word in words {
            let addedLen = currentWords.isEmpty ? word.count : (word.count + 1)
            if currentLen + addedLen > budget && !currentWords.isEmpty {
                // Prefer ending near a sentence boundary if one sits within the last 30% of the chunk
                let minBacktrack = max(1, Int(Double(currentWords.count) * 0.68))
                var sentenceBreakIdx: Int? = nil
                for i in stride(from: currentWords.count - 1, through: minBacktrack, by: -1) {
                    if let lastChar = currentWords[i].last, ".!?\"”’".contains(lastChar) {
                        sentenceBreakIdx = i
                        break
                    }
                }

                if let breakIdx = sentenceBreakIdx, breakIdx < currentWords.count - 1 {
                    chunks.append(currentWords[0...breakIdx].joined(separator: " "))
                    let leftover = Array(currentWords[(breakIdx + 1)...])
                    currentWords = leftover + [word]
                    currentLen = currentWords.joined(separator: " ").count
                } else {
                    chunks.append(currentWords.joined(separator: " "))
                    currentWords = [word]
                    currentLen = word.count
                }
                budget = subsequentChunkChars
            } else {
                currentWords.append(word)
                currentLen += addedLen
            }
        }
        if !currentWords.isEmpty {
            chunks.append(currentWords.joined(separator: " "))
        }
        return chunks
    }
}

// MARK: - Animatable Two-Stage 3D Turning Leaf View

private struct BookTurningLeafView: View, Animatable {
    let turn: ActiveBookTurn
    var progress: Double
    let pageWidth: CGFloat
    let gutterWidth: CGFloat
    let spreadHeight: CGFloat
    let bookTitle: String
    let theme: SeekerTheme
    let font: SeekerFont
    let fontSize: Double
    let lineSpacing: Double
    let paperGrain: Double
    let shadowIntensity: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let clamped = min(max(progress, 0.0), 1.0)

        if turn.isTwoPage {
            twoPageTurnBody(clamped: clamped)
        } else {
            singlePageTurnBody(clamped: clamped)
        }
    }

    @ViewBuilder
    private func twoPageTurnBody(clamped: Double) -> some View {
        let isFirstHalf = clamped < 0.5
        let halfProgress = isFirstHalf ? (clamped * 2.0) : ((clamped - 0.5) * 2.0)
        let shadowScale = max(0.25, shadowIntensity)

        if turn.forward {
            if isFirstHalf {
                // Phase 1: Old right leaf lifts from right edge toward center spine (0° -> -90°)
                let angle = -90.0 * halfProgress
                let leafShade = 0.24 * shadowScale * halfProgress
                let castWidth = max(12, pageWidth * 0.28 * (1.0 - halfProgress * 0.55))

                ZStack(alignment: .leading) {
                    // Soft cast shadow falling onto the newly revealed right page underneath
                    HStack(spacing: 0) {
                        Color.clear.frame(width: pageWidth + gutterWidth)
                        LinearGradient(
                            colors: [
                                Color.black.opacity(0.26 * shadowScale * (1.0 - halfProgress * 0.4)),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: castWidth, height: spreadHeight)
                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 0) {
                        Color.clear.frame(width: pageWidth + gutterWidth)
                        BookPageFaceView(
                            page: turn.oldRightPage,
                            pageNumber: turn.oldRightNum,
                            isLeftPage: false,
                            isSinglePage: false,
                            bookTitle: bookTitle,
                            chapterTitle: turn.oldChapterTitle,
                            theme: theme,
                            font: font,
                            fontSize: fontSize,
                            lineSpacing: lineSpacing,
                            paperGrain: paperGrain,
                            shadowIntensity: shadowIntensity,
                            interactive: false
                        )
                        .overlay(
                            LinearGradient(
                                colors: [
                                    Color.black.opacity(leafShade * 0.45),
                                    Color.white.opacity(0.05 * halfProgress),
                                    Color.black.opacity(leafShade)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: pageWidth, height: spreadHeight)
                        .overlay(Rectangle().stroke(theme.border.opacity(0.5), lineWidth: 0.6))
                        .rotation3DEffect(
                            .degrees(angle),
                            axis: (x: 0, y: 1, z: 0),
                            anchor: .leading,
                            perspective: 0.36
                        )
                        .shadow(color: .black.opacity(0.32 * shadowScale * halfProgress), radius: 14, x: -8, y: 2)
                    }
                }
            } else {
                // Phase 2: New left leaf settles from spine down onto left stack (+90° -> 0°) — never mirrored!
                let angle = 90.0 * (1.0 - halfProgress)
                let remain = 1.0 - halfProgress
                let leafShade = 0.24 * shadowScale * remain
                let castWidth = max(12, pageWidth * 0.26 * remain)

                ZStack(alignment: .trailing) {
                    // Soft cast shadow shrinking on the old left page underneath
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.black.opacity(0.24 * shadowScale * remain)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: castWidth, height: spreadHeight)
                        Color.clear.frame(width: pageWidth + gutterWidth)
                    }

                    HStack(spacing: 0) {
                        BookPageFaceView(
                            page: turn.newLeftPage,
                            pageNumber: turn.newLeftNum,
                            isLeftPage: true,
                            isSinglePage: false,
                            bookTitle: bookTitle,
                            chapterTitle: turn.newChapterTitle,
                            theme: theme,
                            font: font,
                            fontSize: fontSize,
                            lineSpacing: lineSpacing,
                            paperGrain: paperGrain,
                            shadowIntensity: shadowIntensity,
                            interactive: false
                        )
                        .overlay(
                            LinearGradient(
                                colors: [
                                    Color.black.opacity(leafShade),
                                    Color.white.opacity(0.05 * remain),
                                    Color.black.opacity(leafShade * 0.45)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: pageWidth, height: spreadHeight)
                        .overlay(Rectangle().stroke(theme.border.opacity(0.5), lineWidth: 0.6))
                        .rotation3DEffect(
                            .degrees(angle),
                            axis: (x: 0, y: 1, z: 0),
                            anchor: .trailing,
                            perspective: 0.36
                        )
                        .shadow(color: .black.opacity(0.30 * shadowScale * remain), radius: 14, x: 8, y: 2)
                        Color.clear.frame(width: pageWidth + gutterWidth)
                    }
                }
            }
        } else {
            // Backward two-page turn (symmetric mirror of forward)
            if isFirstHalf {
                // Phase 1: Old left leaf lifts from left edge toward center spine (0° -> +90°)
                let angle = 90.0 * halfProgress
                let leafShade = 0.24 * shadowScale * halfProgress
                let castWidth = max(12, pageWidth * 0.28 * (1.0 - halfProgress * 0.55))

                ZStack(alignment: .trailing) {
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.black.opacity(0.26 * shadowScale * (1.0 - halfProgress * 0.4))
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: castWidth, height: spreadHeight)
                        Color.clear.frame(width: pageWidth + gutterWidth)
                    }

                    HStack(spacing: 0) {
                        BookPageFaceView(
                            page: turn.oldLeftPage,
                            pageNumber: turn.oldLeftNum,
                            isLeftPage: true,
                            isSinglePage: false,
                            bookTitle: bookTitle,
                            chapterTitle: turn.oldChapterTitle,
                            theme: theme,
                            font: font,
                            fontSize: fontSize,
                            lineSpacing: lineSpacing,
                            paperGrain: paperGrain,
                            shadowIntensity: shadowIntensity,
                            interactive: false
                        )
                        .overlay(
                            LinearGradient(
                                colors: [
                                    Color.black.opacity(leafShade),
                                    Color.white.opacity(0.05 * halfProgress),
                                    Color.black.opacity(leafShade * 0.45)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: pageWidth, height: spreadHeight)
                        .overlay(Rectangle().stroke(theme.border.opacity(0.5), lineWidth: 0.6))
                        .rotation3DEffect(
                            .degrees(angle),
                            axis: (x: 0, y: 1, z: 0),
                            anchor: .trailing,
                            perspective: 0.36
                        )
                        .shadow(color: .black.opacity(0.32 * shadowScale * halfProgress), radius: 14, x: 8, y: 2)
                        Color.clear.frame(width: pageWidth + gutterWidth)
                    }
                }
            } else {
                // Phase 2: New right leaf settles from spine down onto right stack (-90° -> 0°)
                let angle = -90.0 * (1.0 - halfProgress)
                let remain = 1.0 - halfProgress
                let leafShade = 0.24 * shadowScale * remain
                let castWidth = max(12, pageWidth * 0.26 * remain)

                ZStack(alignment: .leading) {
                    HStack(spacing: 0) {
                        Color.clear.frame(width: pageWidth + gutterWidth)
                        LinearGradient(
                            colors: [
                                Color.black.opacity(0.24 * shadowScale * remain),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: castWidth, height: spreadHeight)
                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 0) {
                        Color.clear.frame(width: pageWidth + gutterWidth)
                        BookPageFaceView(
                            page: turn.newRightPage,
                            pageNumber: turn.newRightNum,
                            isLeftPage: false,
                            isSinglePage: false,
                            bookTitle: bookTitle,
                            chapterTitle: turn.newChapterTitle,
                            theme: theme,
                            font: font,
                            fontSize: fontSize,
                            lineSpacing: lineSpacing,
                            paperGrain: paperGrain,
                            shadowIntensity: shadowIntensity,
                            interactive: false
                        )
                        .overlay(
                            LinearGradient(
                                colors: [
                                    Color.black.opacity(leafShade * 0.45),
                                    Color.white.opacity(0.05 * remain),
                                    Color.black.opacity(leafShade)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: pageWidth, height: spreadHeight)
                        .overlay(Rectangle().stroke(theme.border.opacity(0.5), lineWidth: 0.6))
                        .rotation3DEffect(
                            .degrees(angle),
                            axis: (x: 0, y: 1, z: 0),
                            anchor: .leading,
                            perspective: 0.36
                        )
                        .shadow(color: .black.opacity(0.30 * shadowScale * remain), radius: 14, x: -8, y: 2)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func singlePageTurnBody(clamped: Double) -> some View {
        let shadowScale = max(0.25, shadowIntensity)
        if turn.forward {
            // Departing sheet turns smoothly left around binding edge (0° -> -92°)
            let angle = -92.0 * clamped
            let fade = clamped > 0.85 ? max(0, (1.0 - clamped) / 0.15) : 1.0
            BookPageFaceView(
                page: turn.oldLeftPage,
                pageNumber: turn.oldLeftNum,
                isLeftPage: false,
                isSinglePage: true,
                bookTitle: bookTitle,
                chapterTitle: turn.oldChapterTitle,
                theme: theme,
                font: font,
                fontSize: fontSize,
                lineSpacing: lineSpacing,
                paperGrain: paperGrain,
                shadowIntensity: shadowIntensity,
                interactive: false
            )
            .overlay(Color.black.opacity(0.22 * shadowScale * clamped))
            .frame(width: pageWidth, height: spreadHeight)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .rotation3DEffect(
                .degrees(angle),
                axis: (x: 0, y: 1, z: 0),
                anchor: .leading,
                perspective: 0.34
            )
            .opacity(fade)
            .shadow(color: .black.opacity(0.30 * shadowScale * clamped), radius: 16, x: 8)
        } else {
            // Arriving sheet sweeps in smoothly from the left spine (-92° -> 0°)
            let remain = 1.0 - clamped
            let angle = -92.0 * remain
            let fade = clamped < 0.15 ? clamped / 0.15 : 1.0
            BookPageFaceView(
                page: turn.newLeftPage,
                pageNumber: turn.newLeftNum,
                isLeftPage: false,
                isSinglePage: true,
                bookTitle: bookTitle,
                chapterTitle: turn.newChapterTitle,
                theme: theme,
                font: font,
                fontSize: fontSize,
                lineSpacing: lineSpacing,
                paperGrain: paperGrain,
                shadowIntensity: shadowIntensity,
                interactive: false
            )
            .overlay(Color.black.opacity(0.22 * shadowScale * remain))
            .frame(width: pageWidth, height: spreadHeight)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .rotation3DEffect(
                .degrees(angle),
                axis: (x: 0, y: 1, z: 0),
                anchor: .leading,
                perspective: 0.34
            )
            .opacity(fade)
            .shadow(color: .black.opacity(0.30 * shadowScale * remain), radius: 16, x: 8)
        }
    }
}

// MARK: - Matte Book Page Face with Page Arch Lighting & Refined Typography

private struct BookPageFaceView: View {
    let page: ReaderPage?
    let pageNumber: Int
    let isLeftPage: Bool
    let isSinglePage: Bool
    let bookTitle: String
    let chapterTitle: String
    let theme: SeekerTheme
    let font: SeekerFont
    let fontSize: Double
    let lineSpacing: Double
    let paperGrain: Double
    let shadowIntensity: Double
    let interactive: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let innerMargin = max(26, min(46, w * 0.082))
            let outerMargin = max(26, min(48, w * 0.086))
            let leftPad = isSinglePage ? outerMargin : (isLeftPage ? outerMargin : innerMargin)
            let rightPad = isSinglePage ? outerMargin : (isLeftPage ? innerMargin : outerMargin)

            ZStack {
                // 1. Matte Book Paper Base
                theme.paper

                // 2. Subtle Organic Paper Fiber Texture
                if paperGrain > 0.02 {
                    Image(nsImage: PaperGrainTexture.einkMatte)
                        .resizable(resizingMode: .tile)
                        .opacity(theme.isDark ? paperGrain * 0.045 : paperGrain * 0.07)
                        .blendMode(theme.isDark ? .screen : .softLight)
                        .allowsHitTesting(false)
                }

                // 3. Curved Bound-Sheet Arch Light & Spine Shadow Gradient
                pageArchLightingOverlay
                    .allowsHitTesting(false)

                // 4. Refined Book Page Layout (Running Header, Body, Folio)
                VStack(alignment: .leading, spacing: 0) {
                    // Running Header
                    runningHeader
                        .padding(.bottom, 14)

                    // Body Content
                    if let page, !page.blocks.isEmpty {
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(alignment: .leading, spacing: max(10, fontSize * 0.60)) {
                                ForEach(Array(page.blocks.enumerated()), id: \.element.id) { idx, block in
                                    renderBookBlock(block, isFirstOnPage: idx == 0)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .allowsHitTesting(interactive)
                    } else {
                        Spacer()
                        HStack {
                            Spacer()
                            VStack(spacing: 8) {
                                Text("❦")
                                    .font(.system(size: 16, design: .serif))
                                    .foregroundStyle(theme.inkMuted.opacity(0.45))
                                Text("End of Chapter")
                                    .font(font.swiftUIFont(size: 12.5).italic())
                                    .foregroundStyle(theme.inkMuted.opacity(0.62))
                            }
                            Spacer()
                        }
                        Spacer()
                    }

                    Spacer(minLength: 8)

                    // Crisp Folio Page Number Footer
                    folioFooter
                }
                .padding(.leading, leftPad)
                .padding(.trailing, rightPad)
                .padding(.top, 24)
                .padding(.bottom, 20)
            }
        }
    }

    private var pageArchLightingOverlay: some View {
        let s = max(0.15, shadowIntensity)
        let darkFactor = theme.isDark ? 0.55 : 1.0
        let lightFactor = theme.isDark ? 0.035 : 0.14

        if isSinglePage {
            // Subtle left spine curve shadow + right edge soft rolloff
            return LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.14 * s * darkFactor), location: 0.0),
                    .init(color: Color.black.opacity(0.03 * s * darkFactor), location: 0.07),
                    .init(color: Color.white.opacity(lightFactor * s), location: 0.22),
                    .init(color: Color.clear, location: 0.55),
                    .init(color: Color.black.opacity(0.04 * s * darkFactor), location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else if isLeftPage {
            // Left page: outer left rolloff -> soft crest highlight -> shadow dipping right into spine gutter
            return LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.055 * s * darkFactor), location: 0.0),
                    .init(color: Color.clear, location: 0.14),
                    .init(color: Color.white.opacity(lightFactor * s), location: 0.72),
                    .init(color: Color.black.opacity(0.045 * s * darkFactor), location: 0.89),
                    .init(color: Color.black.opacity(0.17 * s * darkFactor), location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else {
            // Right page: shadow dipping left into spine gutter -> soft crest highlight -> outer right rolloff
            return LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.17 * s * darkFactor), location: 0.0),
                    .init(color: Color.black.opacity(0.045 * s * darkFactor), location: 0.11),
                    .init(color: Color.white.opacity(lightFactor * s), location: 0.28),
                    .init(color: Color.clear, location: 0.86),
                    .init(color: Color.black.opacity(0.055 * s * darkFactor), location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }

    private var runningHeader: some View {
        VStack(spacing: 6) {
            HStack {
                if isSinglePage {
                    Text(bookTitle.uppercased())
                        .font(.system(size: 9.5, weight: .medium, design: .serif))
                        .tracking(1.3)
                        .foregroundStyle(theme.inkMuted.opacity(0.75))
                        .lineLimit(1)
                    Spacer(minLength: 12)
                    Text(chapterTitle)
                        .font(.system(size: 10.5, design: .serif).italic())
                        .foregroundStyle(theme.inkMuted.opacity(0.75))
                        .lineLimit(1)
                } else if isLeftPage {
                    Text(bookTitle.uppercased())
                        .font(.system(size: 9.5, weight: .medium, design: .serif))
                        .tracking(1.35)
                        .foregroundStyle(theme.inkMuted.opacity(0.74))
                        .lineLimit(1)
                    Spacer()
                } else {
                    Spacer()
                    Text(chapterTitle)
                        .font(.system(size: 10.5, design: .serif).italic())
                        .foregroundStyle(theme.inkMuted.opacity(0.74))
                        .lineLimit(1)
                }
            }

            Rectangle()
                .fill(theme.border.opacity(0.45))
                .frame(height: 0.5)
        }
    }

    private var folioFooter: some View {
        HStack {
            if isSinglePage {
                Spacer()
                if page != nil {
                    Text("\(pageNumber)")
                        .font(.system(size: 10.5, design: .serif))
                        .foregroundStyle(theme.inkMuted.opacity(0.78))
                }
                Spacer()
            } else if isLeftPage {
                if page != nil {
                    Text("\(pageNumber)")
                        .font(.system(size: 10.5, design: .serif))
                        .foregroundStyle(theme.inkMuted.opacity(0.78))
                }
                Spacer()
            } else {
                Spacer()
                if page != nil {
                    Text("\(pageNumber)")
                        .font(.system(size: 10.5, design: .serif))
                        .foregroundStyle(theme.inkMuted.opacity(0.78))
                }
            }
        }
        .frame(height: 14)
    }

    @ViewBuilder
    private func renderBookBlock(_ block: EPUBBlock, isFirstOnPage: Bool) -> some View {
        let bodySize = max(13.0, fontSize - 0.5)
        let extraLineSpacing = max(3.0, bodySize * (lineSpacing - 1.15))

        switch block {
        case .heading(_, let level, let text, let spans):
            if level == 1 {
                let attr = font.attributedString(
                    for: spans.isEmpty ? [EPUBInlineSpan(text: text)] : spans,
                    size: bodySize * 1.42,
                    baseWeight: .semibold,
                    inkColor: theme.ink,
                    linkColor: theme.accent
                )
                VStack(spacing: 10) {
                    Text(attr)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity)

                    HStack(spacing: 10) {
                        Rectangle()
                            .fill(theme.border.opacity(0.75))
                            .frame(width: 32, height: 0.75)
                        Text("✦")
                            .font(.system(size: 8))
                            .foregroundStyle(theme.inkMuted.opacity(0.65))
                        Rectangle()
                            .fill(theme.border.opacity(0.75))
                            .frame(width: 32, height: 0.75)
                    }
                }
                .padding(.top, isFirstOnPage ? 12 : 20)
                .padding(.bottom, 8)
                .modifier(ConditionalTextSelection(enabled: interactive))
            } else {
                let attr = font.attributedString(
                    for: spans.isEmpty ? [EPUBInlineSpan(text: text)] : spans,
                    size: bodySize * 1.18,
                    baseWeight: .semibold,
                    inkColor: theme.ink,
                    linkColor: theme.accent
                )
                Text(attr)
                    .padding(.top, isFirstOnPage ? 4 : 12)
                    .padding(.bottom, 2)
                    .modifier(ConditionalTextSelection(enabled: interactive))
            }

        case .paragraph(_, let text, let spans):
            let attr = font.attributedString(
                for: spans.isEmpty ? [EPUBInlineSpan(text: text)] : spans,
                size: bodySize,
                inkColor: theme.ink,
                linkColor: theme.accent
            )
            Text(attr)
                .lineSpacing(extraLineSpacing)
                .tracking(0.05)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(ConditionalTextSelection(enabled: interactive))

        case .quote(_, let text, let spans):
            let attr = font.attributedString(
                for: spans.isEmpty ? [EPUBInlineSpan(text: text)] : spans,
                size: max(12.5, bodySize - 0.5),
                baseItalic: true,
                inkColor: theme.inkMuted,
                linkColor: theme.accent
            )
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 1)
                    .fill(theme.inkMuted.opacity(0.42))
                    .frame(width: 2)
                    .padding(.vertical, 3)

                Text(attr)
                    .lineSpacing(extraLineSpacing)
                    .fixedSize(horizontal: false, vertical: true)
                    .modifier(ConditionalTextSelection(enabled: interactive))
            }
            .padding(.leading, 8)
            .padding(.vertical, 3)

        case .divider:
            HStack(spacing: 14) {
                Spacer()
                Text("*   *   *")
                    .font(.system(size: 11, design: .serif))
                    .foregroundStyle(theme.inkMuted.opacity(0.68))
                Spacer()
            }
            .padding(.vertical, 6)
        }
    }
}

private struct ConditionalTextSelection: ViewModifier {
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.textSelection(.enabled)
        } else {
            content
        }
    }
}

// MARK: - Physical Book Craft Components (Boards, Page Edges, Gutter, Headband, Ribbon)

private struct HardcoverBoardsView: View {
    let binding: BookBindingStyle
    let width: CGFloat
    let height: CGFloat
    let isTwoPage: Bool
    let spineCenterOffsetX: CGFloat
    let shadowIntensity: Double
    let isDarkDesk: Bool

    var body: some View {
        let boardShape = RoundedRectangle(cornerRadius: 10)

        ZStack {
            // Hardcover outer boards with tactile cloth/leather weave
            HardcoverTextureCanvas(binding: binding)
                .frame(width: width, height: height)
                .clipShape(boardShape)

            // Recessed hollow-back spine channel behind center gutter
            if isTwoPage {
                LinearGradient(
                    stops: [
                        .init(color: Color.clear, location: 0.0),
                        .init(color: Color.black.opacity(0.26), location: 0.32),
                        .init(color: Color.black.opacity(0.42), location: 0.50),
                        .init(color: Color.black.opacity(0.26), location: 0.68),
                        .init(color: Color.clear, location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 44, height: height)
                .offset(x: spineCenterOffsetX)
            }

            // Subtle blind-debossed inner board lip & top-left rim bevel
            boardShape
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.20), Color.black.opacity(0.36)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.3
                )
                .frame(width: width, height: height)

            // Subtle inner pastedown endpaper rim shadow
            RoundedRectangle(cornerRadius: 7)
                .stroke(Color.black.opacity(0.22), lineWidth: 1)
                .frame(width: width - 14, height: height - 12)
        }
        // Multi-layered realistic desk contact + ambient drop shadow
        .shadow(
            color: Color.black.opacity((isDarkDesk ? 0.56 : 0.34) * shadowIntensity + 0.12),
            radius: 26,
            x: 0,
            y: 15
        )
        .shadow(
            color: Color.black.opacity(0.22 * shadowIntensity + 0.06),
            radius: 6,
            x: 0,
            y: 3
        )
        .allowsHitTesting(false)
    }
}

private struct HardcoverTextureCanvas: View {
    let binding: BookBindingStyle

    var body: some View {
        ZStack {
            LinearGradient(
                colors: binding.coverColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                switch binding {
                case .linenCloth, .forestHardcover:
                    // Fine woven buckram / bookcloth warp-and-weft texture
                    let step: CGFloat = 4.0
                    var x: CGFloat = 0
                    while x < size.width {
                        var vLine = Path()
                        vLine.move(to: CGPoint(x: x, y: 0))
                        vLine.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(vLine, with: .color(Color.white.opacity(0.032)), lineWidth: 0.75)
                        x += step
                    }
                    var y: CGFloat = 0
                    while y < size.height {
                        var hLine = Path()
                        hLine.move(to: CGPoint(x: 0, y: y))
                        hLine.addLine(to: CGPoint(x: size.width, y: y))
                        context.stroke(hLine, with: .color(Color.black.opacity(0.06)), lineWidth: 0.75)
                        y += step
                    }

                case .classicLeather:
                    // Subtle warm leather grain speckles
                    var seed: UInt64 = 0xB00C_C0AE_7E41
                    let count = min(1400, Int((size.width * size.height) / 550))
                    for _ in 0..<count {
                        seed = seed &* 6364136223846793005 &+ 1442695040888963407
                        let rx = CGFloat((seed >> 16) & 0xFFFF) / 65535.0 * size.width
                        seed = seed &* 6364136223846793005 &+ 1442695040888963407
                        let ry = CGFloat((seed >> 16) & 0xFFFF) / 65535.0 * size.height
                        let r: CGFloat = ((seed & 1) == 0) ? 1.1 : 1.6
                        let isLight = ((seed >> 4) & 1) == 0
                        let rect = CGRect(x: rx, y: ry, width: r, height: r)
                        context.fill(
                            Path(ellipseIn: rect),
                            with: .color(isLight ? Color.white.opacity(0.032) : Color.black.opacity(0.065))
                        )
                    }

                case .einkMinimal:
                    // Calm matte archival board micro-grain
                    let step: CGFloat = 6.0
                    var y: CGFloat = 0
                    while y < size.height {
                        var hLine = Path()
                        hLine.move(to: CGPoint(x: 0, y: y))
                        hLine.addLine(to: CGPoint(x: size.width, y: y))
                        context.stroke(hLine, with: .color(Color.white.opacity(0.02)), lineWidth: 0.6)
                        y += step
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }
}

private struct BookPageEdgeStackView: View {
    let isLeft: Bool
    let isDarkTheme: Bool
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)

            // 1. Warm layered cream / ivory paper-block base tone (gracefully muted in dark mode)
            let baseColors: [Color] = isDarkTheme
                ? (isLeft
                    ? [Color(hex: "#21201C"), Color(hex: "#2C2A24"), Color(hex: "#36332C"), Color(hex: "#292722")]
                    : [Color(hex: "#292722"), Color(hex: "#36332C"), Color(hex: "#2C2A24"), Color(hex: "#21201C")])
                : (isLeft
                    ? [Color(hex: "#C8BCA5"), Color(hex: "#DFD5C0"), Color(hex: "#EFE7D6"), Color(hex: "#E2D8C4")]
                    : [Color(hex: "#E2D8C4"), Color(hex: "#EFE7D6"), Color(hex: "#DFD5C0"), Color(hex: "#C8BCA5")])

            context.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: baseColors),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: size.width, y: 0)
                )
            )

            // 2. Soft vertical ambient rolloff at top & bottom of the fore-edge
            context.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color.black.opacity(isDarkTheme ? 0.24 : 0.10), location: 0.0),
                        .init(color: Color.clear, location: 0.12),
                        .init(color: Color.white.opacity(isDarkTheme ? 0.03 : 0.12), location: 0.48),
                        .init(color: Color.clear, location: 0.88),
                        .init(color: Color.black.opacity(isDarkTheme ? 0.28 : 0.13), location: 1.0)
                    ]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )

            // 3. Individual layered paper sheet striations with organic variation
            let spacing: CGFloat = 1.75
            var x: CGFloat = 1.1
            var idx = 0
            while x < size.width - 0.7 {
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: size.height))
                let cadence = idx % 5
                let isHighlight = cadence == 0 || cadence == 2
                let opacity: Double
                if isDarkTheme {
                    opacity = isHighlight ? 0.08 : (cadence == 4 ? 0.34 : 0.20)
                } else {
                    opacity = isHighlight ? 0.42 : (cadence == 4 ? 0.26 : 0.16)
                }
                let strokeColor = isHighlight
                    ? (isDarkTheme ? Color(hex: "#7A7466").opacity(opacity) : Color(hex: "#FFFDF7").opacity(opacity))
                    : (isDarkTheme ? Color.black.opacity(opacity) : Color(hex: "#7D6E55").opacity(opacity))

                context.stroke(line, with: .color(strokeColor), lineWidth: 0.65)
                x += spacing
                idx += 1
            }

            // 4. Crisp shadow right where the top open sheet overhangs the lower bookblock
            let innerShadowW = min(5, size.width)
            let shadowRect = CGRect(
                x: isLeft ? max(0, size.width - innerShadowW) : 0,
                y: 0,
                width: innerShadowW,
                height: size.height
            )
            let shadowColors = isLeft
                ? [Color.clear, Color.black.opacity(isDarkTheme ? 0.34 : 0.20)]
                : [Color.black.opacity(isDarkTheme ? 0.34 : 0.20), Color.clear]
            context.fill(
                Path(shadowRect),
                with: .linearGradient(
                    Gradient(colors: shadowColors),
                    startPoint: CGPoint(x: shadowRect.minX, y: 0),
                    endPoint: CGPoint(x: shadowRect.maxX, y: 0)
                )
            )
        }
        .allowsHitTesting(false)
    }
}

private struct BookSpineGutterView: View {
    let width: CGFloat
    let height: CGFloat
    let theme: SeekerTheme
    let shadowIntensity: Double

    var body: some View {
        let s = max(0.2, shadowIntensity)
        let darkFactor = theme.isDark ? 0.85 : 1.0

        ZStack {
            theme.paper

            // Soft curved center spine trough shading
            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.06 * s * darkFactor), location: 0.0),
                    .init(color: Color.black.opacity(0.18 * s * darkFactor), location: 0.30),
                    .init(color: Color.black.opacity(0.36 * s * darkFactor), location: 0.50),
                    .init(color: Color.black.opacity(0.18 * s * darkFactor), location: 0.70),
                    .init(color: Color.black.opacity(0.06 * s * darkFactor), location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            // Fine sewn-spine center crease line
            Rectangle()
                .fill(Color.black.opacity(0.28 * s + 0.08))
                .frame(width: 0.9)
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
    }
}

private struct SpineHeadbandView: View {
    let accentColor: Color
    let foilColor: Color

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(accentColor.opacity(0.88)))

            // Classic woven two-tone silk headband stripes
            var x: CGFloat = 2
            while x < size.width - 1 {
                var stripe = Path()
                stripe.move(to: CGPoint(x: x, y: 0))
                stripe.addLine(to: CGPoint(x: x + 1.5, y: size.height))
                context.stroke(stripe, with: .color(foilColor.opacity(0.72)), lineWidth: 1.4)
                x += 4.2
            }

            // Center depth crease
            context.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [
                        Color.black.opacity(0.25),
                        Color.clear,
                        Color.black.opacity(0.38),
                        Color.clear,
                        Color.black.opacity(0.25)
                    ]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: size.width, y: 0)
                )
            )
        }
        .frame(width: 24, height: 4.5)
        .clipShape(Capsule())
    }
}

private struct WovenRibbonShapeView: View {
    let color: Color
    let isActive: Bool
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let shape = RibbonBookmarkShape()
        ZStack {
            // Base silk ribbon fill
            shape
                .fill(
                    LinearGradient(
                        colors: [
                            color.opacity(isActive ? 0.96 : 0.34),
                            color.opacity(isActive ? 0.84 : 0.26),
                            color.opacity(isActive ? 0.94 : 0.32)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            // Diagonal woven twill texture & subtle satin edge sheen
            Canvas { context, size in
                let step: CGFloat = 3.2
                var y: CGFloat = -size.width
                while y < size.height + size.width {
                    var twill = Path()
                    twill.move(to: CGPoint(x: 0, y: y))
                    twill.addLine(to: CGPoint(x: size.width, y: y + size.width * 0.55))
                    context.stroke(
                        twill,
                        with: .color(Color.white.opacity(isActive ? 0.11 : 0.06)),
                        lineWidth: 0.7
                    )
                    y += step
                }

                // Subtle stitched selvedge edges
                let leftEdge = CGRect(x: 1.5, y: 0, width: 0.75, height: size.height)
                let rightEdge = CGRect(x: size.width - 2.25, y: 0, width: 0.75, height: size.height)
                context.fill(Path(leftEdge), with: .color(Color.white.opacity(isActive ? 0.22 : 0.10)))
                context.fill(Path(rightEdge), with: .color(Color.black.opacity(isActive ? 0.18 : 0.08)))
            }
            .clipShape(shape)

            // Top anchor shadow tucking into spine
            VStack {
                LinearGradient(
                    colors: [Color.black.opacity(0.32), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 8)
                Spacer()
            }
            .clipShape(shape)
        }
        .frame(width: width, height: height)
        .shadow(color: .black.opacity(isActive ? 0.28 : 0.14), radius: isActive ? 4 : 2, x: 1, y: 3)
    }
}

// MARK: - Silk Ribbon Bookmark Shape

private struct RibbonBookmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - min(9, rect.height * 0.24)))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Book Controls Popover Card

private struct BookControlsCard: View {
    @Bindable var store: SeekerStore
    let onCloseCoverToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                // Full Rich Color Cover Thumbnail in Controls Header
                if let book = store.activeBook {
                    if let coverImg = store.coverImage(for: book) {
                        Image(nsImage: coverImg)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 30, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            .overlay(RoundedRectangle(cornerRadius: 3).stroke(store.theme.border, lineWidth: 0.75))
                    } else {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(LinearGradient(colors: store.bookBindingStyle.coverColors, startPoint: .top, endPoint: .bottom))
                            .frame(width: 30, height: 42)
                            .overlay(RoundedRectangle(cornerRadius: 3).stroke(store.bookBindingStyle.foilColor.opacity(0.45), lineWidth: 0.75))
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.activeBook?.title ?? "Book Controls")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(store.theme.ink)
                        .lineLimit(1)
                    if let author = store.activeBook?.author, !author.isEmpty {
                        Text(author)
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                            .lineLimit(1)
                    }
                }

                Spacer()

                Button {
                    store.showWhimsicalControls = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(store.theme.inkMuted)
                }
                .buttonStyle(.plain)
            }

            Divider()
                .overlay(store.theme.border.opacity(0.5))

            VStack(alignment: .leading, spacing: 5) {
                Text("Binding")
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
                Picker("", selection: $store.bookBindingStyle) {
                    ForEach(BookBindingStyle.allCases) { b in
                        Text(b.rawValue).tag(b)
                    }
                }
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Layout")
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
                Picker("", selection: $store.bookTwoPageSpread) {
                    Text("Two-Page").tag(true)
                    Text("Single Page").tag(false)
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Page Turn Speed")
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
                Picker("", selection: $store.bookFlipDuration) {
                    Text("Crisp").tag(0.30)
                    Text("Natural").tag(0.48)
                    Text("Slow").tag(0.78)
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("Spine Depth & Shadow")
                        .font(.caption2)
                        .foregroundStyle(store.theme.inkMuted)
                    Spacer()
                    Text("\(Int(store.bookShadowIntensity * 100))%")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(store.theme.inkMuted)
                }
                Slider(value: $store.bookShadowIntensity, in: 0.1...1.0)
                    .tint(store.theme.accent)
            }

            Toggle("Page-Turn Sounds", isOn: $store.typewriterSoundEnabled)
                .font(.caption)
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(store.theme.accent)
                .onChange(of: store.typewriterSoundEnabled) { _, _ in store.saveConfig() }

            HStack(spacing: 6) {
                Button(store.isBookCoverClosed ? "Open Book" : "Close Cover") {
                    onCloseCoverToggle()
                }
                .buttonStyle(CompactWhimsicalButtonStyle(theme: store.theme))

                Button(store.isCurrentPageBookmarked ? "Unbookmark" : "Bookmark") {
                    store.toggleBookmarkForCurrentPage()
                }
                .buttonStyle(CompactWhimsicalButtonStyle(theme: store.theme))
            }
        }
        .padding(14)
        .frame(width: 266)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(store.theme.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.32), radius: 18, y: 6)
    }
}
