import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Item {
    id: root

    // Public interface for Main.qml
    property bool sidebarOpen: false
    property bool previewOpen: false

    function focusEditor() {
        editor.forceActiveFocus()
    }

    function toggleSidebar() {
        sidebarOpen = !sidebarOpen
    }

    function togglePreview() {
        previewOpen = !previewOpen
    }

    function applyBold() {
        applyWrap("**", "**")
    }

    function applyItalic() {
        applyWrap("*", "*")
    }

    function insertLink() {
        const res = notes.insertLinkAt(editor.selectionStart, editor.selectionEnd)
        syncEditorFromNotesSelection(res)
    }

    function toggleCheckbox() {
        const lineIdx = currentLineIndex()
        const oldText = editor.text
        const oldPos = editor.cursorPosition
        if (notes.toggleCheckboxAtLine(lineIdx)) {
            const delta = notes.content.length - oldText.length
            syncEditorFromNotesCursor(Math.max(0, Math.min(notes.content.length, oldPos + delta)))
        }
        editor.forceActiveFocus()
    }

    // Reactive calibrated E-Ink palette from SeekerConfig
    readonly property var einkTheme: config.currentTheme
    readonly property string themeId: einkTheme && einkTheme.id ? einkTheme.id : "carta-day"
    readonly property string themeName: einkTheme && einkTheme.name ? einkTheme.name : "Carta Day"
    readonly property bool themeIsDark: einkTheme && einkTheme.isDark !== undefined ? einkTheme.isDark : false
    readonly property color themePaper: einkTheme && einkTheme.paper ? einkTheme.paper : "#E4E2DB"
    readonly property color themeSurface: einkTheme && einkTheme.surface ? einkTheme.surface : "#DBD8D0"
    readonly property color themeSidebar: einkTheme && einkTheme.sidebar ? einkTheme.sidebar : "#D7D4CB"
    readonly property color themeBorder: einkTheme && einkTheme.border ? einkTheme.border : "#C3BFB4"
    readonly property color themeInk: einkTheme && einkTheme.ink ? einkTheme.ink : "#1B1C19"
    readonly property color themeInkMuted: einkTheme && einkTheme.inkMuted ? einkTheme.inkMuted : "#5C5D57"
    readonly property color themeAccent: einkTheme && einkTheme.accent ? einkTheme.accent : "#2C2D29"
    readonly property color themeAccentFg: einkTheme && einkTheme.accentForeground ? einkTheme.accentForeground : "#F4F2EC"
    readonly property color themeSelection: einkTheme && einkTheme.selection ? einkTheme.selection : "#CAC5BA"

    property bool syncingContent: false
    // False until the note text is in the editor. Styling the document fires a
    // textChanged before that, which must never write an empty buffer back.
    property bool contentReady: false
    property bool syncingSearch: false
    property int cursorLine: 1
    property int cursorCol: 1
    property bool recentlySaved: false
    property string lastNotePath: ""

    function currentLineIndex() {
        const pos = Math.max(0, Math.min(editor.cursorPosition, editor.text.length))
        let line = 0
        for (let i = 0; i < pos; ++i) {
            if (editor.text.charCodeAt(i) === 10) {
                line += 1
            }
        }
        return line
    }

    function updateCursorMetrics() {
        const txt = editor.text
        const pos = Math.max(0, Math.min(editor.cursorPosition, txt.length))
        let line = 1
        let lastNewline = -1
        for (let i = 0; i < pos; ++i) {
            if (txt.charCodeAt(i) === 10) {
                line += 1
                lastNewline = i
            }
        }
        root.cursorLine = line
        root.cursorCol = pos - lastNewline
    }

    function syncEditorFromNotesSelection(res) {
        root.syncingContent = true
        editor.text = notes.content
        const maxLen = editor.length
        const selStart = Math.max(0, Math.min(res.selectionStart !== undefined ? res.selectionStart : 0, maxLen))
        const selEnd = Math.max(0, Math.min(res.selectionEnd !== undefined ? res.selectionEnd : selStart, maxLen))
        const cursorPos = Math.max(0, Math.min(res.cursorPosition !== undefined ? res.cursorPosition : selEnd, maxLen))
        if (selStart !== selEnd) {
            editor.select(selStart, selEnd)
        } else {
            editor.cursorPosition = cursorPos
        }
        root.syncingContent = false
        updateCursorMetrics()
        editor.forceActiveFocus()
    }

    function syncEditorFromNotesCursor(targetPos) {
        root.syncingContent = true
        editor.text = notes.content
        editor.cursorPosition = Math.max(0, Math.min(targetPos, editor.length))
        root.syncingContent = false
        updateCursorMetrics()
    }

    function applyWrap(prefix, suffix) {
        const res = notes.wrapSelection(editor.selectionStart, editor.selectionEnd, prefix, suffix)
        syncEditorFromNotesSelection(res)
    }

    function indentCurrentLine(outdent) {
        const lineIdx = currentLineIndex()
        const oldText = editor.text
        const oldPos = editor.cursorPosition
        if (notes.indentLine(lineIdx, outdent)) {
            const delta = notes.content.length - oldText.length
            syncEditorFromNotesCursor(Math.max(0, Math.min(notes.content.length, oldPos + delta)))
        }
    }

    function jumpToLine(zeroBasedLine) {
        const txt = editor.text
        let line = 0
        let offset = 0
        while (line < zeroBasedLine && offset < txt.length) {
            if (txt.charCodeAt(offset) === 10) {
                line += 1
            }
            offset += 1
        }
        editor.cursorPosition = Math.min(offset, editor.length)
        editor.forceActiveFocus()
        ensureCursorVisible()
    }

    function ensureCursorVisible() {
        const rect = editor.cursorRectangle
        if (!rect || rect.height <= 0) {
            return
        }
        const topPad = 56
        const bottomPad = 72
        const cursorTop = editor.y + rect.y
        const cursorBottom = cursorTop + rect.height
        const maxY = Math.max(0, editorFlickable.contentHeight - editorFlickable.height)

        if (cursorTop < editorFlickable.contentY + topPad) {
            editorFlickable.contentY = Math.max(0, cursorTop - topPad)
        } else if (cursorBottom > editorFlickable.contentY + editorFlickable.height - bottomPad) {
            editorFlickable.contentY = Math.min(maxY, cursorBottom - editorFlickable.height + bottomPad)
        }
    }

    function cycleEInkTheme() {
        const all = config.eInkThemes()
        if (!all || all.length === 0) {
            return
        }
        let idx = 0
        for (let i = 0; i < all.length; ++i) {
            if (all[i].id === root.themeId) {
                idx = (i + 1) % all.length
                break
            }
        }
        config.setTheme(all[idx].id)
        config.save()
    }

    function buildPreviewHtml(rawHtml) {
        const body = rawHtml && rawHtml.length > 0
                     ? rawHtml
                     : "<p style='opacity:0.55;'>Blank page. Write Markdown on the left to preview.</p>"
        const inkHex = root.themeInk.toString()
        const mutedHex = root.themeInkMuted.toString()
        const borderHex = root.themeBorder.toString()
        const surfaceHex = root.themeSurface.toString()
        const accentHex = root.themeAccent.toString()
        const readingFam = backend.readingFontFamily
        const monoFam = backend.monoFontFamily
        const px = Math.max(12, Math.round(config.fontSize))

        return "<html><head><style>"
            + "body { color:" + inkHex + "; font-family:'" + readingFam + "', serif; font-size:" + px + "px; }"
            + "h1, h2, h3, h4 { color:" + inkHex + "; font-weight:700; margin-top:20px; margin-bottom:10px; }"
            + "h1 { font-size:" + Math.round(px * 1.52) + "px; border-bottom:1px solid " + borderHex + "; }"
            + "h2 { font-size:" + Math.round(px * 1.28) + "px; }"
            + "h3 { font-size:" + Math.round(px * 1.12) + "px; }"
            + "p { margin-top:8px; margin-bottom:12px; }"
            + "a { color:" + accentHex + "; text-decoration:underline; }"
            + "code { background-color:" + surfaceHex + "; color:" + inkHex + "; font-family:'" + monoFam + "', monospace; font-size:" + Math.round(px * 0.88) + "px; }"
            + "pre { background-color:" + surfaceHex + "; color:" + inkHex + "; padding:12px; border:1px solid " + borderHex + "; font-family:'" + monoFam + "', monospace; }"
            + "blockquote { color:" + mutedHex + "; margin-left:14px; padding-left:12px; border-left:2px solid " + accentHex + "; font-style:italic; }"
            + "hr { border:0; border-top:1px solid " + borderHex + "; }"
            + "table { border-collapse:collapse; margin-top:10px; margin-bottom:12px; }"
            + "th, td { border:1px solid " + borderHex + "; padding:6px 10px; }"
            + "th { background-color:" + surfaceHex + "; font-weight:600; }"
            + "</style></head><body>" + body + "</body></html>"
    }

    // ---- Live Markdown editing -------------------------------------------

    // Attach (or refresh) the in-editor Markdown styling: headings grow and go
    // bold, list and task markers take the accent colour, quotes fade.
    function syncMarkdownStyle() {
        if (typeof editor === "undefined" || !editor)
            return
        if (editor.textDocument)
            backend.styleMarkdown(editor.textDocument, root.themeInk, root.themeAccent, root.themeInkMuted)
    }

    function lineBoundsAt(pos) {
        const txt = editor.text
        const p = Math.max(0, Math.min(pos, txt.length))
        const start = txt.lastIndexOf("\n", p - 1) + 1
        let end = txt.indexOf("\n", p)
        if (end < 0)
            end = txt.length
        return { start: start, end: end, pos: p }
    }

    function endListLine(bounds) {
        editor.remove(bounds.start, bounds.end)
        editor.cursorPosition = bounds.start
        return true
    }

    // Return inside a list keeps the list going; an empty item ends it.
    function continueMarkdownLine() {
        if (editor.selectionStart !== editor.selectionEnd)
            return false
        const b = lineBoundsAt(editor.cursorPosition)
        if (b.pos !== b.end)
            return false
        const line = editor.text.substring(b.start, b.end)

        const task = /^(\s*)([-*+])(\s+)\[([ xX])\]\s*(.*)$/.exec(line)
        const bullet = /^(\s*)([-*+])\s+(.*)$/.exec(line)
        const ordered = /^(\s*)(\d{1,9})([.)])\s+(.*)$/.exec(line)
        const quote = /^(\s*)>\s?(.*)$/.exec(line)

        let indent = ""
        let marker = ""
        if (task) {
            indent = task[1]
            if (task[5].trim().length === 0)
                return endListLine(b)
            marker = task[2] + " [ ] "
        } else if (bullet) {
            indent = bullet[1]
            if (bullet[3].trim().length === 0)
                return endListLine(b)
            marker = bullet[2] + " "
        } else if (ordered) {
            indent = ordered[1]
            if (ordered[4].trim().length === 0)
                return endListLine(b)
            marker = (parseInt(ordered[2], 10) + 1) + ordered[3] + " "
        } else if (quote) {
            indent = quote[1]
            if (quote[2].trim().length === 0)
                return endListLine(b)
            marker = "> "
        } else {
            return false
        }

        editor.insert(b.pos, "\n" + indent + marker)
        editor.cursorPosition = b.pos + 1 + indent.length + marker.length
        return true
    }

    // Click straight on a task box to tick or untick it.
    function toggleTaskAt(x, y) {
        if (!editor.textDocument)
            return
        const pos = editor.positionAt(x, y)
        const b = lineBoundsAt(pos)
        const line = editor.text.substring(b.start, b.end)
        if (!/^\s*[-*+]\s+\[[ xX]\]/.test(line))
            return
        const re = /\[([ xX])\]/g
        let match
        while ((match = re.exec(line)) !== null) {
            const boxStart = b.start + match.index
            if (pos < boxStart || pos > boxStart + 2)
                continue
            const saved = editor.cursorPosition
            const boxPos = boxStart + 1
            editor.remove(boxPos, boxPos + 1)
            editor.insert(boxPos, match[1] === " " ? "x" : " ")
            editor.cursorPosition = Math.min(saved, editor.length)
            return
        }
    }

    onThemeInkChanged: root.syncMarkdownStyle()

    Material.theme: root.themeIsDark ? Material.Dark : Material.Light
    Material.accent: root.themeAccent
    Material.background: root.themePaper
    Material.foreground: root.themeInk

    Component.onCompleted: {
        root.syncingContent = true
        editor.text = notes.content
        root.lastNotePath = notes.currentPath
        root.syncingContent = false
        root.syncingSearch = true
        searchField.text = notes.searchQuery
        root.syncingSearch = false
        updateCursorMetrics()
        root.syncMarkdownStyle()
        root.contentReady = true
    }

    Connections {
        target: notes

        function onContentChanged() {
            if (!root.syncingContent && editor.text !== notes.content) {
                const savedPos = editor.cursorPosition
                const savedSelStart = editor.selectionStart
                const savedSelEnd = editor.selectionEnd
                root.syncingContent = true
                editor.text = notes.content
                const maxLen = editor.length
                if (savedSelStart !== savedSelEnd) {
                    editor.select(Math.min(savedSelStart, maxLen), Math.min(savedSelEnd, maxLen))
                } else {
                    editor.cursorPosition = Math.min(savedPos, maxLen)
                }
                root.syncingContent = false
                root.updateCursorMetrics()
            }
        }

        function onCurrentNoteChanged() {
            if (notes.currentPath !== root.lastNotePath) {
                root.lastNotePath = notes.currentPath
                root.syncingContent = true
                editor.text = notes.content
                editor.cursorPosition = 0
                root.syncingContent = false
                editorFlickable.contentY = 0
                root.updateCursorMetrics()
            }
        }

        function onNoteSaved() {
            root.recentlySaved = true
            savedBadgeTimer.restart()
        }

        function onSearchQueryChanged() {
            if (!root.syncingSearch && searchField.text !== notes.searchQuery) {
                root.syncingSearch = true
                searchField.text = notes.searchQuery
                root.syncingSearch = false
            }
        }
    }

    Timer {
        id: savedBadgeTimer
        interval: 1800
        repeat: false
        onTriggered: root.recentlySaved = false
    }

    // Calibrated matte e-ink paper base
    Rectangle {
        anchors.fill: parent
        color: root.themePaper
    }

    // Hidden PBR cotton-rag paper texture feeding the e-ink paper3d shader
    Image {
        id: paperSourceImage
        source: "image://pbr/bible_page_paper"
        visible: false
        smooth: true
        mipmap: true
        cache: true
    }

    // Subtle matte e-ink paper grain & frontlight warmth overlay (low opacity so text stays razor sharp)
    ShaderEffect {
        anchors.fill: parent
        enabled: false
        visible: backend.shadersSupported
        property var source: paperSourceImage
        property real gutterSide: 0.0
        property real gutterDepth: 0.0
        property real grainAmount: config.paperGrain
        property real warmth: config.paperWarmth
        property real turnProgress: 0.0
        fragmentShader: "qrc:/shaders/paper3d.frag.qsb"
        opacity: root.themeIsDark
                 ? Math.min(0.1, 0.025 + config.paperGrain * 0.075)
                 : Math.min(0.22, 0.05 + config.paperGrain * 0.16)
    }

    // Software-backend paper texture fallback when GPU ShaderEffect is unavailable
    Image {
        anchors.fill: parent
        enabled: false
        visible: !backend.shadersSupported && config.paperGrain > 0.02
        source: "image://pbr/bible_page_paper"
        fillMode: Image.Tile
        smooth: true
        opacity: root.themeIsDark
                 ? Math.min(0.05, config.paperGrain * 0.04)
                 : Math.min(0.16, config.paperGrain * 0.14)
    }

    // Delicate frontlight warmth tint
    Rectangle {
        anchors.fill: parent
        enabled: false
        color: "#FFD28E"
        opacity: root.themeIsDark
                 ? Math.min(0.05, config.paperWarmth * 0.04)
                 : Math.min(0.11, config.paperWarmth * 0.095)
    }

    // Main calm layout: (Sidebar | Centered Editor | Optional Split Preview) + Minimal Footer
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Collapsible Left Sidebar (Notes, Search, Outline)
            Rectangle {
                id: sidebarPane
                visible: root.sidebarOpen
                Layout.preferredWidth: 274
                Layout.fillHeight: true
                color: root.themeSidebar

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    // Sidebar Header + Actions
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Label {
                            text: qsTr("Notes")
                            color: root.themeInk
                            font.pixelSize: 13
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        Repeater {
                            model: [
                                { label: qsTr("New"), action: "new" },
                                { label: qsTr("Open"), action: "open" },
                                { label: qsTr("Save"), action: "save" },
                                { label: qsTr("As…"), action: "saveas" }
                            ]

                            delegate: Rectangle {
                                id: actionChip
                                required property var modelData
                                Layout.preferredHeight: 24
                                Layout.preferredWidth: actionLbl.implicitWidth + 14
                                radius: 0
                                color: actionMouse.containsMouse ? root.themeSurface : "transparent"
                                border.width: 1
                                border.color: actionMouse.containsMouse ? root.themeAccent : root.themeBorder

                                Label {
                                    id: actionLbl
                                    anchors.centerIn: parent
                                    text: actionChip.modelData.label
                                    color: actionMouse.containsMouse ? root.themeInk : root.themeInkMuted
                                    font.pixelSize: 11
                                }

                                MouseArea {
                                    id: actionMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (actionChip.modelData.action === "new") {
                                            notes.newNote()
                                            root.focusEditor()
                                        } else if (actionChip.modelData.action === "open") {
                                            backend.openNoteDialog()
                                        } else if (actionChip.modelData.action === "save") {
                                            notes.saveCurrent()
                                        } else if (actionChip.modelData.action === "saveas") {
                                            backend.saveNoteAsDialog()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Live full-content note search
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: 0
                        color: root.themePaper
                        border.width: 1
                        border.color: searchField.activeFocus ? root.themeAccent : root.themeBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 6

                            TextField {
                                id: searchField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                placeholderText: qsTr("Search notes…")
                                placeholderTextColor: root.themeInkMuted
                                color: root.themeInk
                                selectionColor: root.themeSelection
                                selectedTextColor: root.themeInk
                                font.pixelSize: 12
                                verticalAlignment: TextInput.AlignVCenter
                                leftPadding: 0
                                rightPadding: 0
                                topPadding: 0
                                bottomPadding: 0
                                background: null
                                onTextChanged: {
                                    if (!root.syncingSearch && notes.searchQuery !== text) {
                                        root.syncingSearch = true
                                        notes.searchQuery = text
                                        root.syncingSearch = false
                                    }
                                }
                            }

                            Label {
                                visible: searchField.text.length > 0
                                text: "×"
                                color: root.themeInkMuted
                                font.pixelSize: 14
                                padding: 2

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchField.text = ""
                                        notes.searchQuery = ""
                                    }
                                }
                            }
                        }
                    }

                    // Notes List
                    ListView {
                        id: notesList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 240
                        clip: true
                        spacing: 4
                        model: notes.filteredNotes
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: noteItem
                            required property var modelData
                            readonly property bool isActive: modelData.path === notes.currentPath
                            width: notesList.width
                            height: 58
                            radius: 0
                            color: isActive
                                   ? root.themeSelection
                                   : (noteMouse.containsMouse ? root.themeSurface : "transparent")
                            border.width: isActive ? 1 : 0
                            border.color: root.themeBorder

                            MouseArea {
                                id: noteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    notes.openNote(noteItem.modelData.path)
                                    root.focusEditor()
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.topMargin: 7
                                anchors.bottomMargin: 7
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Label {
                                        Layout.fillWidth: true
                                        text: noteItem.modelData.title || qsTr("Untitled")
                                        elide: Text.ElideRight
                                        color: root.themeInk
                                        font.pixelSize: 13
                                        font.bold: noteItem.isActive
                                    }

                                    Label {
                                        text: (noteItem.modelData.wordCount || 0) + " w"
                                        color: root.themeInkMuted
                                        font.pixelSize: 11
                                    }

                                    Label {
                                        visible: noteMouse.containsMouse
                                        text: "×"
                                        color: root.themeInkMuted
                                        font.pixelSize: 13
                                        padding: 2

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: notes.deleteNote(noteItem.modelData.path)
                                        }
                                    }
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: noteItem.modelData.preview || qsTr("Empty page")
                                    elide: Text.ElideRight
                                    color: root.themeInkMuted
                                    font.pixelSize: 11
                                    opacity: 0.85
                                }
                            }
                        }

                        Label {
                            anchors.centerIn: parent
                            visible: notesList.count === 0
                            text: searchField.text.length > 0 ? qsTr("No matching notes") : qsTr("No saved notes yet")
                            color: root.themeInkMuted
                            font.pixelSize: 12
                        }
                    }

                    // Divider before Outline
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: root.themeBorder
                    }

                    Label {
                        text: qsTr("Outline")
                        color: root.themeInkMuted
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 0.8
                        Layout.fillWidth: true
                    }

                    ListView {
                        id: outlineList
                        Layout.fillWidth: true
                        Layout.preferredHeight: 152
                        clip: true
                        spacing: 2
                        model: notes.outline
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: outlineItem
                            required property var modelData
                            width: outlineList.width
                            height: 28
                            radius: 0
                            color: outlineMouse.containsMouse ? root.themeSurface : "transparent"

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: Math.min(48, Math.max(0, (outlineItem.modelData.level - 1) * 12)) + 6
                                anchors.rightMargin: 6
                                text: outlineItem.modelData.text
                                elide: Text.ElideRight
                                color: outlineItem.modelData.level === 1 ? root.themeInk : root.themeInkMuted
                                font.pixelSize: outlineItem.modelData.level === 1 ? 12 : 11
                                font.bold: outlineItem.modelData.level === 1
                            }

                            MouseArea {
                                id: outlineMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.jumpToLine(outlineItem.modelData.line)
                            }
                        }

                        Label {
                            anchors.centerIn: parent
                            visible: outlineList.count === 0
                            text: qsTr("Use # headings for outline")
                            color: root.themeInkMuted
                            font.pixelSize: 11
                            opacity: 0.72
                        }
                    }
                }
            }

            // Sidebar hairline border
            Rectangle {
                visible: root.sidebarOpen
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                color: root.themeBorder
            }

            // Distraction-Free Centered Blank-Page Editor
            Item {
                id: editorPane
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.focusEditor()
                }

                Flickable {
                    id: editorFlickable
                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: Math.max(height, editor.implicitHeight + 140)
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    TextArea {
                        id: editor
                        x: Math.max(0, Math.round((editorFlickable.width - width) * 0.5))
                        y: 0
                        width: Math.min(editorFlickable.width, Math.max(380, config.columnWidth))
                        height: Math.max(editorFlickable.height, implicitHeight + 120)
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        persistentSelection: true
                        color: root.themeInk
                        selectionColor: root.themeSelection
                        selectedTextColor: root.themeInk
                        font.family: backend.readingFontFamily
                        font.pixelSize: Math.max(12, Math.round(config.fontSize))
                        placeholderText: qsTr("Begin writing on a quiet page…")
                        placeholderTextColor: Qt.rgba(root.themeInkMuted.r, root.themeInkMuted.g, root.themeInkMuted.b, 0.52)
                        topPadding: 52
                        bottomPadding: 96
                        leftPadding: 36
                        rightPadding: 36
                        background: null

                        // Calm ink editorial caret. A still caret keeps typing
                        // smooth: no per-frame animation competes with the keys.
                        cursorDelegate: Rectangle {
                            width: 2
                            color: root.themeAccent
                            visible: editor.activeFocus
                        }

                        // A click straight on a task box ticks or unticks it.
                        TapHandler {
                            onTapped: function (point) {
                                root.toggleTaskAt(point.position.x, point.position.y)
                            }
                        }

                        onTextChanged: {
                            if (!root.contentReady)
                                return
                            if (!root.syncingContent && notes.content !== text) {
                                root.syncingContent = true
                                notes.content = text
                                root.syncingContent = false
                            }
                            root.updateCursorMetrics()
                        }

                        onCursorPositionChanged: {
                            root.updateCursorMetrics()
                            root.ensureCursorVisible()
                        }

                        Keys.onPressed: function(event) {
                            const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
                            const shift = (event.modifiers & Qt.ShiftModifier) !== 0

                            // Carry bullets, numbered lists, quotes and task
                            // boxes on to the next line.
                            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                    && !ctrl && !shift && root.continueMarkdownLine()) {
                                event.accepted = true
                                return
                            }

                            if (event.key === Qt.Key_Tab && !ctrl) {
                                root.indentCurrentLine(shift)
                                event.accepted = true
                                return
                            }
                            if (event.key === Qt.Key_Backtab) {
                                root.indentCurrentLine(true)
                                event.accepted = true
                                return
                            }

                            if (ctrl) {
                                if (event.key === Qt.Key_B) {
                                    root.applyBold()
                                    event.accepted = true
                                    return
                                }
                                if (event.key === Qt.Key_I) {
                                    root.applyItalic()
                                    event.accepted = true
                                    return
                                }
                                if (event.key === Qt.Key_K) {
                                    root.insertLink()
                                    event.accepted = true
                                    return
                                }
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.toggleCheckbox()
                                    event.accepted = true
                                    return
                                }
                                if (event.key === Qt.Key_S) {
                                    notes.saveCurrent()
                                    event.accepted = true
                                    return
                                }
                                if (event.key === Qt.Key_N) {
                                    notes.newNote()
                                    event.accepted = true
                                    return
                                }
                            }
                        }
                    }
                }
            }

            // Preview hairline divider
            Rectangle {
                visible: root.previewOpen
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                color: root.themeBorder
            }

            // Split Live Markdown Preview
            Rectangle {
                id: previewPane
                visible: root.previewOpen
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Qt.rgba(root.themeSurface.r, root.themeSurface.g, root.themeSurface.b, 0.45)

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        color: "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 16
                            spacing: 8

                            Label {
                                text: qsTr("Preview")
                                color: root.themeInkMuted
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 0.8
                                Layout.fillWidth: true
                            }

                            Label {
                                text: "×"
                                color: root.themeInkMuted
                                font.pixelSize: 15
                                padding: 4

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.togglePreview()
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: root.themeBorder
                        opacity: 0.65
                    }

                    Flickable {
                        id: previewFlickable
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: Math.max(height, previewText.implicitHeight + 100)
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        Text {
                            id: previewText
                            x: Math.max(28, Math.round((previewFlickable.width - width) * 0.5))
                            y: 36
                            width: Math.min(previewFlickable.width - 56, Math.max(320, config.columnWidth - 40))
                            textFormat: Text.RichText
                            wrapMode: Text.WordWrap
                            color: root.themeInk
                            lineHeight: Math.max(1.15, config.lineSpacing)
                            lineHeightMode: Text.ProportionalHeight
                            text: root.buildPreviewHtml(notes.renderedHtml)
                            onLinkActivated: function(link) {
                                Qt.openUrlExternally(link)
                            }
                        }
                    }
                }
            }
        }

        // Whisper-quiet hairline footer divider
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.themeBorder
            opacity: 0.6
        }

        // Calm Minimal E-Ink Footer
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            color: Qt.rgba(root.themeSurface.r, root.themeSurface.g, root.themeSurface.b, 0.55)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                // Quiet status dot
                Rectangle {
                    Layout.preferredWidth: 6
                    Layout.preferredHeight: 6
                    radius: 3
                    color: notes.dirty ? root.themeAccent : root.themeInkMuted
                    opacity: notes.dirty ? 0.9 : 0.45
                }

                Label {
                    text: notes.currentTitle || qsTr("Untitled")
                    color: root.themeInk
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    Layout.maximumWidth: 220
                }

                Label {
                    text: root.recentlySaved
                          ? qsTr("Saved")
                          : (notes.dirty ? qsTr("Edited") : qsTr("Clean"))
                    color: root.themeInkMuted
                    font.pixelSize: 11
                }

                Label {
                    text: "·"
                    color: root.themeInkMuted
                    font.pixelSize: 11
                }

                Label {
                    text: notes.wordCount + " " + qsTr("words")
                          + (notes.wordCount > 0 ? ("  ·  " + Math.max(1, Math.round(notes.wordCount / 220)) + " min") : "")
                    color: root.themeInkMuted
                    font.pixelSize: 11
                }

                Label {
                    text: "·  Ln " + root.cursorLine + ", Col " + root.cursorCol
                    color: root.themeInkMuted
                    font.pixelSize: 11
                    opacity: 0.85
                }

                Item {
                    Layout.fillWidth: true
                }

                // Quiet E-Ink Palette Switcher Pill
                Rectangle {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: themePillRow.implicitWidth + 14
                    radius: 0
                    color: themePillMouse.containsMouse ? root.themeSurface : "transparent"
                    border.width: 1
                    border.color: root.themeBorder

                    RowLayout {
                        id: themePillRow
                        anchors.centerIn: parent
                        spacing: 6

                        Rectangle {
                            Layout.preferredWidth: 8
                            Layout.preferredHeight: 8
                            radius: 4
                            color: root.themePaper
                            border.width: 1
                            border.color: root.themeAccent
                        }

                        Label {
                            text: root.themeName
                            color: root.themeInkMuted
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: themePillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cycleEInkTheme()
                    }
                }

                // Quiet Sidebar toggle pill
                Rectangle {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: notesToggleLbl.implicitWidth + 14
                    radius: 0
                    color: root.sidebarOpen ? root.themeSelection : "transparent"
                    border.width: 1
                    border.color: root.sidebarOpen ? root.themeAccent : root.themeBorder

                    Label {
                        id: notesToggleLbl
                        anchors.centerIn: parent
                        text: qsTr("Notes")
                        color: root.sidebarOpen ? root.themeInk : root.themeInkMuted
                        font.pixelSize: 11
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleSidebar()
                    }
                }

                // Quiet Preview toggle pill
                Rectangle {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: previewToggleLbl.implicitWidth + 14
                    radius: 0
                    color: root.previewOpen ? root.themeSelection : "transparent"
                    border.width: 1
                    border.color: root.previewOpen ? root.themeAccent : root.themeBorder

                    Label {
                        id: previewToggleLbl
                        anchors.centerIn: parent
                        text: qsTr("Preview")
                        color: root.previewOpen ? root.themeInk : root.themeInkMuted
                        font.pixelSize: 11
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePreview()
                    }
                }
            }
        }
    }
}
