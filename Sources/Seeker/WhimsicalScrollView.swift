import SwiftUI
import AppKit

// MARK: - Whimsical Draggable Parchment Scroll Editor

struct WhimsicalScrollView: View {
    @Bindable var store: SeekerStore
    @State private var rollVisualPhase: CGFloat = 0
    @State private var pendingScrollDelta: CGFloat = 0
    @State private var scrollToEdgeTrigger: Int = 0
    @State private var scrollToEdgeBottom: Bool = false
    @State private var isDraggingRoll: Bool = false

    private var scrollTheme: SeekerTheme {
        store.scrollPaperStyle.asSeekerTheme
    }

    var body: some View {
        ZStack {
            // Cozy desk surface behind the parchment scroll
            store.scrollPaperStyle.deskColor
                .ignoresSafeArea()

            // Subtle warm spotlight on desk
            RadialGradient(
                colors: [Color.white.opacity(0.06), Color.black.opacity(0.35)],
                center: .center,
                startRadius: 120,
                endRadius: 680
            )
            .ignoresSafeArea()

            GeometryReader { geo in
                let scrollWidth = min(max(store.columnWidth + 130, 560), geo.size.width - 96)
                let rollerWidth = scrollWidth + 56

                VStack(spacing: 0) {
                    Spacer(minLength: 18)

                    // Top Wooden Roller (draggable!)
                    ScrollRollerBar(
                        width: rollerWidth,
                        finish: store.scrollRollerFinish,
                        phase: rollVisualPhase,
                        isTop: true
                    )
                    .gesture(scrollDragGesture)
                    .help("Drag up or down to roll the parchment scroll")

                    // Parchment Body
                    ZStack {
                        // Base parchment color
                        store.scrollPaperStyle.paperColor

                        // Optional Ruling (Blank / Ruled / Dots)
                        if store.scrollRuling != .blank {
                            ScrollRulingOverlay(
                                ruling: store.scrollRuling,
                                lineSpacing: CGFloat(store.fontSize * store.lineSpacing),
                                phaseOffset: rollVisualPhase,
                                inkColor: scrollTheme.inkMuted.opacity(0.18)
                            )
                            .allowsHitTesting(false)
                        }

                        // Aged parchment edge vignette
                        if store.scrollAgeVignette > 0.02 {
                            LinearGradient(
                                colors: [
                                    store.scrollPaperStyle.edgeTint.opacity(0.42 * store.scrollAgeVignette),
                                    Color.clear,
                                    Color.clear,
                                    store.scrollPaperStyle.edgeTint.opacity(0.42 * store.scrollAgeVignette)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .allowsHitTesting(false)
                        }

                        // Editable Live-Markdown Scroll Text Area
                        ScrollableParchmentTextView(
                            text: Binding(
                                get: { store.editorText },
                                set: { store.editorDidChange($0) }
                            ),
                            theme: scrollTheme,
                            font: store.font,
                            fontSize: store.fontSize,
                            lineSpacing: store.lineSpacing,
                            focusTrigger: store.editorFocusTrigger,
                            scrollToLine: $store.scrollToLineTrigger,
                            pendingScrollDelta: $pendingScrollDelta,
                            scrollToEdgeTrigger: scrollToEdgeTrigger,
                            scrollToEdgeBottom: scrollToEdgeBottom,
                            onScrollPhaseChanged: { y in
                                rollVisualPhase = y
                            }
                        )

                        // Left & Right Draggable Parchment Grip Margins
                        HStack {
                            Color.clear
                                .frame(width: 44)
                                .contentShape(Rectangle())
                                .gesture(scrollDragGesture)
                                .onHover { inside in
                                    if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
                                }
                            Spacer()
                            Color.clear
                                .frame(width: 44)
                                .contentShape(Rectangle())
                                .gesture(scrollDragGesture)
                                .onHover { inside in
                                    if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
                                }
                        }

                        // Top & Bottom Roller Curl Shadows cast onto the parchment
                        VStack {
                            LinearGradient(
                                colors: [Color.black.opacity(0.28), Color.black.opacity(0.06), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 28)
                            Spacer()
                            LinearGradient(
                                colors: [Color.clear, Color.black.opacity(0.06), Color.black.opacity(0.28)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 28)
                        }
                        .allowsHitTesting(false)
                    }
                    .frame(width: scrollWidth)
                    .overlay(
                        Rectangle()
                            .stroke(store.scrollPaperStyle.edgeTint.opacity(0.55), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 22, y: 8)

                    // Bottom Wooden Roller (draggable!)
                    ScrollRollerBar(
                        width: rollerWidth,
                        finish: store.scrollRollerFinish,
                        phase: -rollVisualPhase,
                        isTop: false
                    )
                    .gesture(scrollDragGesture)
                    .help("Drag up or down to unroll fresh parchment or return to earlier writing")

                    Spacer(minLength: 20)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Compact Scroll Controls Panel (when toggled)
            if store.showWhimsicalControls {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        ScrollControlsCard(
                            store: store,
                            onRollTop: {
                                scrollToEdgeBottom = false
                                scrollToEdgeTrigger += 1
                            },
                            onUnrollFresh: {
                                scrollToEdgeBottom = true
                                scrollToEdgeTrigger += 1
                            }
                        )
                        .padding(.trailing, 14)
                        .padding(.bottom, 52)
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var scrollDragGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                isDraggingRoll = true
                // Natural scroll: dragging up reveals newer/lower parchment, dragging down pulls back earlier text
                let delta = -value.translation.height * 0.22
                pendingScrollDelta = delta
                rollVisualPhase += delta
            }
            .onEnded { _ in
                isDraggingRoll = false
                pendingScrollDelta = 0
            }
    }
}

// MARK: - Wooden / Brass Scroll Roller Graphic

private struct ScrollRollerBar: View {
    let width: CGFloat
    let finish: ScrollRollerFinish
    let phase: CGFloat
    let isTop: Bool

    var body: some View {
        HStack(spacing: 0) {
            // Left Finial Knob
            finialCap(isLeft: true)

            // Main Cylindrical Wooden Rod
            ZStack {
                RoundedRectangle(cornerRadius: 11)
                    .fill(
                        LinearGradient(
                            colors: finish.woodColors,
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: max(200, width - 52), height: 26)

                // Subtle moving specular wood highlight that reacts as you roll
                let bandOffset = sin(phase * 0.04) * 3.5
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.14))
                    .frame(width: max(180, width - 70), height: 4)
                    .offset(y: -5 + bandOffset)

                // Brass / metal collar rings near ends
                HStack {
                    metalCollar
                        .padding(.leading, 12)
                    Spacer()
                    metalCollar
                        .padding(.trailing, 12)
                }
                .frame(width: max(200, width - 52))
            }
            .shadow(color: .black.opacity(0.45), radius: 8, y: isTop ? 4 : -2)

            // Right Finial Knob
            finialCap(isLeft: false)
        }
        .contentShape(Rectangle())
    }

    private var metalCollar: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(
                LinearGradient(
                    colors: finish.finialColors,
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 9, height: 28)
    }

    private func finialCap(isLeft: Bool) -> some View {
        HStack(spacing: 0) {
            if isLeft {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: finish.finialColors,
                            center: .topLeading,
                            startRadius: 2,
                            endRadius: 16
                        )
                    )
                    .frame(width: 18, height: 18)
                RoundedRectangle(cornerRadius: 3)
                    .fill(LinearGradient(colors: finish.finialColors, startPoint: .top, endPoint: .bottom))
                    .frame(width: 10, height: 14)
            } else {
                RoundedRectangle(cornerRadius: 3)
                    .fill(LinearGradient(colors: finish.finialColors, startPoint: .top, endPoint: .bottom))
                    .frame(width: 10, height: 14)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: finish.finialColors,
                            center: .topLeading,
                            startRadius: 2,
                            endRadius: 16
                        )
                    )
                    .frame(width: 18, height: 18)
            }
        }
    }
}

// MARK: - Parchment Ruling Overlay

private struct ScrollRulingOverlay: View {
    let ruling: ScrollRuling
    let lineSpacing: CGFloat
    let phaseOffset: CGFloat
    let inkColor: Color

    var body: some View {
        Canvas { ctx, size in
            let step = max(24, lineSpacing)
            let shift = -(phaseOffset.truncatingRemainder(dividingBy: step))

            switch ruling {
            case .blank:
                break
            case .lined:
                var y = shift + 48
                while y < size.height {
                    var path = Path()
                    path.move(to: CGPoint(x: 48, y: y))
                    path.addLine(to: CGPoint(x: size.width - 48, y: y))
                    ctx.stroke(path, with: .color(inkColor), lineWidth: 0.75)
                    y += step
                }
            case .dotted:
                var y = shift + 48
                while y < size.height {
                    var x: CGFloat = 52
                    while x < size.width - 48 {
                        let dot = CGRect(x: x - 1, y: y - 1, width: 2, height: 2)
                        ctx.fill(Path(ellipseIn: dot), with: .color(inkColor))
                        x += 22
                    }
                    y += step
                }
            }
        }
    }
}

// MARK: - Scroll Controls Popover Card

private struct ScrollControlsCard: View {
    @Bindable var store: SeekerStore
    let onRollTop: () -> Void
    let onUnrollFresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Scroll Controls", systemImage: "scroll")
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
                Text("Parchment")
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
                HStack(spacing: 6) {
                    ForEach(ScrollPaperStyle.allCases) { style in
                        Button {
                            store.scrollPaperStyle = style
                        } label: {
                            Circle()
                                .fill(style.paperColor)
                                .frame(width: 24, height: 24)
                                .overlay(
                                    Circle().stroke(
                                        store.scrollPaperStyle == style ? store.theme.accent : style.edgeTint,
                                        lineWidth: store.scrollPaperStyle == style ? 2.5 : 1
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                        .help(style.rawValue)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Rollers")
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
                Picker("", selection: $store.scrollRollerFinish) {
                    ForEach(ScrollRollerFinish.allCases) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Ruling")
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
                Picker("", selection: $store.scrollRuling) {
                    ForEach(ScrollRuling.allCases) { r in
                        Text(r.rawValue).tag(r)
                    }
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("Aged Edges")
                        .font(.caption2)
                        .foregroundStyle(store.theme.inkMuted)
                    Spacer()
                    Text("\(Int(store.scrollAgeVignette * 100))%")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(store.theme.inkMuted)
                }
                Slider(value: $store.scrollAgeVignette, in: 0...1)
                    .tint(store.theme.accent)
            }

            HStack(spacing: 6) {
                Button("Roll to Top", action: onRollTop)
                    .buttonStyle(CompactWhimsicalButtonStyle(theme: store.theme))
                Button("Fresh Space", action: onUnrollFresh)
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

// MARK: - Parchment Scrollable Text Bridge (Direct SeekerNSTextView with Drag-to-Roll & Live Markdown)

private struct ScrollableParchmentTextView: NSViewRepresentable {
    @Binding var text: String
    let theme: SeekerTheme
    let font: SeekerFont
    let fontSize: Double
    let lineSpacing: Double
    let focusTrigger: Int
    @Binding var scrollToLine: Int?
    @Binding var pendingScrollDelta: CGFloat
    let scrollToEdgeTrigger: Int
    let scrollToEdgeBottom: Bool
    let onScrollPhaseChanged: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.contentView.postsBoundsChangedNotifications = true

        let textView = SeekerNSTextView()
        textView.delegate = context.coordinator
        textView.isRichText = true
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isAutomaticQuoteSubstitutionEnabled = true
        textView.isAutomaticDashSubstitutionEnabled = true
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.drawsBackground = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainerInset = NSSize(width: 54, height: 56)

        scrollView.documentView = textView
        context.coordinator.textView = textView

        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.boundsDidChange(_:)),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )

        applyStyling(to: textView, coordinator: context.coordinator, forceTextSync: true)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            textView.window?.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let tv = scrollView.documentView as? NSTextView else { return }

        let needsTextSync = tv.string != text
        let styleKey = "\(theme.id)-\(font.rawValue)-\(fontSize)-\(lineSpacing)"
        if needsTextSync || context.coordinator.lastStyleKey != styleKey {
            context.coordinator.lastStyleKey = styleKey
            applyStyling(to: tv, coordinator: context.coordinator, forceTextSync: needsTextSync)
        }

        if abs(pendingScrollDelta) > 0.1 {
            let clip = scrollView.contentView
            let docH = scrollView.documentView?.frame.height ?? 0
            let maxY = max(240, docH - clip.bounds.height + 260)
            let nextY = min(max(0, clip.bounds.origin.y + pendingScrollDelta), maxY)
            clip.scroll(to: NSPoint(x: 0, y: nextY))
            scrollView.reflectScrolledClipView(clip)
        }

        if context.coordinator.lastEdgeTrigger != scrollToEdgeTrigger {
            context.coordinator.lastEdgeTrigger = scrollToEdgeTrigger
            let clip = scrollView.contentView
            let docH = scrollView.documentView?.frame.height ?? 0
            let targetY: CGFloat = scrollToEdgeBottom ? max(0, docH - clip.bounds.height + 160) : 0
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.35
                clip.animator().setBoundsOrigin(NSPoint(x: 0, y: targetY))
            }
            scrollView.reflectScrolledClipView(clip)
        }
    }

    private func applyStyling(to textView: NSTextView, coordinator: Coordinator, forceTextSync: Bool) {
        coordinator.isUpdating = true
        defer { coordinator.isUpdating = false }

        let selected = textView.selectedRange()
        if forceTextSync { textView.string = text }

        textView.insertionPointColor = theme.nsInk
        textView.selectedTextAttributes = [
            .backgroundColor: theme.nsSelection,
            .foregroundColor: theme.nsInk
        ]

        EInkMarkdownHighlighter.apply(
            to: textView,
            theme: theme,
            font: font,
            fontSize: fontSize,
            lineSpacing: lineSpacing
        )

        let maxLoc = (textView.string as NSString).length
        let clampedLoc = min(selected.location, maxLoc)
        let clampedLen = min(selected.length, maxLoc - clampedLoc)
        textView.setSelectedRange(NSRange(location: clampedLoc, length: clampedLen))
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ScrollableParchmentTextView
        weak var textView: NSTextView?
        var isUpdating = false
        var lastStyleKey = ""
        var lastEdgeTrigger = 0

        init(_ parent: ScrollableParchmentTextView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isUpdating, let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
            isUpdating = true
            let selected = tv.selectedRange()
            EInkMarkdownHighlighter.apply(
                to: tv,
                theme: parent.theme,
                font: parent.font,
                fontSize: parent.fontSize,
                lineSpacing: parent.lineSpacing
            )
            tv.setSelectedRange(selected)
            isUpdating = false
        }

        @objc func boundsDidChange(_ notification: Notification) {
            guard let clip = notification.object as? NSClipView else { return }
            let y = clip.bounds.origin.y
            DispatchQueue.main.async {
                self.parent.onScrollPhaseChanged(y)
            }
        }
    }
}

struct CompactWhimsicalButtonStyle: ButtonStyle {
    let theme: SeekerTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption2.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(theme.paper)
            .foregroundStyle(theme.ink)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border, lineWidth: 1))
    }
}
