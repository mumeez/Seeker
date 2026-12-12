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

    // Internal reactive phosphor palette
    readonly property var phosphor: config.currentPhosphor
    readonly property string phosphorId: phosphor && phosphor.id ? phosphor.id : "p3Amber"
    readonly property color phosphorBg: phosphor && phosphor.bg ? phosphor.bg : "#0D0A06"
    readonly property color phosphorInk: phosphor && phosphor.ink ? phosphor.ink : "#FFB000"
    readonly property color phosphorMuted: phosphor && phosphor.inkMuted ? phosphor.inkMuted : "#A67214"
    readonly property color phosphorSurface: phosphor && phosphor.surface ? phosphor.surface : "#16110A"
    readonly property color phosphorBorder: phosphor && phosphor.border ? phosphor.border : "#3A2A10"
    readonly property color phosphorSelection: phosphor && phosphor.selection ? phosphor.selection : "#4D3608"
    readonly property color phosphorGlow: phosphor && phosphor.glow ? phosphor.glow : "#FF9E00"

    property bool syncingContent: false
    // False until the note text is in the editor. Styling the document fires a
    // textChanged before that, which must never write an empty buffer back.
    property bool contentReady: false
    property bool syncingSearch: false
    property int cursorLine: 1
    property int cursorCol: 1
    property bool recentlySaved: false
    property real crtTime: 0.0
    property string lastNotePath: ""
    // The rendered Markdown is copied in on a short delay, so a keystroke does
    // not run the Markdown parser and a full rich-text layout every time.
    property string previewHtml: ""

    // Live Markdown styling in the editor itself (headings, lists, quotes,
    // inline bold/italic/code). The C++ highlighter keeps one per document.
    function applyMarkdownStyle() {
        if (!editor.textDocument)
            return
        backend.styleMarkdown(editor.textDocument, root.phosphorInk, root.phosphorGlow, root.phosphorMuted)
    }

    onPhosphorInkChanged: applyMarkdownStyle()
    onPhosphorGlowChanged: applyMarkdownStyle()
    onPhosphorMutedChanged: applyMarkdownStyle()

    Timer {
        id: metricsTimer
        interval: 40
        repeat: false
        onTriggered: root.updateCursorMetrics()
    }

    Timer {
        id: previewTimer
        interval: 140
        repeat: false
        onTriggered: root.previewHtml = notes.renderedHtml
    }

    onPreviewOpenChanged: {
        if (previewOpen) {
            previewTimer.stop()
            root.previewHtml = notes.renderedHtml
        }
    }

    // Return continues a list (-, *, +, 1., - [ ]) and an empty item ends it.
    function continueMarkdownList() {
        if (editor.selectionStart !== editor.selectionEnd)
            return false
        const pos = editor.cursorPosition
        const txt = editor.text
        const lineStart = txt.lastIndexOf("\n", Math.max(0, pos - 1)) + 1
        const before = txt.slice(lineStart, pos)
        const m = before.match(/^(\s*)(?:([-*+])\s+\[([ xX])\]\s+|([-*+])\s+|(\d+)([.)])\s+|(>\s?))/)
        if (!m)
            return false
        const indent = m[1] || ""
        const rest = before.slice(m[0].length)
        if (rest.trim().length === 0) {
            editor.remove(lineStart, pos)
            editor.insert(lineStart, "\n")
            editor.cursorPosition = lineStart + 1
            return true
        }
        let marker = ""
        if (m[2] !== undefined)
            marker = m[3] !== undefined ? (m[2] + " [ ] ") : (m[2] + " ")
        else if (m[5] !== undefined)
            marker = (parseInt(m[5], 10) + 1) + m[6] + " "
        else if (m[7] !== undefined)
            marker = m[7]
        const insert = "\n" + indent + marker
        editor.insert(pos, insert)
        editor.cursorPosition = pos + insert.length
        return true
    }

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
        const topPad = 48
        const bottomPad = 64
        const cursorTop = editor.y + rect.y
        const cursorBottom = cursorTop + rect.height
        const maxY = Math.max(0, editorFlickable.contentHeight - editorFlickable.height)

        if (cursorTop < editorFlickable.contentY + topPad) {
            editorFlickable.contentY = Math.max(0, cursorTop - topPad)
        } else if (cursorBottom > editorFlickable.contentY + editorFlickable.height - bottomPad) {
            editorFlickable.contentY = Math.min(maxY, cursorBottom - editorFlickable.height + bottomPad)
        }
    }

    function buildPreviewHtml(rawHtml) {
        const body = rawHtml && rawHtml.length > 0
                     ? rawHtml
                     : "<p style='opacity:0.55;'>Nothing rendered yet. Write Markdown on the left to preview.</p>"
        const inkHex = root.phosphorInk.toString()
        const mutedHex = root.phosphorMuted.toString()
        const borderHex = root.phosphorBorder.toString()
        const surfaceHex = root.phosphorSurface.toString()
        const glowHex = root.phosphorGlow.toString()
        const monoFam = backend.monoFontFamily
        const px = Math.max(12, Math.round(config.fontSize))

        return "<html><head><style>"
            + "body { color:" + inkHex + "; font-family:'" + monoFam + "', monospace; font-size:" + px + "px; }"
            + "h1, h2, h3, h4 { color:" + glowHex + "; font-weight:700; margin-top:16px; margin-bottom:8px; }"
            + "h1 { font-size:" + Math.round(px * 1.45) + "px; border-bottom:1px solid " + borderHex + "; }"
            + "h2 { font-size:" + Math.round(px * 1.24) + "px; }"
            + "h3 { font-size:" + Math.round(px * 1.1) + "px; }"
            + "p { margin-top:6px; margin-bottom:10px; }"
            + "a { color:" + glowHex + "; text-decoration:underline; }"
            + "code { background-color:" + surfaceHex + "; color:" + glowHex + "; font-family:'" + monoFam + "', monospace; }"
            + "pre { background-color:" + surfaceHex + "; color:" + inkHex + "; padding:10px; border:1px solid " + borderHex + "; }"
            + "blockquote { color:" + mutedHex + "; margin-left:12px; padding-left:10px; border-left:2px solid " + borderHex + "; }"
            + "hr { border:0; border-top:1px solid " + borderHex + "; }"
            + "table { border-collapse:collapse; margin-top:8px; margin-bottom:10px; }"
            + "th, td { border:1px solid " + borderHex + "; padding:5px 8px; }"
            + "th { background-color:" + surfaceHex + "; color:" + glowHex + "; }"
            + "</style></head><body>" + body + "</body></html>"
    }

    function isModifierKey(key) {
        return key === Qt.Key_Shift
            || key === Qt.Key_Control
            || key === Qt.Key_Alt
            || key === Qt.Key_Meta
            || key === Qt.Key_CapsLock
            || key === Qt.Key_Super_L
            || key === Qt.Key_Super_R
            || key === Qt.Key_AltGr
    }

    Material.theme: Material.Dark
    Material.accent: root.phosphorInk
    Material.background: root.phosphorBg
    Material.foreground: root.phosphorInk

    Component.onCompleted: {
        root.syncingContent = true
        editor.text = notes.content
        root.lastNotePath = notes.currentPath
        root.syncingContent = false
        root.syncingSearch = true
        searchField.text = notes.searchQuery
        root.syncingSearch = false
        updateCursorMetrics()
        root.previewHtml = notes.renderedHtml
        root.applyMarkdownStyle()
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
                if (root.previewOpen)
                    previewTimer.restart()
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

    // Lightweight CRT time driver. Flicker only needs about 24 steps a second;
    // re-running the full-screen CRT shader every frame cost more than the
    // effect is worth while typing.
    Timer {
        id: crtFlickerTimer
        interval: 42
        repeat: true
        running: config.crtEnabled && config.crtFlicker > 0.01 && root.visible
        onTriggered: root.crtTime = (root.crtTime + 0.042) % 3600.0
    }

    // Outer CRT monitor bezel housing
    Rectangle {
        anchors.fill: parent
        color: config.crtEnabled ? "#050504" : root.phosphorBg

        // Subtle recessed glass bezel frame around the CRT screen
        Rectangle {
            id: crtBezelFrame
            anchors.fill: parent
            anchors.margins: config.crtEnabled ? 6 : 0
            radius: config.crtEnabled ? 14 : 0
            color: "#090807"
            border.width: config.crtEnabled ? 1 : 0
            border.color: Qt.rgba(root.phosphorInk.r, root.phosphorInk.g, root.phosphorInk.b, 0.24)

            // Main CRT glass viewport with optional GPU ShaderEffect post-processing
            Item {
                id: crtViewport
                anchors.fill: parent
                anchors.margins: config.crtEnabled ? 4 : 0
                clip: true

                layer.enabled: config.crtEnabled && backend.shadersSupported
                layer.smooth: true
                layer.effect: ShaderEffect {
                    property var source
                    property real curvature: config.crtCurvature
                    property real scanlineIntensity: config.crtScanlines
                    property real glowIntensity: config.crtGlow
                    property real flickerIntensity: config.crtFlicker
                    property real time: root.crtTime
                    property real resolutionY: crtViewport.height
                    fragmentShader: "qrc:/shaders/crt.frag.qsb"
                }

                // Phosphor screen backdrop
                Rectangle {
                    anchors.fill: parent
                    color: root.phosphorBg
                }

                // Subtle phosphor radial inner glow behind the writing plane
                Rectangle {
                    anchors.fill: parent
                    enabled: false
                    opacity: config.crtEnabled ? 0.14 : 0.06
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(root.phosphorGlow.r, root.phosphorGlow.g, root.phosphorGlow.b, 0.18) }
                        GradientStop { position: 0.5; color: Qt.rgba(root.phosphorGlow.r, root.phosphorGlow.g, root.phosphorGlow.b, 0.05) }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.35) }
                    }
                }

                // Main vertical layout inside the CRT safe margin
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: config.crtEnabled ? 8 : 0
                    spacing: 0

                    // Primary workspace: Sidebar | Editor | Optional Split Preview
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
                            color: root.phosphorSurface

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                // Sidebar Header + Document Actions
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Label {
                                        text: qsTr("NOTES")
                                        color: root.phosphorGlow
                                        font.family: backend.monoFontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 1.4
                                        Layout.fillWidth: true
                                    }

                                    Repeater {
                                        model: [
                                            { label: qsTr("NEW"), action: "new" },
                                            { label: qsTr("OPEN"), action: "open" },
                                            { label: qsTr("SAVE"), action: "save" },
                                            { label: qsTr("AS"), action: "saveas" }
                                        ]

                                        delegate: Rectangle {
                                            id: actionChip
                                            required property var modelData
                                            Layout.preferredHeight: 22
                                            Layout.preferredWidth: actionLabel.implicitWidth + 12
                                            radius: 0
                                            color: actionMouse.containsMouse
                                                   ? Qt.rgba(root.phosphorInk.r, root.phosphorInk.g, root.phosphorInk.b, 0.2)
                                                   : "transparent"
                                            border.width: actionMouse.containsMouse ? 1 : 0
                                            border.color: root.phosphorInk

                                            Label {
                                                id: actionLabel
                                                anchors.centerIn: parent
                                                text: actionChip.modelData.label
                                                color: actionMouse.containsMouse ? root.phosphorGlow : root.phosphorInk
                                                font.family: backend.monoFontFamily
                                                font.pixelSize: 10
                                                font.bold: true
                                            }

                                            MouseArea {
                                                id: actionMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    audio.playKeyClick(1)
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

                                // Live full-content search box
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    radius: 0
                                    color: root.phosphorBg
                                    border.width: 1
                                    border.color: searchField.activeFocus ? root.phosphorInk : root.phosphorBorder

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 6
                                        spacing: 4

                                        Label {
                                            text: "/"
                                            color: root.phosphorMuted
                                            font.family: backend.monoFontFamily
                                            font.pixelSize: 12
                                            font.bold: true
                                        }

                                        TextField {
                                            id: searchField
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            placeholderText: qsTr("Search notes...")
                                            placeholderTextColor: Qt.rgba(root.phosphorMuted.r, root.phosphorMuted.g, root.phosphorMuted.b, 0.7)
                                            color: root.phosphorInk
                                            selectionColor: root.phosphorSelection
                                            selectedTextColor: root.phosphorInk
                                            font.family: backend.monoFontFamily
                                            font.pixelSize: 12
                                            verticalAlignment: TextInput.AlignVCenter
                                            leftPadding: 2
                                            rightPadding: 2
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
                                            color: root.phosphorMuted
                                            font.family: backend.monoFontFamily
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
                                        id: noteRow
                                        required property var modelData
                                        readonly property bool isActive: modelData.path === notes.currentPath
                                        width: notesList.width
                                        height: 54
                                        radius: 0
                                        color: isActive
                                               ? Qt.rgba(root.phosphorSelection.r, root.phosphorSelection.g, root.phosphorSelection.b, 0.75)
                                               : (noteMouse.containsMouse
                                                  ? Qt.rgba(root.phosphorInk.r, root.phosphorInk.g, root.phosphorInk.b, 0.09)
                                                  : "transparent")
                                        border.width: isActive ? 1 : 0
                                        border.color: root.phosphorBorder

                                        // Left phosphor accent stripe on active note
                                        Rectangle {
                                            visible: noteRow.isActive
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.topMargin: 6
                                            anchors.bottomMargin: 6
                                            width: 2
                                            radius: 1
                                            color: root.phosphorGlow
                                        }

                                        MouseArea {
                                            id: noteMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                audio.playKeyClick(2)
                                                notes.openNote(noteRow.modelData.path)
                                                root.focusEditor()
                                            }
                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 8
                                            anchors.topMargin: 6
                                            anchors.bottomMargin: 6
                                            spacing: 2

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                Label {
                                                    Layout.fillWidth: true
                                                    text: noteRow.modelData.title || qsTr("Untitled")
                                                    elide: Text.ElideRight
                                                    color: noteRow.isActive ? root.phosphorGlow : root.phosphorInk
                                                    font.family: backend.monoFontFamily
                                                    font.pixelSize: 12
                                                    font.bold: noteRow.isActive
                                                }

                                                Label {
                                                    text: (noteRow.modelData.wordCount || 0) + "W"
                                                    color: root.phosphorMuted
                                                    font.family: backend.monoFontFamily
                                                    font.pixelSize: 10
                                                }

                                                Label {
                                                    visible: noteMouse.containsMouse
                                                    text: "×"
                                                    color: root.phosphorMuted
                                                    font.family: backend.monoFontFamily
                                                    font.pixelSize: 12
                                                    padding: 2

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            audio.playBackspace()
                                                            notes.deleteNote(noteRow.modelData.path)
                                                        }
                                                    }
                                                }
                                            }

                                            Label {
                                                Layout.fillWidth: true
                                                text: noteRow.modelData.preview || qsTr("Empty note")
                                                elide: Text.ElideRight
                                                color: root.phosphorMuted
                                                font.family: backend.monoFontFamily
                                                font.pixelSize: 10
                                                opacity: 0.85
                                            }
                                        }
                                    }

                                    Label {
                                        anchors.centerIn: parent
                                        visible: notesList.count === 0
                                        text: searchField.text.length > 0 ? qsTr("NO MATCHES") : qsTr("NO SAVED NOTES")
                                        color: root.phosphorMuted
                                        font.family: backend.monoFontFamily
                                        font.pixelSize: 11
                                    }
                                }

                                // Hairline divider before Markdown Outline
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: root.phosphorBorder
                                }

                                Label {
                                    text: qsTr("OUTLINE")
                                    color: root.phosphorGlow
                                    font.family: backend.monoFontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    font.letterSpacing: 1.4
                                    Layout.fillWidth: true
                                }

                                ListView {
                                    id: outlineList
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 148
                                    clip: true
                                    spacing: 2
                                    model: notes.outline
                                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                    delegate: Rectangle {
                                        id: outlineRow
                                        required property var modelData
                                        width: outlineList.width
                                        height: 26
                                        radius: 3
                                        color: outlineMouse.containsMouse
                                               ? Qt.rgba(root.phosphorInk.r, root.phosphorInk.g, root.phosphorInk.b, 0.12)
                                               : "transparent"

                                        Label {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.leftMargin: Math.min(48, Math.max(0, (outlineRow.modelData.level - 1) * 10)) + 6
                                            anchors.rightMargin: 6
                                            text: "#".repeat(Math.max(1, Math.min(6, outlineRow.modelData.level))) + " " + outlineRow.modelData.text
                                            elide: Text.ElideRight
                                            color: outlineRow.modelData.level === 1 ? root.phosphorInk : root.phosphorMuted
                                            font.family: backend.monoFontFamily
                                            font.pixelSize: 11
                                            font.bold: outlineRow.modelData.level === 1
                                        }

                                        MouseArea {
                                            id: outlineMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                audio.playKeyClick(0)
                                                root.jumpToLine(outlineRow.modelData.line)
                                            }
                                        }
                                    }

                                    Label {
                                        anchors.centerIn: parent
                                        visible: outlineList.count === 0
                                        text: qsTr("ADD # HEADINGS")
                                        color: root.phosphorMuted
                                        font.family: backend.monoFontFamily
                                        font.pixelSize: 10
                                        opacity: 0.7
                                    }
                                }
                            }
                        }

                        // Sidebar divider
                        Rectangle {
                            visible: root.sidebarOpen
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            color: root.phosphorBorder
                        }

                        // Primary Centered Monospace Markdown Editor + Kitty Laser Cursor Trail
                        Item {
                            id: editorPane
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true

                            // Click anywhere in side margins to focus editor
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.focusEditor()
                            }

                            Flickable {
                                id: editorFlickable
                                anchors.fill: parent
                                contentWidth: width
                                contentHeight: Math.max(height, editor.implicitHeight + 120)
                                boundsBehavior: Flickable.StopAtBounds
                                clip: true
                                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                TextArea {
                                    id: editor
                                    x: Math.max(0, Math.round((editorFlickable.width - width) * 0.5))
                                    y: 0
                                    width: Math.min(editorFlickable.width, Math.max(380, config.columnWidth))
                                    height: Math.max(editorFlickable.height, implicitHeight + 96)
                                    wrapMode: TextEdit.Wrap
                                    selectByMouse: true
                                    persistentSelection: true
                                    color: root.phosphorInk
                                    selectionColor: root.phosphorSelection
                                    selectedTextColor: root.phosphorGlow
                                    font.family: backend.monoFontFamily
                                    font.pixelSize: Math.max(12, Math.round(config.fontSize))
                                    placeholderText: qsTr("# Terminal Notes\n\nWrite Markdown at phosphor speed...")
                                    placeholderTextColor: Qt.rgba(root.phosphorMuted.r, root.phosphorMuted.g, root.phosphorMuted.b, 0.5)
                                    topPadding: 36
                                    bottomPadding: 84
                                    leftPadding: 28
                                    rightPadding: 28
                                    background: null

                                    // Replaced by Kitty-style glowing block cursor + laser trail overlay
                                    cursorDelegate: Item {
                                        width: 0
                                        height: 0
                                        visible: false
                                    }

                                    onTextChanged: {
                                        if (!root.contentReady)
                                            return
                                        if (!root.syncingContent && notes.content !== text) {
                                            root.syncingContent = true
                                            notes.content = text
                                            root.syncingContent = false
                                        }
                                        // Cheap status strip: recompute line/col at most
                                        // every 40 ms, not on every single keystroke.
                                        metricsTimer.restart()
                                        if (root.previewOpen)
                                            previewTimer.restart()
                                    }

                                    onCursorPositionChanged: {
                                        metricsTimer.restart()
                                        root.ensureCursorVisible()
                                    }

                                    Keys.onPressed: function(event) {
                                        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
                                        const shift = (event.modifiers & Qt.ShiftModifier) !== 0

                                        // Mechanical switch procedural audio (once per press,
                                        // not once per auto-repeat).
                                        if (!event.isAutoRepeat && !root.isModifierKey(event.key)) {
                                            if (event.key === Qt.Key_Space) {
                                                audio.playSpacebar()
                                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                                audio.playReturn()
                                            } else if (event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) {
                                                audio.playBackspace()
                                            } else {
                                                audio.playKeyClick(Math.abs(event.key) % 6)
                                            }
                                        }

                                        // Markdown editing: Return continues the list
                                        // or task box the caret is in.
                                        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                                && !ctrl && !shift) {
                                            if (root.continueMarkdownList()) {
                                                event.accepted = true
                                                return
                                            }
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

                            // Authentic Kitty-style Laser Block Cursor Trail overlay
                            CursorTrailOverlay {
                                id: cursorTrail
                                anchors.fill: editorFlickable
                                z: 5
                                targetEditor: editor
                                contentOffsetX: editorFlickable.contentX
                                contentOffsetY: editorFlickable.contentY
                                editorOffsetX: editor.x
                                editorOffsetY: editor.y
                                enabledTrail: config.cursorTrailEnabled
                                decay: config.cursorTrailDecay
                                cursorColor: config.cursorTrailColor !== "" ? config.cursorTrailColor : root.phosphorInk
                                glowColor: config.cursorTrailColor !== "" ? config.cursorTrailColor : root.phosphorGlow
                                invertedTextColor: root.phosphorBg
                                activeFocusFlag: editor.activeFocus
                            }
                        }

                        // Preview divider
                        Rectangle {
                            visible: root.previewOpen
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            color: root.phosphorBorder
                        }

                        // Split Live Rendered Markdown Preview
                        Rectangle {
                            id: previewPane
                            visible: root.previewOpen
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: Qt.rgba(root.phosphorSurface.r, root.phosphorSurface.g, root.phosphorSurface.b, 0.52)

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 0

                                // Compact Preview Header
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    color: root.phosphorSurface

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 12
                                        spacing: 8

                                        Label {
                                            text: qsTr("PREVIEW  ·  RENDERED MARKDOWN")
                                            color: root.phosphorMuted
                                            font.family: backend.monoFontFamily
                                            font.pixelSize: 10
                                            font.bold: true
                                            font.letterSpacing: 1.2
                                            Layout.fillWidth: true
                                        }

                                        Label {
                                            text: "×"
                                            color: root.phosphorMuted
                                            font.family: backend.monoFontFamily
                                            font.pixelSize: 14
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
                                    color: root.phosphorBorder
                                }

                                Flickable {
                                    id: previewFlickable
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    contentWidth: width
                                    contentHeight: Math.max(height, previewText.implicitHeight + 80)
                                    boundsBehavior: Flickable.StopAtBounds
                                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                    Text {
                                        id: previewText
                                        x: Math.max(24, Math.round((previewFlickable.width - width) * 0.5))
                                        y: 28
                                        width: Math.min(previewFlickable.width - 48, Math.max(320, config.columnWidth - 40))
                                        textFormat: Text.RichText
                                        wrapMode: Text.WordWrap
                                        color: root.phosphorInk
                                        lineHeight: Math.max(1.1, config.lineSpacing)
                                        lineHeightMode: Text.ProportionalHeight
                                        text: root.buildPreviewHtml(root.previewHtml)
                                        onLinkActivated: function(link) {
                                            Qt.openUrlExternally(link)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Hairline divider above telemetry strip
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: root.phosphorBorder
                    }

                    // Quiet Retro-Modern Bottom Terminal Telemetry Strip
                    Rectangle {
                        id: telemetryBar
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        color: root.phosphorSurface

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            // Phosphor live status indicator dot
                            Rectangle {
                                Layout.preferredWidth: 7
                                Layout.preferredHeight: 7
                                radius: 4
                                color: notes.dirty ? root.phosphorGlow : root.phosphorInk
                                opacity: notes.dirty ? 1.0 : 0.78
                            }

                            Label {
                                text: root.recentlySaved
                                      ? qsTr("SAVED")
                                      : (notes.dirty ? qsTr("MODIFIED") : qsTr("READY"))
                                color: root.phosphorGlow
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 0.8
                            }

                            Label {
                                text: "·"
                                color: root.phosphorMuted
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                            }

                            Label {
                                text: "LN " + root.cursorLine + " / COL " + root.cursorCol
                                color: root.phosphorInk
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                            }

                            Label {
                                text: "·"
                                color: root.phosphorMuted
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                            }

                            Label {
                                text: notes.wordCount + " W"
                                color: root.phosphorInk
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                            }

                            Label {
                                visible: notes.currentTitle.length > 0
                                text: "·  " + notes.currentTitle
                                color: root.phosphorMuted
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Item {
                                visible: notes.currentTitle.length === 0
                                Layout.fillWidth: true
                            }

                            // Sidebar & Preview quiet pills
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: filesChipLbl.implicitWidth + 12
                                radius: 0
                                color: "transparent"
                                border.width: 0

                                Label {
                                    id: filesChipLbl
                                    anchors.centerIn: parent
                                    text: qsTr("NOTES")
                                    color: root.sidebarOpen ? root.phosphorGlow : root.phosphorMuted
                                    font.family: backend.monoFontFamily
                                    font.pixelSize: 10
                                    font.bold: root.sidebarOpen
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        audio.playKeyClick(0)
                                        root.toggleSidebar()
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: previewChipLbl.implicitWidth + 12
                                radius: 0
                                color: "transparent"
                                border.width: 0

                                Label {
                                    id: previewChipLbl
                                    anchors.centerIn: parent
                                    text: qsTr("MD")
                                    color: root.previewOpen ? root.phosphorGlow : root.phosphorMuted
                                    font.family: backend.monoFontFamily
                                    font.pixelSize: 10
                                    font.bold: root.previewOpen
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        audio.playKeyClick(1)
                                        root.togglePreview()
                                    }
                                }
                            }

                            Label {
                                text: "·"
                                color: root.phosphorMuted
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                            }

                            // Quick Phosphor Selector Pills: [AMBER | P31 | WHITE]
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: phosphorPillRow.implicitWidth + 8
                                radius: 0
                                color: "transparent"
                                border.width: 0

                                RowLayout {
                                    id: phosphorPillRow
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Repeater {
                                        model: [
                                            { id: "p3Amber", label: "AMBER" },
                                            { id: "p31Green", label: "P31" },
                                            { id: "p1PaperWhite", label: "WHITE" }
                                        ]

                                        delegate: Rectangle {
                                            id: phChip
                                            required property var modelData
                                            readonly property bool selected: root.phosphorId === modelData.id
                                            Layout.preferredHeight: 18
                                            Layout.preferredWidth: phChipLabel.implicitWidth + 10
                                            radius: 0
                                            color: selected
                                                   ? Qt.rgba(root.phosphorInk.r, root.phosphorInk.g, root.phosphorInk.b, 0.24)
                                                   : "transparent"

                                            Label {
                                                id: phChipLabel
                                                anchors.centerIn: parent
                                                text: phChip.modelData.label
                                                color: phChip.selected ? root.phosphorGlow : root.phosphorMuted
                                                font.family: backend.monoFontFamily
                                                font.pixelSize: 10
                                                font.bold: phChip.selected
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    audio.playKeyClick(2)
                                                    config.setTerminalPhosphor(phChip.modelData.id)
                                                    config.save()
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // [CRT] Toggle Pill
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: crtChipLbl.implicitWidth + 12
                                radius: 0
                                color: "transparent"
                                border.width: 0

                                Label {
                                    id: crtChipLbl
                                    anchors.centerIn: parent
                                    text: qsTr("CRT")
                                    color: config.crtEnabled ? root.phosphorGlow : root.phosphorMuted
                                    font.family: backend.monoFontFamily
                                    font.pixelSize: 10
                                    font.bold: config.crtEnabled
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const nextVal = !config.crtEnabled
                                        config.setCrtEnabled(nextVal)
                                        config.save()
                                        if (nextVal) {
                                            audio.playCrtPowerOn()
                                        } else {
                                            audio.playKeyClick(3)
                                        }
                                    }
                                }
                            }

                            // [LASER TRAIL] Toggle Pill
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: trailChipLbl.implicitWidth + 12
                                radius: 0
                                color: "transparent"
                                border.width: 0

                                Label {
                                    id: trailChipLbl
                                    anchors.centerIn: parent
                                    text: qsTr("LASER TRAIL")
                                    color: config.cursorTrailEnabled ? root.phosphorGlow : root.phosphorMuted
                                    font.family: backend.monoFontFamily
                                    font.pixelSize: 10
                                    font.bold: config.cursorTrailEnabled
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        audio.playKeyClick(4)
                                        config.setCursorTrailEnabled(!config.cursorTrailEnabled)
                                        config.save()
                                    }
                                }
                            }

                            // [SFX] Toggle Pill
                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: sfxChipLbl.implicitWidth + 12
                                radius: 0
                                color: "transparent"
                                border.width: 0

                                Label {
                                    id: sfxChipLbl
                                    anchors.centerIn: parent
                                    text: qsTr("SFX")
                                    color: config.soundEnabled ? root.phosphorGlow : root.phosphorMuted
                                    font.family: backend.monoFontFamily
                                    font.pixelSize: 10
                                    font.bold: config.soundEnabled
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const nextSound = !config.soundEnabled
                                        config.setSoundEnabled(nextSound)
                                        config.save()
                                        if (nextSound) {
                                            audio.playKeyClick(5)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Software-renderer CRT overlay (scanlines, phosphor vignette & curved glass sheen)
                // Active only when Qt runs on a software backend where GPU ShaderEffect is unavailable.
                Canvas {
                    id: crtSoftwareOverlay
                    anchors.fill: parent
                    z: 40
                    enabled: false
                    visible: config.crtEnabled && !backend.shadersSupported
                    property real scanStrength: config.crtScanlines
                    property real curvStrength: config.crtCurvature
                    property real glowStrength: config.crtGlow
                    property color glowTint: root.phosphorGlow
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onScanStrengthChanged: requestPaint()
                    onCurvStrengthChanged: requestPaint()
                    onGlowStrengthChanged: requestPaint()
                    onGlowTintChanged: requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        if (width < 8 || height < 8) return

                        // Subtle horizontal CRT scanlines
                        var scanAlpha = Math.max(0.0, Math.min(0.28, scanStrength * 0.36))
                        if (scanAlpha > 0.005) {
                            ctx.fillStyle = "rgba(0, 0, 0, " + scanAlpha.toFixed(3) + ")"
                            for (let y = 0; y < height; y += 3) {
                                ctx.fillRect(0, y, width, 1)
                            }
                        }

                        // Soft warm phosphor radial bloom in screen center + curved bezel vignette
                        var cx = width * 0.5
                        var cy = height * 0.48
                        var outerR = Math.max(width, height) * 0.68
                        var vig = ctx.createRadialGradient(cx, cy, outerR * 0.28, cx, cy, outerR)
                        vig.addColorStop(0.0, "rgba(0, 0, 0, 0.0)")
                        vig.addColorStop(0.70, "rgba(0, 0, 0, " + (0.08 + curvStrength * 0.14).toFixed(3) + ")")
                        vig.addColorStop(1.0, "rgba(0, 0, 0, " + (0.32 + curvStrength * 0.30).toFixed(3) + ")")
                        ctx.fillStyle = vig
                        ctx.fillRect(0, 0, width, height)

                        // Faint CRT glass specular reflection in upper-left quadrant
                        var gx = width * 0.19
                        var gy = height * 0.14
                        var gr = Math.max(width, height) * 0.34
                        var sheen = ctx.createRadialGradient(gx, gy, 0, gx, gy, gr)
                        sheen.addColorStop(0.0, "rgba(255, 245, 224, " + (0.032 + curvStrength * 0.030).toFixed(3) + ")")
                        sheen.addColorStop(1.0, "rgba(255, 245, 224, 0.0)")
                        ctx.fillStyle = sheen
                        ctx.fillRect(0, 0, width, height)
                    }
                }
            }
        }
    }
}
