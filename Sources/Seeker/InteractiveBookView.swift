import SwiftUI
import AppKit

// MARK: - Interactive 3D Physical Book Reader

struct InteractiveBookView: View {
    @Bindable var store: SeekerStore

    @State private var flipAngle: Double = 0
    @State private var isFlipping: Bool = false
    @State private var flipDirection: Int = 1 // +1 forward (right->left), -1 backward (left->right)
    @State private var coverOpenAngle: Double = 0
    @State private var isHoveringCover: Bool = false

    private var pages: [ReaderPage] {
        store.currentChapterPages
    }

    private var leftPageIndex: Int {
        if store.bookTwoPageSpread {
            return (store.currentPageIndex / 2) * 2
        }
        return store.currentPageIndex
    }

    private var rightPageIndex: Int {
        leftPageIndex + 1
    }

    private var progressFraction: Double {
        guard let book = store.activeBook, book.totalChapters > 0 else { return 0.1 }
        return min(max(Double(book.progressPercent) / 100.0, 0.04), 0.96)
    }

    var body: some View {
        ZStack {
            // Calm reading table backdrop
            (store.theme.isDark ? Color(hex: "#121210") : Color(hex: "#D5D0C5"))
                .ignoresSafeArea()

            RadialGradient(
                colors: [Color.white.opacity(store.theme.isDark ? 0.04 : 0.16), Color.black.opacity(0.22)],
                center: .center,
                startRadius: 100,
                endRadius: 680
            )
            .ignoresSafeArea()

            GeometryReader { geo in
                let maxBookW = min(geo.size.width - 110, store.bookTwoPageSpread ? 1040 : 620)
                let maxBookH = min(geo.size.height - 110, 740)

                ZStack {
                    if store.isBookCoverClosed {
                        closedCoverView(width: min(maxBookW * 0.56, 460), height: maxBookH)
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                    } else {
                        openBookSpreadView(width: maxBookW, height: maxBookH)
                            .transition(.scale(scale: 0.96).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Compact Book Controls Panel (when toggled)
            if store.showWhimsicalControls {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        BookControlsCard(store: store)
                            .padding(.trailing, 14)
                            .padding(.bottom, 52)
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onChange(of: store.pageTurnAnimationNonce) { _, _ in
            triggerVisualFlip(direction: store.lastTurnDirection)
        }
    }

    // MARK: - Interactive Closed Hardcover

    private func closedCoverView(width: CGFloat, height: CGFloat) -> some View {
        let binding = store.bookBindingStyle
        return ZStack(alignment: .leading) {
            // Right page block thickness behind cover
            RoundedRectangle(cornerRadius: 8)
                .fill(store.theme.paper)
                .frame(width: width, height: height - 10)
                .offset(x: 12, y: 2)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(store.theme.border, lineWidth: 1)
                        .offset(x: 12, y: 2)
                )

            // Front Hardcover
            ZStack {
                if let book = store.activeBook, let coverImg = store.coverImage(for: book) {
                    Image(nsImage: coverImg)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: width, height: height)
                        .clipped()
                        .saturation(0.86)
                } else {
                    LinearGradient(
                        colors: binding.coverColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    // Embossed inner frame & gold foil title
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(binding.foilColor.opacity(0.45), lineWidth: 1.5)
                        .padding(24)

                    VStack(spacing: 18) {
                        Rectangle()
                            .fill(binding.foilColor.opacity(0.6))
                            .frame(width: 48, height: 1.5)

                        Text(store.activeBook?.title ?? "Untitled Book")
                            .font(store.font.swiftUIFont(size: 30, weight: .bold))
                            .foregroundStyle(binding.foilColor)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)

                        Text(store.activeBook?.author ?? "")
                            .font(store.font.swiftUIFont(size: 16))
                            .foregroundStyle(binding.foilColor.opacity(0.82))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)

                        Rectangle()
                            .fill(binding.foilColor.opacity(0.6))
                            .frame(width: 48, height: 1.5)
                    }
                }

                // Spine crease highlight on left edge
                HStack(spacing: 0) {
                    LinearGradient(
                        colors: [Color.black.opacity(0.35), Color.white.opacity(0.14), Color.black.opacity(0.18), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 28)
                    Spacer()
                }

                // Subtle open prompt at bottom
                VStack {
                    Spacer()
                    Text("Click, drag, or press → to open")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(binding.foilColor.opacity(0.75))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.28))
                        .clipShape(Capsule())
                        .padding(.bottom, 22)
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.black.opacity(0.25), lineWidth: 1))
            .shadow(color: .black.opacity(0.42 * store.bookShadowIntensity + 0.15), radius: 28, x: 10, y: 16)
            .rotation3DEffect(
                .degrees(coverOpenAngle + (isHoveringCover ? -5 : 0)),
                axis: (x: 0, y: 1, z: 0),
                anchor: .leading,
                perspective: 0.45
            )
        }
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.2)) { isHoveringCover = hovering }
        }
        .onTapGesture {
            openCoverAnimated()
        }
        .gesture(
            DragGesture(minimumDistance: 20)
                .onChanged { val in
                    if val.translation.width < 0 {
                        coverOpenAngle = max(-75, Double(val.translation.width) * 0.35)
                    }
                }
                .onEnded { val in
                    if val.translation.width < -55 {
                        openCoverAnimated()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            coverOpenAngle = 0
                        }
                    }
                }
        )
    }

    private func openCoverAnimated() {
        withAnimation(.easeInOut(duration: store.bookFlipDuration)) {
            coverOpenAngle = -92
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + store.bookFlipDuration * 0.72) {
            withAnimation(.easeOut(duration: 0.2)) {
                store.isBookCoverClosed = false
            }
            coverOpenAngle = 0
        }
    }

    // MARK: - Open Book Spread with 3D Flipping Leaf

    private func openBookSpreadView(width: CGFloat, height: CGFloat) -> some View {
        let binding = store.bookBindingStyle
        let leftStack = max(4, CGFloat(progressFraction) * 14)
        let rightStack = max(4, CGFloat(1.0 - progressFraction) * 14)

        return ZStack {
            // Hardcover outer boards behind pages
            RoundedRectangle(cornerRadius: 10)
                .fill(LinearGradient(colors: binding.coverColors, startPoint: .top, endPoint: .bottom))
                .frame(width: width + 22, height: height + 18)
                .shadow(color: .black.opacity(0.40 * store.bookShadowIntensity + 0.12), radius: 30, y: 16)

            // Left & Right layered paper-edge stacks
            HStack(spacing: 0) {
                paperEdgeStack(thickness: leftStack, isLeft: true, height: height - 4)
                Spacer()
                paperEdgeStack(thickness: rightStack, isLeft: false, height: height - 4)
            }
            .frame(width: width + leftStack + rightStack)

            // Open Pages Container
            ZStack {
                if store.bookTwoPageSpread {
                    HStack(spacing: 0) {
                        bookPageFace(pageIndex: leftPageIndex, isLeftPage: true)
                            .frame(width: width / 2, height: height)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                flipPrevious()
                            }

                        bookPageFace(pageIndex: rightPageIndex, isLeftPage: false)
                            .frame(width: width / 2, height: height)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                flipNext()
                            }
                    }

                    // Center Spine Gutter Shadow
                    HStack(spacing: 0) {
                        Spacer()
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.black.opacity(0.16 * store.bookShadowIntensity),
                                Color.black.opacity(0.28 * store.bookShadowIntensity),
                                Color.black.opacity(0.14 * store.bookShadowIntensity),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 44)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                } else {
                    // Single-page physical sheet
                    bookPageFace(pageIndex: leftPageIndex, isLeftPage: false)
                        .frame(width: width, height: height)
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            if location.x < width * 0.35 {
                                flipPrevious()
                            } else {
                                flipNext()
                            }
                        }
                }

                // Animated 3D Flipping Leaf Overlay
                if isFlipping {
                    let leafWidth = store.bookTwoPageSpread ? width / 2 : width
                    let anchor: UnitPoint = flipDirection > 0 ? .leading : .trailing
                    let xOffset: CGFloat = store.bookTwoPageSpread
                        ? (flipDirection > 0 ? leafWidth / 2 : -leafWidth / 2)
                        : 0

                    ZStack {
                        store.theme.paper
                        // Dynamic light/shadow across the turning page
                        LinearGradient(
                            colors: [
                                Color.black.opacity(0.18 * store.bookShadowIntensity),
                                Color.white.opacity(0.08),
                                Color.black.opacity(0.12 * store.bookShadowIntensity)
                            ],
                            startPoint: flipDirection > 0 ? .leading : .trailing,
                            endPoint: flipDirection > 0 ? .trailing : .leading
                        )
                    }
                    .frame(width: leafWidth, height: height)
                    .overlay(Rectangle().stroke(store.theme.border.opacity(0.7), lineWidth: 0.75))
                    .shadow(color: .black.opacity(0.28 * store.bookShadowIntensity), radius: 16, x: flipDirection > 0 ? -8 : 8, y: 4)
                    .rotation3DEffect(
                        .degrees(flipAngle),
                        axis: (x: 0, y: 1, z: 0),
                        anchor: anchor,
                        perspective: 0.42
                    )
                    .offset(x: xOffset)
                    .allowsHitTesting(false)
                }

                // Physical Silk Bookmark Ribbon at Top Spine
                VStack {
                    HStack {
                        if store.bookTwoPageSpread { Spacer() }
                        Button {
                            store.toggleBookmarkForCurrentPage()
                        } label: {
                            RibbonBookmarkShape()
                                .fill(store.isCurrentPageBookmarked
                                      ? binding.ribbonColor
                                      : binding.ribbonColor.opacity(0.22))
                                .frame(width: 22, height: store.isCurrentPageBookmarked ? 64 : 30)
                                .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
                        }
                        .buttonStyle(.plain)
                        .help(store.isCurrentPageBookmarked ? "Remove Bookmark (⌘D)" : "Bookmark This Page (⌘D)")
                        .padding(.leading, store.bookTwoPageSpread ? 0 : 28)
                        Spacer()
                    }
                    Spacer()
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
            .gesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { val in
                        if val.translation.width < -45 {
                            flipNext()
                        } else if val.translation.width > 45 {
                            flipPrevious()
                        }
                    }
            )
        }
    }

    private func paperEdgeStack(thickness: CGFloat, isLeft: Bool, height: CGFloat) -> some View {
        ZStack {
            Rectangle()
                .fill(store.theme.surface)
                .frame(width: thickness, height: height)
            // Subtle horizontal page-edge lines
            HStack(spacing: 2) {
                ForEach(0..<max(1, Int(thickness / 3)), id: \.self) { _ in
                    Rectangle()
                        .fill(store.theme.border.opacity(0.7))
                        .frame(width: 0.8)
                }
            }
            .frame(width: thickness, height: height)
        }
    }

    private func bookPageFace(pageIndex: Int, isLeftPage: Bool) -> some View {
        let page: ReaderPage? = pages.indices.contains(pageIndex) ? pages[pageIndex] : nil
        return ZStack {
            store.theme.paper

            VStack(alignment: .leading, spacing: store.fontSize * 0.58) {
                // Running header
                HStack {
                    if isLeftPage {
                        Text(store.activeBook?.title ?? "")
                            .font(.system(size: 10, design: .serif))
                            .foregroundStyle(store.theme.inkMuted)
                            .lineLimit(1)
                        Spacer()
                    } else {
                        Spacer()
                        Text(store.currentChapter?.title ?? "")
                            .font(.system(size: 10, design: .serif))
                            .foregroundStyle(store.theme.inkMuted)
                            .lineLimit(1)
                    }
                }
                .padding(.bottom, 6)

                if let page {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: store.fontSize * 0.55) {
                            ForEach(page.blocks) { block in
                                renderBookBlock(block)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    Spacer()
                    HStack {
                        Spacer()
                        Text("— End of Chapter —")
                            .font(store.font.swiftUIFont(size: 13).italic())
                            .foregroundStyle(store.theme.inkMuted.opacity(0.65))
                        Spacer()
                    }
                    Spacer()
                }

                Spacer(minLength: 4)

                // Page number footer
                HStack {
                    if isLeftPage {
                        Text("\(pageIndex + 1)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(store.theme.inkMuted)
                        Spacer()
                    } else {
                        Spacer()
                        if page != nil {
                            Text("\(pageIndex + 1)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)
                        }
                    }
                }
            }
            .padding(.horizontal, 34)
            .padding(.vertical, 26)
        }
    }

    @ViewBuilder
    private func renderBookBlock(_ block: EPUBBlock) -> some View {
        switch block {
        case .heading(_, let level, let text):
            Text(text)
                .font(store.font.swiftUIFont(
                    size: level == 1 ? store.fontSize * 1.32 : store.fontSize * 1.14,
                    weight: .bold
                ))
                .foregroundStyle(store.theme.ink)
                .padding(.top, 6)
        case .paragraph(_, let text):
            Text(text)
                .font(store.font.swiftUIFont(size: max(13, store.fontSize - 1)))
                .foregroundStyle(store.theme.ink)
                .lineSpacing(store.fontSize * (store.lineSpacing - 1.12))
        case .quote(_, let text):
            HStack(alignment: .top, spacing: 10) {
                Rectangle().fill(store.theme.border).frame(width: 2)
                Text(text)
                    .font(store.font.swiftUIFont(size: max(13, store.fontSize - 1)).italic())
                    .foregroundStyle(store.theme.inkMuted)
                    .lineSpacing(store.fontSize * (store.lineSpacing - 1.12))
            }
        case .divider:
            HStack {
                Spacer()
                Text("•  •  •")
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
                Spacer()
            }
            .padding(.vertical, 4)
        }
    }

    private func flipNext() {
        let step = store.bookTwoPageSpread ? 2 : 1
        store.nextPage(step: step)
    }

    private func flipPrevious() {
        let step = store.bookTwoPageSpread ? 2 : 1
        store.previousPage(step: step)
    }

    private func triggerVisualFlip(direction: Int) {
        flipDirection = direction
        flipAngle = 0
        isFlipping = true

        withAnimation(.easeInOut(duration: store.bookFlipDuration)) {
            flipAngle = direction > 0 ? -176 : 176
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + store.bookFlipDuration) {
            isFlipping = false
            flipAngle = 0
        }
    }
}

// MARK: - Silk Ribbon Bookmark Shape

private struct RibbonBookmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - 10))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Book Controls Popover Card

private struct BookControlsCard: View {
    @Bindable var store: SeekerStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Book Controls", systemImage: "book.pages")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(store.theme.ink)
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
                Text("Page Flip Speed")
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

            HStack(spacing: 6) {
                Button(store.isBookCoverClosed ? "Open Book" : "Close Cover") {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        store.isBookCoverClosed.toggle()
                    }
                }
                .buttonStyle(CompactWhimsicalButtonStyle(theme: store.theme))

                Button(store.isCurrentPageBookmarked ? "Unbookmark" : "Bookmark") {
                    store.toggleBookmarkForCurrentPage()
                }
                .buttonStyle(CompactWhimsicalButtonStyle(theme: store.theme))
            }
        }
        .padding(14)
        .frame(width: 256)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(store.theme.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.32), radius: 18, y: 6)
    }
}
