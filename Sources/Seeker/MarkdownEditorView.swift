import SwiftUI
import AppKit
import SeekerCore

// MARK: - Main Markdown Editor Screen

struct MarkdownEditorView: View {
    @Bindable var store: SeekerStore
    @AppStorage(ZenEInk.storageKey) private var zenEInkMode = false
    @AppStorage(ZenEInk.focusDimKey) private var zenFocusDim = true
    @AppStorage(ZenEInk.inkCrispnessKey) private var inkCrispness = 0.5
    @State private var zenFooterRevealed = false

    private var calibratedTheme: SeekerTheme {
        store.theme.calibrated(crispness: inkCrispness, zen: false)
    }

    var body: some View {
        HStack(spacing: 0) {
            if store.showEditorSidebar && !zenEInkMode {
                EditorSidebarView(store: store)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                Rectangle()
                    .fill(store.theme.border)
                    .frame(width: 1)
            }

            // Focused E-Ink Canvas (or Whimsical Parchment Scroll, or Zen E-Ink immersion)
            ZStack {
                if zenEInkMode {
                    zenWritingSurface
                } else if store.showMarkdownPreview {
                    calibratedTheme.paper.ignoresSafeArea()
                    MarkdownPreviewCanvas(store: store, themeOverride: calibratedTheme)
                } else if store.isWhimsicalMode {
                    TypewriterView(store: store)
                } else {
                    calibratedTheme.paper.ignoresSafeArea()
                    GeometryReader { geo in
                        let horizontalInset = max(48, (geo.size.width - store.columnWidth) / 2)
                        EInkTextView(
                            text: Binding(
                                get: { store.editorText },
                                set: { store.editorDidChange($0) }
                            ),
                            theme: calibratedTheme,
                            font: store.font,
                            fontSize: store.fontSize,
                            lineSpacing: store.lineSpacing,
                            horizontalInset: horizontalInset,
                            focusTrigger: store.editorFocusTrigger,
                            scrollToLine: $store.scrollToLineTrigger
                        )
                    }
                }
            }
            .overlay(alignment: .topTrailing) {
                // Quiet Zen E-Ink toggle, sitting just left of the corner flip button
                if !zenEInkMode && !store.isWhimsicalMode {
                    ZenEInkToggleButton(store: store)
                        .padding(.top, 8)
                        .padding(.trailing, 52)
                        .transition(.opacity)
                }
            }
        }
    }

    // MARK: - Zen E-Ink Writing Surface

    /// Full-bleed matte page, centred optimal measure (~60–70 characters), generous
    /// top whitespace, deeper ink and optional paragraph focus. Word count whispers in
    /// only when the pointer rests near the bottom edge.
    private var zenWritingSurface: some View {
        let zt = store.theme.calibrated(crispness: inkCrispness, zen: true)
        return GeometryReader { geo in
            let column = min(max(store.columnWidth, 560), 700)
            let horizontalInset = max(64, (geo.size.width - column) / 2)
            ZStack(alignment: .bottom) {
                zt.paper.ignoresSafeArea()

                if store.showMarkdownPreview {
                    MarkdownPreviewCanvas(store: store, themeOverride: zt)
                } else {
                    EInkTextView(
                        text: Binding(
                            get: { store.editorText },
                            set: { store.editorDidChange($0) }
                        ),
                        theme: zt,
                        font: store.font,
                        fontSize: store.fontSize,
                        lineSpacing: max(store.lineSpacing, 1.55),
                        horizontalInset: horizontalInset,
                        focusTrigger: store.editorFocusTrigger,
                        scrollToLine: $store.scrollToLineTrigger,
                        verticalInset: max(88, geo.size.height * 0.16),
                        focusDim: zenFocusDim
                    )
                }

                Text("\(store.wordCount) words  ·  \(store.readingTimeMinutes) min")
                    .font(.system(size: 10.5, design: .serif))
                    .tracking(0.4)
                    .foregroundStyle(zt.inkMuted.opacity(0.75))
                    .padding(.bottom, 18)
                    .opacity(zenFooterRevealed ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .onContinuousHover { phase in
                var reveal = false
                if case .active(let location) = phase {
                    reveal = location.y > geo.size.height - 56
                }
                if reveal != zenFooterRevealed {
                    withAnimation(.easeOut(duration: reveal ? 0.2 : 0.5)) { zenFooterRevealed = reveal }
                }
            }
        }
    }
}

// MARK: - Editor Sidebar (Toggled from Top-Left Button)

struct EditorSidebarView: View {
    @Bindable var store: SeekerStore
    @AppStorage(ZenEInk.storageKey) private var zenEInkMode = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 52)

            // Primary Actions
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Button {
                        store.newBlankNote()
                    } label: {
                        Label("New", systemImage: "square.and.pencil")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(store.theme.accent)
                            .foregroundStyle(store.theme.accentForeground)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.saveActiveNote()
                    } label: {
                        Label("Save", systemImage: "arrow.down.doc")
                            .font(.caption.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(store.theme.paper)
                            .foregroundStyle(store.theme.ink)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 6) {
                    Button {
                        store.saveActiveNoteAs()
                    } label: {
                        Text("Save As…")
                            .font(.caption2.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(store.theme.surface)
                            .foregroundStyle(store.theme.inkMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.openExternalMarkdownFile()
                    } label: {
                        Text("Open…")
                            .font(.caption2.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(store.theme.surface)
                            .foregroundStyle(store.theme.inkMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.showMarkdownPreview.toggle()
                    } label: {
                        Image(systemName: store.showMarkdownPreview ? "pencil" : "eye")
                            .font(.caption2.weight(.semibold))
                            .frame(width: 30, height: 22)
                            .background(store.showMarkdownPreview ? store.theme.selection : store.theme.surface)
                            .foregroundStyle(store.theme.ink)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help(store.showMarkdownPreview ? "Back to Editor" : "Preview Markdown (⌘⇧P)")

                    Button {
                        ZenEInk.prepareEntry(store: store)
                        withAnimation(ZenEInk.animation) { zenEInkMode = true }
                    } label: {
                        Image(systemName: "leaf")
                            .font(.caption2.weight(.semibold))
                            .frame(width: 30, height: 22)
                            .background(store.theme.surface)
                            .foregroundStyle(store.theme.ink)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help("Zen E-Ink Mode (⌥⌘Z)")
                }

                // Search notes
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption2)
                        .foregroundStyle(store.theme.inkMuted)
                    TextField("Filter notes…", text: $store.noteSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.caption)
                        .foregroundStyle(store.theme.ink)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(store.theme.paper)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)

            Rectangle().fill(store.theme.border).frame(height: 1)

            // Notes List + Document Outline
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("NOTES")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)
                            Spacer()
                            Button {
                                store.chooseNotesFolder()
                            } label: {
                                Image(systemName: "folder")
                                    .font(.caption2)
                                    .foregroundStyle(store.theme.inkMuted)
                            }
                            .buttonStyle(.plain)
                            .help("Change Notes Folder")
                        }
                        .padding(.horizontal, 6)
                        .padding(.top, 10)

                        if store.filteredNotes.isEmpty {
                            Text("No saved notes yet.\nPress ⌘S to save your current page.")
                                .font(.caption2)
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 8)
                        } else {
                            ForEach(store.filteredNotes) { note in
                                let isActive = store.activeNoteURL == note.url
                                Button {
                                    store.openNote(note)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(note.name)
                                            .font(.callout.weight(isActive ? .semibold : .regular))
                                            .foregroundStyle(store.theme.ink)
                                            .lineLimit(1)
                                        Text(note.snippet)
                                            .font(.caption2)
                                            .foregroundStyle(store.theme.inkMuted)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 6)
                                    .background(isActive ? store.theme.selection : .clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button("Reveal in Finder") {
                                        NSWorkspace.shared.activateFileViewerSelecting([note.url])
                                    }
                                    Divider()
                                    Button("Move to Trash", role: .destructive) {
                                        store.deleteNote(note)
                                    }
                                }
                            }
                        }
                    }

                    if !store.documentHeadings.isEmpty {
                        Rectangle().fill(store.theme.border.opacity(0.7)).frame(height: 1)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("OUTLINE")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)
                                .padding(.horizontal, 6)

                            ForEach(store.documentHeadings) { heading in
                                Button {
                                    store.showMarkdownPreview = false
                                    store.scrollToLineTrigger = heading.lineIndex
                                } label: {
                                    Text(heading.title)
                                        .font(.caption.weight(heading.level == 1 ? .semibold : .regular))
                                        .foregroundStyle(store.theme.ink.opacity(heading.level == 1 ? 0.95 : 0.78))
                                        .lineLimit(1)
                                        .padding(.leading, CGFloat((heading.level - 1) * 10 + 6))
                                        .padding(.trailing, 6)
                                        .padding(.vertical, 3)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 16)
            }

            Rectangle().fill(store.theme.border).frame(height: 1)

            // Footer Stats (shifted right to leave room for the persistent bottom-left Gear icon)
            HStack {
                Spacer().frame(width: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(store.wordCount) words · \(store.readingTimeMinutes) min")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(store.theme.inkMuted)
                    if store.hasUnsavedChanges {
                        Text(store.activeNoteURL == nil ? "Unsaved draft" : "Edited")
                            .font(.system(size: 10))
                            .foregroundStyle(store.theme.inkMuted.opacity(0.8))
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
        }
        .frame(width: 248)
        .background(store.theme.sidebar)
    }
}

// MARK: - Rendered E-Ink Markdown Preview

struct MarkdownPreviewCanvas: View {
    @Bindable var store: SeekerStore
    var themeOverride: SeekerTheme? = nil

    private var theme: SeekerTheme { themeOverride ?? store.theme }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: store.fontSize * 0.65) {
                let blocks = parseMarkdownBlocks(store.editorText)
                if blocks.isEmpty {
                    Text("Nothing to preview yet.")
                        .font(store.font.swiftUIFont(size: store.fontSize))
                        .foregroundStyle(theme.inkMuted)
                } else {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        switch block {
                        case .heading(let level, let text):
                            Text(text)
                                .font(store.font.swiftUIFont(
                                    size: level == 1 ? store.fontSize * 1.55 : (level == 2 ? store.fontSize * 1.28 : store.fontSize * 1.12),
                                    weight: .bold
                                ))
                                .foregroundStyle(theme.ink)
                                .padding(.top, level == 1 ? 14 : 8)

                        case .bullet(let indent, let text):
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("•")
                                    .font(store.font.swiftUIFont(size: store.fontSize, weight: .bold))
                                    .foregroundStyle(theme.accent)
                                Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
                                    .font(store.font.swiftUIFont(size: store.fontSize))
                                    .foregroundStyle(theme.ink)
                                    .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                                    .textSelection(.enabled)
                            }
                            .padding(.leading, CGFloat(indent * 20 + 8))

                        case .numbered(let indent, let num, let text):
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(num).")
                                    .font(.system(size: store.fontSize * 0.88, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(theme.inkMuted)
                                Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
                                    .font(store.font.swiftUIFont(size: store.fontSize))
                                    .foregroundStyle(theme.ink)
                                    .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                                    .textSelection(.enabled)
                            }
                            .padding(.leading, CGFloat(indent * 20 + 8))

                        case .task(let checked, let text):
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Image(systemName: checked ? "checkmark.square.fill" : "square")
                                    .font(.system(size: store.fontSize * 0.85))
                                    .foregroundStyle(checked ? theme.accent : theme.inkMuted)
                                Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
                                    .font(store.font.swiftUIFont(size: store.fontSize))
                                    .strikethrough(checked)
                                    .foregroundStyle(checked ? theme.inkMuted : theme.ink)
                                    .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                                    .textSelection(.enabled)
                            }
                            .padding(.leading, 8)

                        case .quote(let text):
                            HStack(alignment: .top, spacing: 12) {
                                Rectangle()
                                    .fill(theme.border)
                                    .frame(width: 2.5)
                                Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
                                    .font(store.font.swiftUIFont(size: store.fontSize).italic())
                                    .foregroundStyle(theme.inkMuted)
                                    .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                                    .textSelection(.enabled)
                            }
                            .padding(.vertical, 4)

                        case .divider:
                            Rectangle()
                                .fill(theme.border)
                                .frame(height: 1)
                                .padding(.vertical, 8)

                        case .paragraph(let text):
                            Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
                                .font(store.font.swiftUIFont(size: store.fontSize))
                                .foregroundStyle(theme.ink)
                                .lineSpacing(store.fontSize * (store.lineSpacing - 1.0))
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .frame(maxWidth: store.columnWidth, alignment: .leading)
            .padding(.horizontal, 48)
            .padding(.vertical, 72)
            .frame(maxWidth: .infinity)
        }
    }

    private enum MDBlock {
        case heading(Int, String)
        case bullet(Int, String)
        case numbered(Int, String, String)
        case task(Bool, String)
        case quote(String)
        case divider
        case paragraph(String)
    }

    private func parseMarkdownBlocks(_ source: String) -> [MDBlock] {
        var result: [MDBlock] = []
        var buffer: [String] = []

        func flushBuffer() {
            let joined = buffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty { result.append(.paragraph(joined)) }
            buffer.removeAll()
        }

        for raw in source.components(separatedBy: .newlines) {
            let leadingSpaces = raw.prefix { $0 == " " || $0 == "\t" }.count
            let indent = leadingSpaces / 2
            let trimmed = raw.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                flushBuffer()
            } else if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flushBuffer()
                result.append(.divider)
            } else if trimmed.hasPrefix("### ") {
                flushBuffer()
                result.append(.heading(3, String(trimmed.dropFirst(4))))
            } else if trimmed.hasPrefix("## ") {
                flushBuffer()
                result.append(.heading(2, String(trimmed.dropFirst(3))))
            } else if trimmed.hasPrefix("# ") {
                flushBuffer()
                result.append(.heading(1, String(trimmed.dropFirst(2))))
            } else if trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ") {
                flushBuffer()
                result.append(.task(true, String(trimmed.dropFirst(6))))
            } else if trimmed.hasPrefix("- [ ] ") {
                flushBuffer()
                result.append(.task(false, String(trimmed.dropFirst(6))))
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") || trimmed.hasPrefix("• ") {
                flushBuffer()
                result.append(.bullet(indent, String(trimmed.dropFirst(2))))
            } else if let match = trimmed.range(of: #"^\d+\.\s+"#, options: .regularExpression) {
                flushBuffer()
                let prefix = String(trimmed[match])
                let num = prefix.components(separatedBy: ".").first ?? "1"
                let body = String(trimmed[match.upperBound...])
                result.append(.numbered(indent, num, body))
            } else if trimmed.hasPrefix("> ") {
                flushBuffer()
                result.append(.quote(String(trimmed.dropFirst(2))))
            } else {
                buffer.append(raw)
            }
        }
        flushBuffer()
        return result
    }
}

// MARK: - Smart E-Ink NSTextView Subclass (Plain Paste, Smart Lists, Cmd+B / Cmd+I)

final class SeekerNSTextView: NSTextView {
    /// Optional hook used by Mechanical Typewriter mode: (keyLabel, isCarriageReturn)
    var onTypewriterKey: ((String, Bool) -> Void)?

    override func paste(_ sender: Any?) {
        pasteAsPlainText(sender)
    }

    override func mouseDown(with event: NSEvent) {
        // Click directly on "- [ ]" or "- [x]" to toggle the checkbox!
        let point = convert(event.locationInWindow, from: nil)
        let charIndex = characterIndexForInsertion(at: point)
        let ns = self.string as NSString
        if charIndex < ns.length {
            let lineRange = ns.lineRange(for: NSRange(location: charIndex, length: 0))
            let line = ns.substring(with: lineRange)
            let localOffset = charIndex - lineRange.location
            if let r = line.range(of: "- [ ]") {
                let nr = NSRange(r, in: line)
                if localOffset >= nr.location && localOffset <= NSMaxRange(nr) {
                    let target = NSRange(location: lineRange.location + nr.location, length: nr.length)
                    if shouldChangeText(in: target, replacementString: "- [x]") {
                        replaceCharacters(in: target, with: "- [x]")
                        didChangeText()
                        return
                    }
                }
            } else if let r = line.range(of: "- [x]") ?? line.range(of: "- [X]") {
                let nr = NSRange(r, in: line)
                if localOffset >= nr.location && localOffset <= NSMaxRange(nr) {
                    let target = NSRange(location: lineRange.location + nr.location, length: nr.length)
                    if shouldChangeText(in: target, replacementString: "- [ ]") {
                        replaceCharacters(in: target, with: "- [ ]")
                        didChangeText()
                        return
                    }
                }
            }
        }
        super.mouseDown(with: event)
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        let str: String? = (insertString as? String) ?? (insertString as? NSAttributedString)?.string
        if let str, !str.isEmpty {
            onTypewriterKey?(str, false)
        }

        let sel = selectedRange()
        if sel.length == 0 {
            let ns = self.string as NSString
            let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
            let prefixLen = sel.location - lineRange.location
            let beforeCursor = prefixLen > 0
                ? ns.substring(with: NSRange(location: lineRange.location, length: prefixLen))
                : ""

            if let str, let expansion = MarkdownListHelper.expansionForInsertedCharacter(str, beforeCursor: beforeCursor) {
                let replaceRange = NSRange(
                    location: lineRange.location + expansion.indentLength,
                    length: expansion.replaceLengthFromIndent
                )
                if shouldChangeText(in: replaceRange, replacementString: expansion.replacement) {
                    replaceCharacters(in: replaceRange, with: expansion.replacement)
                    didChangeText()
                    setSelectedRange(NSRange(location: replaceRange.location + expansion.cursorOffsetFromReplaceStart, length: 0))
                    return
                }
            }
        }
        super.insertText(insertString, replacementRange: replacementRange)
    }

    override func deleteBackward(_ sender: Any?) {
        onTypewriterKey?("⌫", false)
        super.deleteBackward(sender)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, let chars = event.charactersIgnoringModifiers?.lowercased() {
            switch chars {
            case "b":
                wrapSelection(with: "**")
                return true
            case "i":
                wrapSelection(with: "*")
                return true
            case "k":
                wrapSelectionAsLink()
                return true
            default:
                break
            }
        }
        // Cmd+Return toggles task checkbox (- [ ] <-> - [x]) on current line
        if flags == .command && event.keyCode == 36 {
            toggleCheckboxOnCurrentLine()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func insertTab(_ sender: Any?) {
        let ns = string as NSString
        let sel = selectedRange()
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange)
        if line.range(of: #"^\s*([-*+•]|\d+\.)\s+"#, options: .regularExpression) != nil {
            let insertRange = NSRange(location: lineRange.location, length: 0)
            if shouldChangeText(in: insertRange, replacementString: "  ") {
                replaceCharacters(in: insertRange, with: "  ")
                didChangeText()
                setSelectedRange(NSRange(location: sel.location + 2, length: sel.length))
            }
            return
        }
        super.insertTab(sender)
    }

    override func insertBacktab(_ sender: Any?) {
        let ns = string as NSString
        let sel = selectedRange()
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange)
        if line.hasPrefix("  ") {
            let removeRange = NSRange(location: lineRange.location, length: 2)
            if shouldChangeText(in: removeRange, replacementString: "") {
                replaceCharacters(in: removeRange, with: "")
                didChangeText()
                setSelectedRange(NSRange(location: max(lineRange.location, sel.location - 2), length: sel.length))
            }
            return
        } else if line.hasPrefix("\t") {
            let removeRange = NSRange(location: lineRange.location, length: 1)
            if shouldChangeText(in: removeRange, replacementString: "") {
                replaceCharacters(in: removeRange, with: "")
                didChangeText()
                setSelectedRange(NSRange(location: max(lineRange.location, sel.location - 1), length: sel.length))
            }
            return
        }
        super.insertBacktab(sender)
    }

    private func toggleCheckboxOnCurrentLine() {
        let ns = string as NSString
        let sel = selectedRange()
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange)

        if let r = line.range(of: "- [ ] ") {
            let nsRange = NSRange(r, in: line)
            let target = NSRange(location: lineRange.location + nsRange.location, length: nsRange.length)
            if shouldChangeText(in: target, replacementString: "- [x] ") {
                replaceCharacters(in: target, with: "- [x] ")
                didChangeText()
                setSelectedRange(sel)
            }
        } else if let r = line.range(of: "- [x] ") ?? line.range(of: "- [X] ") {
            let nsRange = NSRange(r, in: line)
            let target = NSRange(location: lineRange.location + nsRange.location, length: nsRange.length)
            if shouldChangeText(in: target, replacementString: "- [ ] ") {
                replaceCharacters(in: target, with: "- [ ] ")
                didChangeText()
                setSelectedRange(sel)
            }
        } else {
            let target = NSRange(location: lineRange.location, length: 0)
            if shouldChangeText(in: target, replacementString: "- [ ] ") {
                replaceCharacters(in: target, with: "- [ ] ")
                didChangeText()
                setSelectedRange(NSRange(location: sel.location + 6, length: sel.length))
            }
        }
    }

    override func insertNewline(_ sender: Any?) {
        onTypewriterKey?("↩", true)
        let ns = string as NSString
        let sel = selectedRange()
        guard sel.length == 0 else {
            super.insertNewline(sender)
            return
        }

        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange).replacingOccurrences(of: "\n", with: "")

        // Auto-continue checklists: "- [ ] " or "- [x] "
        if let m = matchFirst(#"^(\s*)([-*+])\s+\[[ xX]\]\s+(.*)$"#, in: line) {
            let indent = m[1]
            let marker = m[2]
            let content = m[3]
            if content.trimmingCharacters(in: .whitespaces).isEmpty {
                // Empty item -> exit list cleanly
                let replaceRange = NSRange(location: lineRange.location, length: sel.location - lineRange.location)
                if shouldChangeText(in: replaceRange, replacementString: "") {
                    replaceCharacters(in: replaceRange, with: "")
                    didChangeText()
                }
            } else {
                insertText("\n\(indent)\(marker) [ ] ", replacementRange: sel)
            }
            return
        }

        // Auto-continue bullet lists: "- ", "* ", "+ ", "• "
        if let m = matchFirst(#"^(\s*)([-*+•])\s+(.*)$"#, in: line) {
            let indent = m[1]
            let marker = m[2]
            let content = m[3]
            if content.trimmingCharacters(in: .whitespaces).isEmpty {
                let replaceRange = NSRange(location: lineRange.location, length: sel.location - lineRange.location)
                if shouldChangeText(in: replaceRange, replacementString: "") {
                    replaceCharacters(in: replaceRange, with: "")
                    didChangeText()
                }
            } else {
                insertText("\n\(indent)\(marker) ", replacementRange: sel)
            }
            return
        }

        // Auto-continue numbered lists: "1. "
        if let m = matchFirst(#"^(\s*)(\d+)\.\s+(.*)$"#, in: line) {
            let indent = m[1]
            let num = Int(m[2]) ?? 1
            let content = m[3]
            if content.trimmingCharacters(in: .whitespaces).isEmpty {
                let replaceRange = NSRange(location: lineRange.location, length: sel.location - lineRange.location)
                if shouldChangeText(in: replaceRange, replacementString: "") {
                    replaceCharacters(in: replaceRange, with: "")
                    didChangeText()
                }
            } else {
                insertText("\n\(indent)\(num + 1). ", replacementRange: sel)
            }
            return
        }

        // Auto-continue blockquotes: "> "
        if let m = matchFirst(#"^(\s*>\s+)(.*)$"#, in: line) {
            let prefix = m[1]
            let content = m[2]
            if content.trimmingCharacters(in: .whitespaces).isEmpty {
                let replaceRange = NSRange(location: lineRange.location, length: sel.location - lineRange.location)
                if shouldChangeText(in: replaceRange, replacementString: "") {
                    replaceCharacters(in: replaceRange, with: "")
                    didChangeText()
                }
            } else {
                insertText("\n\(prefix)", replacementRange: sel)
            }
            return
        }

        super.insertNewline(sender)
    }

    private func wrapSelection(with token: String) {
        let sel = selectedRange()
        let ns = string as NSString
        let selectedText = ns.substring(with: sel)
        let replacement = "\(token)\(selectedText)\(token)"
        if shouldChangeText(in: sel, replacementString: replacement) {
            replaceCharacters(in: sel, with: replacement)
            didChangeText()
            if sel.length == 0 {
                setSelectedRange(NSRange(location: sel.location + token.count, length: 0))
            } else {
                setSelectedRange(NSRange(location: sel.location + token.count, length: sel.length))
            }
        }
    }

    private func wrapSelectionAsLink() {
        let sel = selectedRange()
        let ns = string as NSString
        let selectedText = ns.substring(with: sel)
        let label = selectedText.isEmpty ? "link" : selectedText
        let replacement = "[\(label)](https://)"
        if shouldChangeText(in: sel, replacementString: replacement) {
            replaceCharacters(in: sel, with: replacement)
            didChangeText()
            let urlStart = sel.location + label.count + 3
            setSelectedRange(NSRange(location: urlStart, length: 8))
        }
    }

    private func matchFirst(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { idx in
            let r = m.range(at: idx)
            return r.location == NSNotFound ? "" : ns.substring(with: r)
        }
    }
}

// MARK: - Native AppKit E-Ink Markdown NSTextView Bridge

struct EInkTextView: NSViewRepresentable {
    @Binding var text: String
    let theme: SeekerTheme
    let font: SeekerFont
    let fontSize: Double
    let lineSpacing: Double
    let horizontalInset: CGFloat
    let focusTrigger: Int
    @Binding var scrollToLine: Int?
    /// Top/bottom whitespace around the writing column (Zen uses a taller margin).
    var verticalInset: CGFloat = 76
    /// Zen paragraph focus: gently dims every paragraph except the one being written.
    var focusDim: Bool = false

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = SeekerNSTextView()
        textView.delegate = context.coordinator
        // isRichText = true enables live per-range Markdown typography (headings, bold, italic, indents)
        // while SeekerNSTextView.paste enforces plain text and we serialize pure Markdown .string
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

        scrollView.documentView = textView
        context.coordinator.textView = textView

        applyStyling(to: textView, coordinator: context.coordinator, forceTextSync: true)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            textView.window?.makeFirstResponder(textView)
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? NSTextView else { return }

        let inset = NSSize(width: horizontalInset, height: verticalInset)
        if textView.textContainerInset != inset {
            textView.textContainerInset = inset
        }

        let needsTextSync = textView.string != text
        let styleKey = "\(theme.id)-\(font.rawValue)-\(fontSize)-\(lineSpacing)"
        let needsRestyle = context.coordinator.lastStyleKey != styleKey

        if needsTextSync || needsRestyle {
            context.coordinator.lastStyleKey = styleKey
            applyStyling(to: textView, coordinator: context.coordinator, forceTextSync: needsTextSync)
            applyFocusDim(in: textView, coordinator: context.coordinator)
        } else if context.coordinator.lastFocusDim != focusDim {
            applyFocusDim(in: textView, coordinator: context.coordinator)
        }

        if context.coordinator.lastFocusTrigger != focusTrigger {
            context.coordinator.lastFocusTrigger = focusTrigger
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
            }
        }

        if let targetLine = scrollToLine {
            scrollTo(line: targetLine, in: textView)
            DispatchQueue.main.async {
                scrollToLine = nil
            }
        }
    }

    private func applyStyling(to textView: NSTextView, coordinator: Coordinator, forceTextSync: Bool) {
        coordinator.isUpdating = true
        defer { coordinator.isUpdating = false }

        let selected = textView.selectedRange()
        if forceTextSync {
            textView.string = text
        }

        textView.insertionPointColor = theme.nsInk
        textView.selectedTextAttributes = [
            .backgroundColor: theme.nsSelection,
            .foregroundColor: theme.nsInk
        ]

        let paragraphStyle = makeBaseParagraphStyle()
        let baseFont = font.nsFont(size: CGFloat(fontSize))
        let typingAttrs: [NSAttributedString.Key: Any] = [
            .font: baseFont,
            .foregroundColor: theme.nsInk,
            .paragraphStyle: paragraphStyle
        ]
        textView.typingAttributes = typingAttrs

        highlightMarkdown(in: textView, baseAttrs: typingAttrs)

        let maxLoc = (textView.string as NSString).length
        let clampedLoc = min(selected.location, maxLoc)
        let clampedLen = min(selected.length, maxLoc - clampedLoc)
        textView.setSelectedRange(NSRange(location: clampedLoc, length: clampedLen))
    }

    /// Uses layout-manager temporary attributes, so the Markdown text storage (and the
    /// saved file) is never touched. Only engages TextKit's layout manager when enabled.
    fileprivate func applyFocusDim(in textView: NSTextView, coordinator: Coordinator) {
        coordinator.lastFocusDim = focusDim
        guard focusDim || coordinator.focusDimApplied, let lm = textView.layoutManager else { return }
        let ns = textView.string as NSString
        let full = NSRange(location: 0, length: ns.length)
        lm.removeTemporaryAttribute(.foregroundColor, forCharacterRange: full)
        coordinator.focusDimApplied = false
        guard focusDim, full.length > 0 else { return }

        let sel = textView.selectedRange()
        let anchor = NSRange(location: min(sel.location, ns.length), length: min(sel.length, ns.length - min(sel.location, ns.length)))
        let focus = ns.paragraphRange(for: anchor)
        let dim = theme.nsInk.withAlphaComponent(theme.isDark ? 0.40 : 0.42)
        if focus.location > 0 {
            lm.addTemporaryAttribute(.foregroundColor, value: dim, forCharacterRange: NSRange(location: 0, length: focus.location))
        }
        let end = NSMaxRange(focus)
        if end < ns.length {
            lm.addTemporaryAttribute(.foregroundColor, value: dim, forCharacterRange: NSRange(location: end, length: ns.length - end))
        }
        coordinator.focusDimApplied = true
    }

    fileprivate func makeBaseParagraphStyle() -> NSMutableParagraphStyle {
        let p = NSMutableParagraphStyle()
        p.lineHeightMultiple = CGFloat(lineSpacing)
        p.paragraphSpacing = CGFloat(fontSize * 0.42)
        return p
    }

    fileprivate func highlightMarkdown(
        in textView: NSTextView,
        baseAttrs: [NSAttributedString.Key: Any]
    ) {
        guard let storage = textView.textStorage else { return }
        let fullRange = NSRange(location: 0, length: storage.length)
        guard fullRange.length > 0 else { return }

        storage.beginEditing()
        storage.setAttributes(baseAttrs, range: fullRange)

        let str = storage.string as NSString
        let boldFont = font.nsFont(size: CGFloat(fontSize), weight: .bold)
        let italicFont = font.nsFont(size: CGFloat(fontSize), italic: true)
        let codeFont = NSFont.monospacedSystemFont(ofSize: CGFloat(max(12, fontSize - 2)), weight: .regular)
        let monoMarkerFont = NSFont.monospacedSystemFont(ofSize: CGFloat(max(12, fontSize - 2)), weight: .semibold)

        // Line-level Markdown formatting
        var lineStart = 0
        while lineStart < str.length {
            let lineRange = str.lineRange(for: NSRange(location: lineStart, length: 0))
            let lineText = str.substring(with: lineRange)
            let trimmed = lineText.trimmingCharacters(in: .whitespacesAndNewlines)

            // Headings (#, ##, ###, ####)
            if lineText.hasPrefix("# ") {
                let hFont = font.nsFont(size: CGFloat(fontSize * 1.52), weight: .bold)
                let hStyle = makeBaseParagraphStyle()
                hStyle.paragraphSpacingBefore = CGFloat(fontSize * 0.5)
                hStyle.paragraphSpacing = CGFloat(fontSize * 0.35)
                storage.addAttributes([.font: hFont, .paragraphStyle: hStyle], range: lineRange)
                storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.55), range: NSRange(location: lineRange.location, length: 2))
            } else if lineText.hasPrefix("## ") {
                let hFont = font.nsFont(size: CGFloat(fontSize * 1.30), weight: .bold)
                let hStyle = makeBaseParagraphStyle()
                hStyle.paragraphSpacingBefore = CGFloat(fontSize * 0.4)
                hStyle.paragraphSpacing = CGFloat(fontSize * 0.3)
                storage.addAttributes([.font: hFont, .paragraphStyle: hStyle], range: lineRange)
                storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.55), range: NSRange(location: lineRange.location, length: 3))
            } else if lineText.hasPrefix("### ") {
                let hFont = font.nsFont(size: CGFloat(fontSize * 1.15), weight: .bold)
                storage.addAttribute(.font, value: hFont, range: lineRange)
                storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.55), range: NSRange(location: lineRange.location, length: 4))
            } else if lineText.hasPrefix("#### ") {
                let hFont = font.nsFont(size: CGFloat(fontSize * 1.05), weight: .bold)
                storage.addAttribute(.font, value: hFont, range: lineRange)
                storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.55), range: NSRange(location: lineRange.location, length: 5))
            }
            // Horizontal rule (--- or ***)
            else if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.5), range: lineRange)
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: lineRange)
            }
            // Checklist (- [ ] or • [ ] or - [x])
            else if let m = firstMatch(#"^(\s*[-*+•]\s+\[([ xX])\]\s+)"#, in: lineText) {
                let prefixLen = m.range(at: 1).length
                let checkChar = (lineText as NSString).substring(with: m.range(at: 2)).lowercased()
                let listStyle = makeBaseParagraphStyle()
                listStyle.firstLineHeadIndent = 24
                listStyle.headIndent = 52
                listStyle.paragraphSpacing = CGFloat(fontSize * 0.25)
                storage.addAttribute(.paragraphStyle, value: listStyle, range: lineRange)
                storage.addAttributes([
                    .font: monoMarkerFont,
                    .foregroundColor: theme.nsAccent
                ], range: NSRange(location: lineRange.location, length: min(prefixLen, lineRange.length)))

                if checkChar == "x" && lineRange.length > prefixLen {
                    let bodyRange = NSRange(location: lineRange.location + prefixLen, length: lineRange.length - prefixLen)
                    storage.addAttributes([
                        .foregroundColor: theme.nsInkMuted,
                        .strikethroughStyle: NSUnderlineStyle.single.rawValue
                    ], range: bodyRange)
                }
            }
            // Bullet list (- , * , + , • )
            else if let m = firstMatch(#"^(\s*)([-*+•])(\s+)"#, in: lineText) {
                let indentCount = m.range(at: 1).length
                let markerLoc = lineRange.location + m.range(at: 2).location
                let listStyle = makeBaseParagraphStyle()
                let baseIndent = CGFloat(26 + (indentCount / 2) * 22)
                listStyle.firstLineHeadIndent = baseIndent
                listStyle.headIndent = baseIndent + 18
                listStyle.paragraphSpacing = CGFloat(fontSize * 0.25)
                storage.addAttribute(.paragraphStyle, value: listStyle, range: lineRange)
                storage.addAttributes([
                    .font: font.nsFont(size: CGFloat(fontSize * 1.1), weight: .bold),
                    .foregroundColor: theme.nsAccent
                ], range: NSRange(location: markerLoc, length: 1))
            }
            // Numbered list (1. , 2. )
            else if let m = firstMatch(#"^(\s*)(\d+\.)(\s+)"#, in: lineText) {
                let indentCount = m.range(at: 1).length
                let numRange = NSRange(location: lineRange.location + m.range(at: 2).location, length: m.range(at: 2).length)
                let listStyle = makeBaseParagraphStyle()
                let baseIndent = CGFloat(26 + (indentCount / 2) * 22)
                listStyle.firstLineHeadIndent = baseIndent
                listStyle.headIndent = baseIndent + 26
                listStyle.paragraphSpacing = CGFloat(fontSize * 0.25)
                storage.addAttribute(.paragraphStyle, value: listStyle, range: lineRange)
                storage.addAttributes([
                    .font: boldFont,
                    .foregroundColor: theme.nsAccent
                ], range: numRange)
            }
            // Blockquote (> )
            else if lineText.hasPrefix("> ") || lineText.hasPrefix(">\n") {
                let qStyle = makeBaseParagraphStyle()
                qStyle.firstLineHeadIndent = 16
                qStyle.headIndent = 16
                storage.addAttributes([
                    .foregroundColor: theme.nsInkMuted,
                    .font: italicFont,
                    .paragraphStyle: qStyle
                ], range: lineRange)
                storage.addAttribute(.foregroundColor, value: theme.nsAccent.withAlphaComponent(0.65), range: NSRange(location: lineRange.location, length: 1))
            }

            lineStart = NSMaxRange(lineRange)
        }

        // Inline **bold**
        applyRegex(#"\*\*(.+?)\*\*"#, in: storage, fullRange: fullRange) { match in
            storage.addAttribute(.font, value: boldFont, range: match.range)
            storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.55), range: NSRange(location: match.range.location, length: 2))
            storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.55), range: NSRange(location: NSMaxRange(match.range) - 2, length: 2))
        }

        // Inline *italic* or _italic_
        applyRegex(#"(?<!\*)\*(?!\*|\s)(.+?)(?<!\s)\*(?!\*)"#, in: storage, fullRange: fullRange) { match in
            storage.addAttribute(.font, value: italicFont, range: match.range)
            storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.55), range: NSRange(location: match.range.location, length: 1))
            storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.55), range: NSRange(location: NSMaxRange(match.range) - 1, length: 1))
        }

        // Inline ~~strikethrough~~
        applyRegex(#"~~(.+?)~~"#, in: storage, fullRange: fullRange) { match in
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: match.range)
            storage.addAttribute(.foregroundColor, value: theme.nsInkMuted, range: match.range)
        }

        // Inline `code`
        applyRegex(#"`([^`]+)`"#, in: storage, fullRange: fullRange) { match in
            storage.addAttribute(.font, value: codeFont, range: match.range)
            storage.addAttribute(.backgroundColor, value: theme.nsSelection.withAlphaComponent(0.55), range: match.range)
        }

        // Inline [link](url)
        applyRegex(#"\[([^\]]+)\]\(([^)]+)\)"#, in: storage, fullRange: fullRange) { match in
            let labelRange = match.range(at: 1)
            let urlRange = match.range(at: 2)
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: labelRange)
            storage.addAttribute(.foregroundColor, value: theme.nsAccent, range: labelRange)
            storage.addAttribute(.foregroundColor, value: theme.nsInkMuted.withAlphaComponent(0.6), range: urlRange)
        }

        storage.endEditing()
    }

    private func firstMatch(_ pattern: String, in text: String) -> NSTextCheckingResult? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        return regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    private func applyRegex(_ pattern: String, in storage: NSTextStorage, fullRange: NSRange, action: (NSTextCheckingResult) -> Void) {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return }
        for match in regex.matches(in: storage.string, range: fullRange) {
            action(match)
        }
    }

    private func scrollTo(line targetLine: Int, in textView: NSTextView) {
        let lines = textView.string.components(separatedBy: .newlines)
        var offset = 0
        for (i, line) in lines.enumerated() {
            if i == targetLine {
                let range = NSRange(location: offset, length: 0)
                textView.setSelectedRange(range)
                textView.scrollRangeToVisible(range)
                textView.window?.makeFirstResponder(textView)
                return
            }
            offset += (line as NSString).length + 1
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: EInkTextView
        weak var textView: NSTextView?
        var isUpdating = false
        var lastStyleKey = ""
        var lastFocusTrigger = -1
        var lastFocusDim = false
        var focusDimApplied = false

        init(_ parent: EInkTextView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isUpdating, let tv = notification.object as? NSTextView else { return }
            let newText = tv.string
            parent.text = newText

            // Live Markdown highlighting
            isUpdating = true
            let selected = tv.selectedRange()
            let pStyle = parent.makeBaseParagraphStyle()
            let baseAttrs: [NSAttributedString.Key: Any] = [
                .font: parent.font.nsFont(size: CGFloat(parent.fontSize)),
                .foregroundColor: parent.theme.nsInk,
                .paragraphStyle: pStyle
            ]
            parent.highlightMarkdown(in: tv, baseAttrs: baseAttrs)
            tv.typingAttributes = baseAttrs
            tv.setSelectedRange(selected)
            isUpdating = false
            parent.applyFocusDim(in: tv, coordinator: self)
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard !isUpdating, parent.focusDim || focusDimApplied,
                  let tv = notification.object as? NSTextView else { return }
            parent.applyFocusDim(in: tv, coordinator: self)
        }
    }
}

// MARK: - Shared Live Markdown Highlighter (Used by EInkTextView & WhimsicalScrollView)

enum EInkMarkdownHighlighter {
    static func apply(
        to textView: NSTextView,
        theme: SeekerTheme,
        font: SeekerFont,
        fontSize: Double,
        lineSpacing: Double
    ) {
        let pStyle = NSMutableParagraphStyle()
        pStyle.lineHeightMultiple = CGFloat(lineSpacing)
        pStyle.paragraphSpacing = CGFloat(fontSize * 0.42)
        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: font.nsFont(size: CGFloat(fontSize)),
            .foregroundColor: theme.nsInk,
            .paragraphStyle: pStyle
        ]
        textView.typingAttributes = baseAttrs

        let helper = EInkTextView(
            text: .constant(""),
            theme: theme,
            font: font,
            fontSize: fontSize,
            lineSpacing: lineSpacing,
            horizontalInset: 54,
            focusTrigger: 0,
            scrollToLine: .constant(nil)
        )
        helper.highlightMarkdown(in: textView, baseAttrs: baseAttrs)
    }
}
