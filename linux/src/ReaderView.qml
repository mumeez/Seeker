import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Window

Item {
    id: root
    objectName: "readerView"

    // Public interface required by Main.qml
    property bool sidebarOpen: false

    function toggleSidebar() {
        sidebarOpen = !sidebarOpen
    }

    function toggleSpreadMode() {
        library.setBookSpreadMode(!library.bookSpreadMode)
        if (library.bookSpreadMode) {
            audio.playLeatherCreak()
        }
    }

    function goLibrary() {
        library.closeBook()
    }

    function nextPage() {
        if (!library.hasActiveBook) return
        if (library.currentChapterIndex + 1 >= library.chapterCount) return
        triggerPageTurn(true)
        library.nextChapter()
    }

    function prevPage() {
        if (!library.hasActiveBook) return
        if (library.currentChapterIndex <= 0) return
        triggerPageTurn(false)
        library.prevChapter()
    }

    function toggleBookmark() {
        if (!library.hasActiveBook) return
        var added = library.toggleBookmark()
        audio.playRibbonSlide()
        backend.showStatus(added ? "Bookmark added" : "Bookmark removed")
    }

    // Internal UI state
    property string libraryFilter: ""
    property int sidebarTab: 0 // 0: TOC, 1: Bookmarks & Highlights, 2: Search
    property bool pdfReflowMode: false
    property int pdfDpi: 160
    property real pageTurnProgress: 0.0
    property bool turningForward: true
    property real hoverLightX: 0.34
    property real hoverLightY: 0.24
    property string selectedHighlightColor: "#E6C56B"

    Behavior on hoverLightX {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on hoverLightY {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    readonly property var themeMap: config.currentTheme
    readonly property bool spreadActive: library.hasActiveBook && library.bookSpreadMode
    readonly property var activeBinding: bible.bindingByName(config.bibleBinding)
    readonly property string leatherTextureId: (activeBinding && activeBinding.textureId)
                                               ? activeBinding.textureId
                                               : "leather_black_goatskin_albedo"
    readonly property color bindingGold: (activeBinding && activeBinding.goldFoil)
                                         ? activeBinding.goldFoil
                                         : "#E5C168"
    readonly property color bindingLiner: (activeBinding && activeBinding.linerColor)
                                          ? activeBinding.linerColor
                                          : "#18181A"

    readonly property color chromeBg: spreadActive ? "#CC1B1C1A" : (themeMap.surface || "#ECE9E2")
    readonly property color chromeBorder: spreadActive ? "#36332D" : (themeMap.border || "#D6D1C6")
    readonly property color chromeInk: spreadActive ? "#EAE4D7" : (themeMap.ink || "#1E1D1B")
    readonly property color chromeInkMuted: spreadActive ? "#9E9789" : (themeMap.inkMuted || "#6B675E")
    readonly property color chromeAccent: spreadActive ? bindingGold : (themeMap.accent || "#8A6B3E")

    readonly property color pageInk: spreadActive ? "#231E18" : (themeMap.ink || "#1E1D1B")
    readonly property color pageInkMuted: spreadActive ? "#706253" : (themeMap.inkMuted || "#6B675E")

    readonly property var highlightSwatches: [
        { name: "Gold", color: "#E6C56B" },
        { name: "Sage", color: "#8FBC94" },
        { name: "Sky",  color: "#7DA8C9" },
        { name: "Rose", color: "#D48B94" }
    ]

    readonly property var continueBook: {
        if (!library.lastOpenedBookId || library.lastOpenedBookId.length === 0) return null
        for (let i = 0; i < library.books.length; ++i) {
            if (library.books[i].id === library.lastOpenedBookId) {
                return library.books[i]
            }
        }
        return null
    }

    readonly property var filteredBooks: {
        const q = libraryFilter.trim().toLowerCase()
        if (q.length === 0) return library.books
        const out = []
        for (let i = 0; i < library.books.length; ++i) {
            const b = library.books[i]
            const hay = ((b.title || "") + " " + (b.author || "") + " " + (b.format || "")).toLowerCase()
            if (hay.indexOf(q) >= 0) out.push(b)
        }
        return out
    }

    readonly property real readingProgressRatio: {
        if (!library.hasActiveBook || library.chapterCount <= 1) return 1.0
        return Math.max(0.0, Math.min(1.0, library.currentChapterIndex / (library.chapterCount - 1)))
    }

    readonly property int spreadLeftDepth: Math.round(6 + readingProgressRatio * 9)
    readonly property int spreadRightDepth: Math.round(15 - readingProgressRatio * 9)

    // Single reading-column switch shared with the Bible view.
    readonly property bool twoColumn: config.bibleDoubleColumn

    function textFieldHasFocus() {
        var item = root.Window.activeFocusItem
        if (!item)
            return false
        return item.cursorPosition !== undefined
    }

    // Split a rich-text chapter into two balanced halves at block boundaries,
    // so a page can show two real text columns. Returns ["", ""] when the
    // chapter is too short or has no safe split point.
    function splitHtmlHalves(html) {
        if (!html || html.length < 80)
            return ["", ""]
        var marks = []
        var re = /<\/(p|h[1-6]|li|blockquote|div|tr)>|<br\s*\/?>/gi
        var m = re.exec(html)
        while (m !== null) {
            marks.push(m.index + m[0].length)
            m = re.exec(html)
        }
        if (marks.length < 2)
            return ["", ""]
        var half = html.length / 2
        var cut = -1
        for (var i = 0; i < marks.length; ++i) {
            if (marks[i] >= half) {
                cut = marks[i]
                break
            }
        }
        if (cut < 0 || cut >= html.length - 24)
            return ["", ""]
        var left = html.substring(0, cut)
        var right = html.substring(cut)
        if (left.trim().length < 24 || right.trim().length < 24)
            return ["", ""]
        return [left, right]
    }

    function triggerPageTurn(forward) {
        turningForward = forward
        audio.playPageTurn()
        if (spreadActive) {
            readerTurnAnim.stop()
            readerTurnAnim.start()
        }
        if (einkReaderFlick) einkReaderFlick.contentY = 0
        if (spreadLeftFlick) spreadLeftFlick.contentY = 0
        if (spreadRightFlick) spreadRightFlick.contentY = 0
    }

    function coverPaletteForTitle(title) {
        const palettes = [
            { bg: "#2B3A4A", accent: "#D9C398" },
            { bg: "#3F2E2B", accent: "#E0C59B" },
            { bg: "#293B33", accent: "#C9D4BE" },
            { bg: "#383242", accent: "#D7C9E0" },
            { bg: "#443A2A", accent: "#E6D2A2" },
            { bg: "#2A363B", accent: "#B8CFD6" }
        ]
        let h = 0
        const s = title || "Book"
        for (let i = 0; i < s.length; ++i) {
            h = (h * 31 + s.charCodeAt(i)) & 0x7FFFFFFF
        }
        return palettes[h % palettes.length]
    }

    function openHighlightDialog(prefillQuote) {
        if (prefillQuote && prefillQuote.length > 0) {
            highlightQuoteInput.text = prefillQuote
        } else {
            const plain = (library.currentChapterPlainText || "").trim()
            highlightQuoteInput.text = plain.length > 180 ? (plain.substr(0, 180) + "\u2026") : plain
        }
        highlightNoteInput.text = ""
        highlightPopup.open()
    }

    // Page turning from the keyboard. These stay disabled unless the reader is
    // the visible mode and no text field owns the keys.
    readonly property bool pageKeysReady: root.visible && library.hasActiveBook
                                          && !root.textFieldHasFocus()

    Shortcut { sequence: "Right"; enabled: root.pageKeysReady; onActivated: root.nextPage() }
    Shortcut { sequence: "Down"; enabled: root.pageKeysReady; onActivated: root.nextPage() }
    Shortcut { sequence: "Space"; enabled: root.pageKeysReady; onActivated: root.nextPage() }
    Shortcut { sequence: "PgDown"; enabled: root.pageKeysReady; onActivated: root.nextPage() }
    Shortcut { sequence: "Left"; enabled: root.pageKeysReady; onActivated: root.prevPage() }
    Shortcut { sequence: "Up"; enabled: root.pageKeysReady; onActivated: root.prevPage() }
    Shortcut { sequence: "PgUp"; enabled: root.pageKeysReady; onActivated: root.prevPage() }

    SequentialAnimation {
        id: readerTurnAnim
        NumberAnimation {
            target: root
            property: "pageTurnProgress"
            from: root.turningForward ? 0.002 : 0.998
            to: root.turningForward ? 0.998 : 0.002
            duration: 420
            easing.type: Easing.InOutCubic
        }
        PropertyAction {
            target: root
            property: "pageTurnProgress"
            value: 0.0
        }
    }

    // Hidden PBR textures for 3D Book Spread & E-Ink grain
    Image {
        id: readerLeatherImg
        source: "image://pbr/" + root.leatherTextureId
        visible: false
        smooth: true
    }
    Image {
        id: readerNormalImg
        source: "image://pbr/leather_pebble_normal"
        visible: false
        smooth: true
    }
    Image {
        id: readerPaperImg
        source: "image://pbr/bible_page_paper"
        visible: false
        smooth: true
    }

    // =========================================================================
    // BACKGROUND CANVAS (Matte E-Ink Paper OR Soft Charcoal Desk for 3D Book)
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: root.spreadActive ? "#151614" : (root.themeMap.paper || "#F4F1EA")
        Behavior on color { ColorAnimation { duration: 220 } }
    }

    Image {
        anchors.fill: parent
        visible: root.spreadActive
        source: "image://pbr/desk_eink_black_paper"
        fillMode: Image.Tile
        smooth: true
        opacity: 0.96
    }

    Canvas {
        anchors.fill: parent
        visible: root.spreadActive
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var cx = width * 0.5
            var cy = height * 0.44
            var outerR = Math.max(width, height) * 0.78
            var grad = ctx.createRadialGradient(cx, cy, outerR * 0.08, cx, cy, outerR)
            grad.addColorStop(0.0, "rgba(255, 234, 198, 0.07)")
            grad.addColorStop(0.45, "rgba(255, 224, 180, 0.02)")
            grad.addColorStop(0.82, "rgba(0, 0, 0, 0.28)")
            grad.addColorStop(1.0, "rgba(0, 0, 0, 0.56)")
            ctx.fillStyle = grad
            ctx.fillRect(0, 0, width, height)
        }
    }

    ShaderEffect {
        anchors.fill: parent
        visible: !root.spreadActive && backend.shadersSupported && (config.paperGrain > 0.02 || config.paperWarmth > 0.02)
        opacity: root.themeMap.isDark ? 0.08 : 0.20
        property var source: readerPaperImg
        property real gutterSide: 0.0
        property real gutterDepth: 0.0
        property real grainAmount: config.paperGrain
        property real warmth: config.paperWarmth
        property real turnProgress: 0.0
        fragmentShader: "qrc:/shaders/paper3d.frag.qsb"
    }

    // =========================================================================
    // STATE 1: MATTE E-INK LIBRARY GRID (!library.hasActiveBook)
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        visible: !library.hasActiveBook
        spacing: 0

        // Library Top Action Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            color: root.themeMap.surface || "#ECE9E2"

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: root.themeMap.border || "#D6D1C6"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 10

                Label {
                    text: "Library"
                    color: root.themeMap.ink || "#1E1D1B"
                    font.family: backend.readingFontFamily
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: countLbl.implicitWidth + 14
                    radius: 2
                    color: root.themeMap.selection || "#E2DDD1"
                    Label {
                        id: countLbl
                        anchors.centerIn: parent
                        text: library.books.length + (library.books.length === 1 ? " book" : " books")
                        color: root.themeMap.inkMuted || "#6B675E"
                        font.pixelSize: 11
                    }
                }

                Item { Layout.fillWidth: true }

                TextField {
                    id: libSearchField
                    Layout.preferredWidth: 230
                    Layout.preferredHeight: 32
                    placeholderText: "Filter title, author, format\u2026"
                    placeholderTextColor: root.themeMap.inkMuted || "#6B675E"
                    text: root.libraryFilter
                    onTextChanged: root.libraryFilter = text
                    font.pixelSize: 12
                    color: root.themeMap.ink || "#1E1D1B"
                    verticalAlignment: TextInput.AlignVCenter
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 10
                    rightPadding: 10
                    background: Rectangle {
                        radius: 2
                        color: root.themeMap.paper || "#F4F1EA"
                        border.color: libSearchField.activeFocus
                                      ? (root.themeMap.accent || "#2C2D29")
                                      : (root.themeMap.border || "#D6D1C6")
                        border.width: 1
                    }
                }

                Button {
                    id: refreshLibBtn
                    Layout.preferredHeight: 32
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 12
                    rightPadding: 12
                    focusPolicy: Qt.NoFocus
                    onClicked: {
                        library.refreshLibrary()
                        backend.showStatus("Library refreshed")
                    }
                    background: Rectangle {
                        radius: 2
                        color: refreshLibBtn.hovered
                               ? (root.themeMap.selection || "#E2DDD1")
                               : (root.themeMap.paper || "#F4F1EA")
                        border.color: root.themeMap.border || "#D6D1C6"
                        border.width: 1
                    }
                    contentItem: Label {
                        text: "Refresh"
                        color: root.themeMap.ink || "#1E1D1B"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Button {
                    id: importMenuBtn
                    Layout.preferredHeight: 32
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 14
                    rightPadding: 14
                    focusPolicy: Qt.NoFocus
                    onClicked: importMenu.open()
                    background: Rectangle {
                        radius: 2
                        color: importMenuBtn.hovered
                               ? Qt.darker(root.themeMap.accent || "#2C2D29", 1.12)
                               : (root.themeMap.accent || "#2C2D29")
                    }
                    contentItem: Label {
                        text: "+ Import"
                        color: root.themeMap.accentForeground || "#F4F2EC"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    Menu {
                        id: importMenu
                        y: importMenuBtn.height + 4
                        MenuItem {
                            text: "Import File(s) (EPUB, PDF, TXT, MD)\u2026"
                            onTriggered: backend.importBookFileDialog()
                        }
                        MenuItem {
                            text: "Import Folder\u2026"
                            onTriggered: backend.importBookFolderDialog()
                        }
                        MenuSeparator {}
                        MenuItem {
                            text: "Link E-Book Folder\u2026"
                            onTriggered: backend.linkBookFolderDialog()
                        }
                    }
                }
            }
        }

        // Library Scroll Content (Continue Reading + Book Grid / Empty State)
        Flickable {
            id: libraryFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: libraryCol.implicitHeight + 56
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: libraryCol
                width: Math.min(libraryFlick.width - 48, 1200)
                anchors.horizontalCenter: parent.horizontalCenter
                y: 24
                spacing: 24

                // Linked folder status hint if configured
                RowLayout {
                    visible: library.linkedDir.length > 0
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                        text: "Linked folder:"
                        color: root.themeMap.inkMuted || "#6B675E"
                        font.pixelSize: 11
                    }
                    Label {
                        text: library.linkedDir
                        color: root.themeMap.ink || "#1E1D1B"
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                        Layout.fillWidth: true
                    }
                }

                // CONTINUE READING HERO CARD
                Rectangle {
                    visible: root.continueBook !== null && root.libraryFilter.trim().length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 152
                    radius: 2
                    color: root.themeMap.surface || "#ECE9E2"
                    border.color: root.themeMap.border || "#D6D1C6"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 20

                        // Cover thumbnail
                        Rectangle {
                            Layout.preferredWidth: 82
                            Layout.preferredHeight: 116
                            radius: 2
                            clip: true
                            color: root.continueBook
                                   ? root.coverPaletteForTitle(root.continueBook.title).bg
                                   : "#2B3A4A"
                            border.color: "#22000000"
                            border.width: 1

                            Image {
                                anchors.fill: parent
                                visible: root.continueBook && (root.continueBook.coverPath || "").length > 0
                                source: (root.continueBook && root.continueBook.coverPath)
                                        ? ("file://" + root.continueBook.coverPath)
                                        : ""
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                            }

                            Label {
                                anchors.fill: parent
                                anchors.margins: 8
                                visible: !root.continueBook || !(root.continueBook.coverPath || "").length
                                text: root.continueBook ? (root.continueBook.title || "") : ""
                                color: "#F2E9D8"
                                font.family: backend.readingFontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                wrapMode: Text.WordWrap
                                verticalAlignment: Text.AlignVCenter
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Label {
                                text: "CONTINUE READING"
                                color: root.themeMap.accent || "#8A6B3E"
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1.4
                            }

                            Label {
                                Layout.fillWidth: true
                                text: root.continueBook ? (root.continueBook.title || "") : ""
                                color: root.themeMap.ink || "#1E1D1B"
                                font.family: backend.readingFontFamily
                                font.pixelSize: 20
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Label {
                                Layout.fillWidth: true
                                text: root.continueBook
                                      ? ((root.continueBook.author || "Unknown Author")
                                         + "  \u00B7  "
                                         + (root.continueBook.format || "").toUpperCase()
                                         + "  \u00B7  "
                                         + Math.round(root.continueBook.progressPercent || 0) + "% read")
                                      : ""
                                color: root.themeMap.inkMuted || "#6B675E"
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            // Progress bar
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.maximumWidth: 360
                                Layout.preferredHeight: 5
                                Layout.topMargin: 4
                                radius: 3
                                color: root.themeMap.border || "#D6D1C6"

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: parent.width * Math.max(0.03, Math.min(1.0, root.continueBook ? (root.continueBook.progress || 0) : 0))
                                    radius: 3
                                    color: root.themeMap.accent || "#8A6B3E"
                                }
                            }
                        }

                        Button {
                            id: resumeBookBtn
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredHeight: 34
                            topPadding: 0
                            bottomPadding: 0
                            leftPadding: 16
                            rightPadding: 16
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                if (root.continueBook) {
                                    audio.playLeatherCreak()
                                    library.openBook(root.continueBook.id)
                                }
                            }
                            background: Rectangle {
                                radius: 2
                                color: resumeBookBtn.hovered
                                       ? Qt.darker(root.themeMap.accent || "#2C2D29", 1.12)
                                       : (root.themeMap.accent || "#2C2D29")
                            }
                            contentItem: Label {
                                text: "Resume \u203A"
                                color: root.themeMap.accentForeground || "#F4F2EC"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                // EMPTY STATE
                Rectangle {
                    visible: library.books.length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 320
                    radius: 2
                    color: root.themeMap.surface || "#ECE9E2"
                    border.color: root.themeMap.border || "#D6D1C6"
                    border.width: 1

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 48, 460)
                        spacing: 12

                        // Crisp custom open-book emblem (immune to system font glyph fallback)
                        Canvas {
                            id: emptyBookIcon
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 48
                            Layout.preferredHeight: 36
                            property color strokeCol: root.themeMap.accent || "#2C2D29"
                            onStrokeColChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = strokeCol.toString()
                                ctx.lineWidth = 1.8
                                ctx.lineCap = "round"
                                ctx.lineJoin = "round"
                                // Left page
                                ctx.beginPath()
                                ctx.moveTo(24, 9)
                                ctx.quadraticCurveTo(15, 5, 5, 7)
                                ctx.lineTo(5, 29)
                                ctx.quadraticCurveTo(15, 27, 24, 31)
                                // Right page
                                ctx.moveTo(24, 9)
                                ctx.quadraticCurveTo(33, 5, 43, 7)
                                ctx.lineTo(43, 29)
                                ctx.quadraticCurveTo(33, 27, 24, 31)
                                // Center spine
                                ctx.moveTo(24, 9)
                                ctx.lineTo(24, 31)
                                ctx.stroke()
                                // Subtle page text lines
                                ctx.globalAlpha = 0.45
                                ctx.lineWidth = 1.2
                                ctx.beginPath()
                                ctx.moveTo(10, 14); ctx.lineTo(19, 14)
                                ctx.moveTo(10, 19); ctx.lineTo(19, 19)
                                ctx.moveTo(10, 24); ctx.lineTo(17, 24)
                                ctx.moveTo(29, 14); ctx.lineTo(38, 14)
                                ctx.moveTo(29, 19); ctx.lineTo(38, 19)
                                ctx.moveTo(29, 24); ctx.lineTo(36, 24)
                                ctx.stroke()
                            }
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Your quiet reading room is empty"
                            color: root.themeMap.ink || "#1E1D1B"
                            font.family: backend.readingFontFamily
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                        }
                        Label {
                            Layout.fillWidth: true
                            text: "Import EPUB, PDF, TXT, or Markdown books into your Seeker library, or link an existing e-book folder for automatic syncing."
                            color: root.themeMap.inkMuted || "#6B675E"
                            font.pixelSize: 13
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                        }
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 10
                            spacing: 10
                            Button {
                                id: emptyImportBooksBtn
                                Layout.preferredHeight: 34
                                topPadding: 0
                                bottomPadding: 0
                                leftPadding: 16
                                rightPadding: 16
                                focusPolicy: Qt.NoFocus
                                onClicked: backend.importBookFileDialog()
                                background: Rectangle {
                                    radius: 2
                                    color: emptyImportBooksBtn.hovered
                                           ? Qt.darker(root.themeMap.accent || "#2C2D29", 1.12)
                                           : (root.themeMap.accent || "#2C2D29")
                                }
                                contentItem: Label {
                                    text: "Import E-Books\u2026"
                                    color: root.themeMap.accentForeground || "#F4F2EC"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            Button {
                                id: emptyImportFolderBtn
                                Layout.preferredHeight: 34
                                topPadding: 0
                                bottomPadding: 0
                                leftPadding: 14
                                rightPadding: 14
                                focusPolicy: Qt.NoFocus
                                onClicked: backend.importBookFolderDialog()
                                background: Rectangle {
                                    radius: 2
                                    color: emptyImportFolderBtn.hovered
                                           ? (root.themeMap.selection || "#E2DDD1")
                                           : (root.themeMap.paper || "#F4F1EA")
                                    border.color: root.themeMap.border || "#D6D1C6"
                                    border.width: 1
                                }
                                contentItem: Label {
                                    text: "Import Folder\u2026"
                                    color: root.themeMap.ink || "#1E1D1B"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            Button {
                                id: emptyLinkFolderBtn
                                Layout.preferredHeight: 34
                                topPadding: 0
                                bottomPadding: 0
                                leftPadding: 14
                                rightPadding: 14
                                focusPolicy: Qt.NoFocus
                                onClicked: backend.linkBookFolderDialog()
                                background: Rectangle {
                                    radius: 2
                                    color: emptyLinkFolderBtn.hovered
                                           ? (root.themeMap.selection || "#E2DDD1")
                                           : "transparent"
                                    border.color: root.themeMap.border || "#D6D1C6"
                                    border.width: 1
                                }
                                contentItem: Label {
                                    text: "Link Folder\u2026"
                                    color: root.themeMap.ink || "#1E1D1B"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }
                }

                // RESPONSIVE MATTE BOOK COVER GRID
                ColumnLayout {
                    visible: library.books.length > 0
                    Layout.fillWidth: true
                    spacing: 12

                    Label {
                        text: root.libraryFilter.trim().length > 0
                              ? ("MATCHING BOOKS (" + root.filteredBooks.length + ")")
                              : "ALL BOOKS"
                        color: root.themeMap.inkMuted || "#6B675E"
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.4
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: Math.max(2, Math.floor((libraryCol.width + 18) / 192))
                        columnSpacing: 18
                        rowSpacing: 22

                        Repeater {
                            model: root.filteredBooks
                            delegate: Item {
                                id: bookCard
                                required property var modelData
                                readonly property var pal: root.coverPaletteForTitle(modelData.title)
                                Layout.fillWidth: true
                                Layout.preferredHeight: 288

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 2
                                    color: cardMouse.containsMouse
                                           ? (root.themeMap.surface || "#ECE9E2")
                                           : "transparent"
                                    border.color: cardMouse.containsMouse
                                                  ? (root.themeMap.border || "#D6D1C6")
                                                  : "transparent"
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 8

                                        // Matte Book Cover Tile
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 204
                                            radius: 2
                                            clip: true
                                            color: bookCard.pal.bg
                                            border.color: "#2A000000"
                                            border.width: 1

                                            // Book cover artwork when extracted
                                            Image {
                                                anchors.fill: parent
                                                visible: (bookCard.modelData.coverPath || "").length > 0
                                                source: bookCard.modelData.coverPath
                                                        ? ("file://" + bookCard.modelData.coverPath)
                                                        : ""
                                                fillMode: Image.PreserveAspectCrop
                                                smooth: true
                                            }

                                            // Typographic cover fallback
                                            Item {
                                                anchors.fill: parent
                                                visible: !(bookCard.modelData.coverPath || "").length

                                                // Subtle spine groove on left
                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    width: 10
                                                    color: "#28000000"
                                                }
                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.leftMargin: 10
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    width: 1
                                                    color: "#22FFFFFF"
                                                }

                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 18
                                                    anchors.rightMargin: 12
                                                    anchors.topMargin: 18
                                                    anchors.bottomMargin: 16
                                                    spacing: 8

                                                    Rectangle {
                                                        Layout.preferredWidth: 28
                                                        Layout.preferredHeight: 2
                                                        color: bookCard.pal.accent
                                                        opacity: 0.8
                                                    }
                                                    Label {
                                                        Layout.fillWidth: true
                                                        text: bookCard.modelData.title || "Untitled"
                                                        color: "#F3ECE0"
                                                        font.family: backend.readingFontFamily
                                                        font.pixelSize: 15
                                                        font.weight: Font.DemiBold
                                                        wrapMode: Text.WordWrap
                                                        maximumLineCount: 4
                                                        elide: Text.ElideRight
                                                    }
                                                    Item { Layout.fillHeight: true }
                                                    Label {
                                                        Layout.fillWidth: true
                                                        text: bookCard.modelData.author || ""
                                                        color: bookCard.pal.accent
                                                        font.pixelSize: 11
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }

                                            // Format badge (EPUB / PDF / TXT / MD)
                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                anchors.margins: 7
                                                width: fmtLbl.implicitWidth + 10
                                                height: 18
                                                radius: 4
                                                color: "#CC161614"
                                                Label {
                                                    id: fmtLbl
                                                    anchors.centerIn: parent
                                                    text: (bookCard.modelData.format || "").toUpperCase()
                                                    color: "#EDE7DA"
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                    font.letterSpacing: 0.8
                                                }
                                            }

                                            // Subtle hover remove action
                                            Rectangle {
                                                visible: cardMouse.containsMouse && !bookCard.modelData.isLinked
                                                anchors.top: parent.top
                                                anchors.left: parent.left
                                                anchors.margins: 7
                                                width: 22
                                                height: 22
                                                radius: 2
                                                color: removeMouse.containsMouse ? "#C84B4B" : "#BB181816"
                                                Label {
                                                    anchors.centerIn: parent
                                                    text: "\u2715"
                                                    color: "#F5F2EB"
                                                    font.pixelSize: 10
                                                }
                                                MouseArea {
                                                    id: removeMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: library.removeBook(bookCard.modelData.id)
                                                }
                                            }
                                        }

                                        // Book Title & Author
                                        Label {
                                            Layout.fillWidth: true
                                            text: bookCard.modelData.title || "Untitled"
                                            color: root.themeMap.ink || "#1E1D1B"
                                            font.pixelSize: 13
                                            font.weight: Font.Medium
                                            maximumLineCount: 2
                                            wrapMode: Text.WordWrap
                                            elide: Text.ElideRight
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: bookCard.modelData.author || "Unknown Author"
                                            color: root.themeMap.inkMuted || "#6B675E"
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }

                                        // Reading progress bar
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 3
                                            radius: 2
                                            color: root.themeMap.border || "#D6D1C6"

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: parent.width * Math.max(0.0, Math.min(1.0, bookCard.modelData.progress || 0))
                                                radius: 2
                                                color: root.themeMap.accent || "#8A6B3E"
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: cardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        z: -1
                                        onClicked: {
                                            audio.playLeatherCreak()
                                            library.openBook(bookCard.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // STATE 2: FOCUSED E-READER + 3D PHYSICAL BOOK SPREAD (library.hasActiveBook)
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        visible: library.hasActiveBook
        spacing: 0

        // Quiet Top Reader Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            color: root.chromeBg

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: root.chromeBorder
                opacity: 0.75
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 14
                spacing: 8

                Button {
                    Layout.preferredHeight: 28
                    flat: true
                    focusPolicy: Qt.NoFocus
                    onClicked: root.goLibrary()
                    contentItem: Label {
                        text: "\u2190 Library"
                        color: root.chromeInk
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Button {
                    id: readerSidebarBtn
                    Layout.preferredHeight: 28
                    focusPolicy: Qt.NoFocus
                    onClicked: root.toggleSidebar()
                    background: Rectangle {
                        radius: 2
                        color: root.sidebarOpen
                               ? (root.spreadActive ? "#302B20" : (root.themeMap.selection || "#E4DFD3"))
                               : (readerSidebarBtn.hovered ? "#14888888" : "transparent")
                        border.color: root.sidebarOpen ? root.chromeAccent : root.chromeBorder
                        border.width: 1
                    }
                    contentItem: Label {
                        text: "Contents"
                        color: root.sidebarOpen ? root.chromeAccent : root.chromeInk
                        font.pixelSize: 11
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 18
                    color: root.chromeBorder
                }

                Label {
                    Layout.fillWidth: true
                    text: (library.activeBook.title || "")
                          + (library.currentChapterTitle.length > 0 ? ("  \u00B7  " + library.currentChapterTitle) : "")
                    color: root.chromeInk
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                // PDF Controls: Reflow Toggle & DPI Zoom
                RowLayout {
                    visible: library.activeBookIsPdf
                    spacing: 4

                    Button {
                        id: reflowBtn
                        Layout.preferredHeight: 28
                        focusPolicy: Qt.NoFocus
                        onClicked: root.pdfReflowMode = !root.pdfReflowMode
                        background: Rectangle {
                            radius: 2
                            color: root.pdfReflowMode
                                   ? (root.spreadActive ? "#302B20" : (root.themeMap.selection || "#E4DFD3"))
                                   : "transparent"
                            border.color: root.pdfReflowMode ? root.chromeAccent : root.chromeBorder
                            border.width: 1
                        }
                        contentItem: Label {
                            text: root.pdfReflowMode ? "PDF Pages" : "E-Ink Reflow"
                            color: root.pdfReflowMode ? root.chromeAccent : root.chromeInk
                            font.pixelSize: 11
                            leftPadding: 8
                            rightPadding: 8
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    ToolButton {
                        id: pdfZoomOutBtn
                        visible: !root.pdfReflowMode
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        text: "\u2212"
                        focusPolicy: Qt.NoFocus
                        onClicked: root.pdfDpi = Math.max(100, root.pdfDpi - 30)
                        contentItem: Label {
                            text: pdfZoomOutBtn.text
                            color: root.chromeInk
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    ToolButton {
                        id: pdfZoomInBtn
                        visible: !root.pdfReflowMode
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        text: "+"
                        focusPolicy: Qt.NoFocus
                        onClicked: root.pdfDpi = Math.min(260, root.pdfDpi + 30)
                        contentItem: Label {
                            text: pdfZoomInBtn.text
                            color: root.chromeInk
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                // 3D Physical Book Spread Toggle
                Button {
                    id: spreadBtn
                    Layout.preferredHeight: 28
                    focusPolicy: Qt.NoFocus
                    onClicked: root.toggleSpreadMode()
                    background: Rectangle {
                        radius: 2
                        color: root.spreadActive ? "#2D281E" : (spreadBtn.hovered ? "#14888888" : "transparent")
                        border.color: root.spreadActive ? root.bindingGold : root.chromeBorder
                        border.width: 1
                    }
                    contentItem: Label {
                        text: root.spreadActive ? "3D Book" : "E-Ink"
                        color: root.spreadActive ? root.bindingGold : root.chromeInk
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Toggle Interactive 3D Physical Book Spread"
                }

                // Quick Highlight Capture Button
                Button {
                    id: hlCaptureBtn
                    Layout.preferredHeight: 28
                    focusPolicy: Qt.NoFocus
                    onClicked: root.openHighlightDialog("")
                    background: Rectangle {
                        radius: 2
                        color: hlCaptureBtn.hovered ? "#14888888" : "transparent"
                        border.color: root.chromeBorder
                        border.width: 1
                    }
                    contentItem: Label {
                        text: "+ Highlight"
                        color: root.chromeInk
                        font.pixelSize: 11
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                // Bookmark Toggle
                ToolButton {
                    id: bookmarkBtn
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    text: library.currentChapterBookmarked ? "\u2605" : "\u2606"
                    font.pixelSize: 16
                    focusPolicy: Qt.NoFocus
                    onClicked: root.toggleBookmark()
                    contentItem: Label {
                        text: bookmarkBtn.text
                        font: bookmarkBtn.font
                        color: library.currentChapterBookmarked ? root.chromeAccent : root.chromeInkMuted
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: library.currentChapterBookmarked ? "Remove Bookmark" : "Bookmark Chapter"
                }
            }
        }

        // =====================================================================
        // BODY: COLLAPSIBLE LEFT SIDEBAR + READING STAGE
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // COLLAPSIBLE LEFT SIDEBAR (TOC, Bookmarks & Highlights, Search)
            Rectangle {
                id: readerSidebar
                Layout.preferredWidth: root.sidebarOpen ? 304 : 0
                Layout.fillHeight: true
                clip: true
                color: root.spreadActive ? "#1A1B19" : (root.themeMap.sidebar || "#EBE7DF")

                Behavior on Layout.preferredWidth {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 1
                    color: root.chromeBorder
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10
                    visible: readerSidebar.width > 40

                    // Sidebar Tabs
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: ["TOC", "Notes", "Search"]
                            delegate: Button {
                                id: rTabBtn
                                required property string modelData
                                required property int index
                                readonly property bool active: root.sidebarTab === index
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                focusPolicy: Qt.NoFocus
                                onClicked: root.sidebarTab = index
                                background: Rectangle {
                                    radius: 2
                                    color: rTabBtn.active
                                           ? (root.spreadActive ? "#2B2922" : (root.themeMap.selection || "#E2DDD1"))
                                           : "transparent"
                                    border.color: rTabBtn.active ? root.chromeAccent : root.chromeBorder
                                    border.width: 1
                                }
                                contentItem: Label {
                                    text: rTabBtn.modelData
                                    color: rTabBtn.active ? root.chromeAccent : root.chromeInkMuted
                                    font.pixelSize: 11
                                    font.weight: rTabBtn.active ? Font.DemiBold : Font.Normal
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }

                    // TAB 0: TABLE OF CONTENTS
                    ListView {
                        visible: root.sidebarTab === 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        model: library.activeToc
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: tocItem
                            required property var modelData
                            readonly property bool current: modelData.index === library.currentChapterIndex
                            width: ListView.view.width
                            height: 32
                            radius: 2
                            color: current
                                   ? (root.spreadActive ? "#2D291F" : (root.themeMap.selection || "#E2DDD1"))
                                   : (tocMouse.containsMouse ? "#12888888" : "transparent")

                            Label {
                                anchors.fill: parent
                                anchors.leftMargin: 10 + Math.min(3, tocItem.modelData.level || 0) * 14
                                anchors.rightMargin: 8
                                text: tocItem.modelData.title || ("Section " + (tocItem.modelData.index + 1))
                                color: tocItem.current ? root.chromeAccent : root.chromeInk
                                font.pixelSize: 12
                                font.weight: tocItem.current ? Font.DemiBold : Font.Normal
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: tocMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.triggerPageTurn(tocItem.modelData.index >= library.currentChapterIndex)
                                    library.goToChapter(tocItem.modelData.index)
                                }
                            }
                        }
                    }

                    // TAB 1: BOOKMARKS & HIGHLIGHTS + EXPORT TO MARKDOWN
                    ColumnLayout {
                        visible: root.sidebarTab === 1
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8

                        Button {
                            id: exportNotesBtn
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            topPadding: 0
                            bottomPadding: 0
                            focusPolicy: Qt.NoFocus
                            onClicked: backend.exportAnnotationsDialog()
                            background: Rectangle {
                                radius: 2
                                color: exportNotesBtn.hovered
                                       ? Qt.darker(root.chromeAccent, 1.12)
                                       : root.chromeAccent
                            }
                            contentItem: Label {
                                text: "Export Notes to Markdown\u2026"
                                color: root.spreadActive ? "#151614" : (root.themeMap.accentForeground || "#F4F2EC")
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        Flickable {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            contentWidth: width
                            contentHeight: annCol.implicitHeight + 16
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            ColumnLayout {
                                id: annCol
                                width: parent.width
                                spacing: 8

                                Label {
                                    text: "BOOKMARKS (" + library.activeBookmarks.length + ")"
                                    color: root.chromeInkMuted
                                    font.pixelSize: 10
                                    font.letterSpacing: 1.2
                                }

                                Repeater {
                                    model: library.activeBookmarks
                                    delegate: Rectangle {
                                        id: bmCard
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: bmCol.implicitHeight + 14
                                        radius: 2
                                        color: bmMouse.containsMouse
                                               ? (root.spreadActive ? "#282924" : (root.themeMap.selection || "#E2DDD1"))
                                               : (root.spreadActive ? "#222320" : (root.themeMap.paper || "#F4F1EA"))
                                        border.color: root.chromeBorder
                                        border.width: 1

                                        ColumnLayout {
                                            id: bmCol
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 2
                                            Label {
                                                Layout.fillWidth: true
                                                text: "\u2605  " + (bmCard.modelData.chapterTitle || ("Chapter " + (bmCard.modelData.chapterIndex + 1)))
                                                color: root.chromeAccent
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                            Label {
                                                Layout.fillWidth: true
                                                visible: (bmCard.modelData.snippet || "").length > 0
                                                text: bmCard.modelData.snippet || ""
                                                color: root.chromeInkMuted
                                                font.pixelSize: 11
                                                maximumLineCount: 2
                                                wrapMode: Text.WordWrap
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: bmMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.triggerPageTurn(true)
                                                library.goToChapter(bmCard.modelData.chapterIndex)
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    Layout.topMargin: 4
                                    color: root.chromeBorder
                                    opacity: 0.6
                                }

                                Label {
                                    text: "HIGHLIGHTS (" + library.activeHighlights.length + ")"
                                    color: root.chromeInkMuted
                                    font.pixelSize: 10
                                    font.letterSpacing: 1.2
                                }

                                Repeater {
                                    model: library.activeHighlights
                                    delegate: Rectangle {
                                        id: rHlCard
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: rHlRow.implicitHeight + 16
                                        radius: 2
                                        color: root.spreadActive ? "#222320" : (root.themeMap.paper || "#F4F1EA")
                                        border.color: root.chromeBorder
                                        border.width: 1

                                        RowLayout {
                                            id: rHlRow
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 8

                                            Rectangle {
                                                Layout.preferredWidth: 4
                                                Layout.fillHeight: true
                                                radius: 2
                                                color: rHlCard.modelData.color || "#E6C56B"
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 3
                                                Label {
                                                    Layout.fillWidth: true
                                                    text: rHlCard.modelData.chapterTitle || ("Section " + (rHlCard.modelData.chapterIndex + 1))
                                                    color: root.chromeAccent
                                                    font.pixelSize: 10
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideRight
                                                }
                                                Label {
                                                    Layout.fillWidth: true
                                                    text: "\u201C" + (rHlCard.modelData.quote || "") + "\u201D"
                                                    color: root.chromeInk
                                                    font.pixelSize: 11
                                                    font.italic: true
                                                    wrapMode: Text.WordWrap
                                                    maximumLineCount: 3
                                                    elide: Text.ElideRight
                                                }
                                                Label {
                                                    visible: (rHlCard.modelData.note || "").length > 0
                                                    Layout.fillWidth: true
                                                    text: rHlCard.modelData.note || ""
                                                    color: root.chromeInkMuted
                                                    font.pixelSize: 11
                                                    wrapMode: Text.WordWrap
                                                }
                                            }
                                            ToolButton {
                                                Layout.preferredWidth: 22
                                                Layout.preferredHeight: 22
                                                text: "\u2715"
                                                font.pixelSize: 10
                                                focusPolicy: Qt.NoFocus
                                                onClicked: library.removeHighlight(rHlCard.modelData.id)
                                                contentItem: Label {
                                                    text: "\u2715"
                                                    color: root.chromeInkMuted
                                                    font.pixelSize: 10
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            z: -1
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.triggerPageTurn(true)
                                                library.goToChapter(rHlCard.modelData.chapterIndex)
                                            }
                                        }
                                    }
                                }

                                Label {
                                    visible: library.activeHighlights.length === 0 && library.activeBookmarks.length === 0
                                    Layout.fillWidth: true
                                    text: "Use \u2606 or + Highlight in the top bar to save passages and export them as Markdown."
                                    color: root.chromeInkMuted
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }

                    // TAB 2: IN-BOOK SEARCH
                    ColumnLayout {
                        visible: root.sidebarTab === 2
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            TextField {
                                id: bookSearchField
                                Layout.fillWidth: true
                                placeholderText: "Search inside book\u2026"
                                font.pixelSize: 12
                                color: root.chromeInk
                                onAccepted: library.searchInActiveBook(text)
                            }
                            Button {
                                text: "Find"
                                Layout.preferredHeight: 34
                                focusPolicy: Qt.NoFocus
                                onClicked: library.searchInActiveBook(bookSearchField.text)
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 7
                            model: library.searchResults
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            delegate: Rectangle {
                                id: bSearchCard
                                required property var modelData
                                width: ListView.view.width
                                height: bSearchCol.implicitHeight + 14
                                radius: 2
                                color: bSearchMouse.containsMouse
                                       ? (root.spreadActive ? "#282924" : (root.themeMap.selection || "#E2DDD1"))
                                       : (root.spreadActive ? "#222320" : (root.themeMap.paper || "#F4F1EA"))
                                border.color: root.chromeBorder
                                border.width: 1

                                ColumnLayout {
                                    id: bSearchCol
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 3
                                    Label {
                                        Layout.fillWidth: true
                                        text: bSearchCard.modelData.chapterTitle || ("Section " + (bSearchCard.modelData.chapterIndex + 1))
                                        color: root.chromeAccent
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        text: bSearchCard.modelData.snippet || ""
                                        color: root.chromeInk
                                        font.pixelSize: 11
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: bSearchMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.triggerPageTurn(true)
                                        library.goToChapter(bSearchCard.modelData.chapterIndex)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // =================================================================
            // READING VIEWPORT (Clean E-Ink OR Interactive 3D Physical Book)
            // =================================================================
            Item {
                id: readerStage
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                HoverHandler {
                    enabled: root.spreadActive
                    onPointChanged: {
                        if (readerStage.width > 10 && readerStage.height > 10) {
                            root.hoverLightX = Math.max(0.14, Math.min(0.86, point.position.x / readerStage.width))
                            root.hoverLightY = Math.max(0.10, Math.min(0.76, point.position.y / readerStage.height))
                        }
                    }
                }

                // Page-turn margins. The empty paper on each side of the reading
                // column is a click target; it never covers the text.
                Item {
                    id: pageTurnMargins
                    anchors.fill: parent
                    z: 10
                    readonly property real contentW: root.spreadActive
                                                     ? spreadDeskArea.bookW
                                                     : einkReaderCol.width
                    readonly property real stripW: Math.max(20, (width - contentW) / 2)

                    Rectangle {
                        id: prevMargin
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: pageTurnMargins.stripW
                        color: prevMouse.containsMouse
                               ? Qt.rgba(root.chromeAccent.r, root.chromeAccent.g, root.chromeAccent.b, 0.05)
                               : "transparent"

                        Label {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u2039"
                            color: root.chromeInkMuted
                            font.pixelSize: 24
                            opacity: prevMouse.containsMouse ? 0.9 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }

                        MouseArea {
                            id: prevMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: library.currentChapterIndex > 0
                            onClicked: root.prevPage()
                        }
                    }

                    Rectangle {
                        id: nextMargin
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: pageTurnMargins.stripW
                        color: nextMouse.containsMouse
                               ? Qt.rgba(root.chromeAccent.r, root.chromeAccent.g, root.chromeAccent.b, 0.05)
                               : "transparent"

                        Label {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u203A"
                            color: root.chromeInkMuted
                            font.pixelSize: 24
                            opacity: nextMouse.containsMouse ? 0.9 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }

                        MouseArea {
                            id: nextMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: library.currentChapterIndex + 1 < library.chapterCount
                            onClicked: root.nextPage()
                        }
                    }
                }

                // -------------------------------------------------------------
                // VIEW A: UNIFIED FOCUSED E-INK READER (!library.bookSpreadMode)
                // -------------------------------------------------------------
                Flickable {
                    id: einkReaderFlick
                    anchors.fill: parent
                    visible: !root.spreadActive
                    clip: true
                    contentWidth: width
                    contentHeight: einkReaderCol.implicitHeight + 84
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    onContentYChanged: {
                        if (contentHeight > height + 10) {
                            const frac = Math.max(0.0, Math.min(1.0, contentY / (contentHeight - height)))
                            library.setScrollFraction(frac)
                        }
                    }

                    ColumnLayout {
                        id: einkReaderCol
                        width: library.activeBookIsPdf && !root.pdfReflowMode
                               ? Math.min(einkReaderFlick.width - 48, 960)
                               : Math.min(einkReaderFlick.width - 64, config.columnWidth)
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 28
                        spacing: 16

                        // Chapter / Page Heading
                        Label {
                            visible: library.currentChapterTitle.length > 0 && (!library.activeBookIsPdf || root.pdfReflowMode)
                            Layout.fillWidth: true
                            text: library.currentChapterTitle
                            color: root.pageInk
                            font.family: backend.readingFontFamily
                            font.pixelSize: Math.round(config.fontSize * 1.38)
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                        }

                        // PDF Rendered High-DPI Page Image
                        Rectangle {
                            visible: library.activeBookIsPdf && !root.pdfReflowMode
                            Layout.fillWidth: true
                            Layout.preferredHeight: pdfSingleImg.status === Image.Ready && pdfSingleImg.sourceSize.width > 0
                                                    ? Math.max(480, width * (pdfSingleImg.sourceSize.height / pdfSingleImg.sourceSize.width))
                                                    : 680
                            radius: 2
                            color: "#FAF8F3"
                            border.color: root.themeMap.border || "#D6D1C6"
                            border.width: 1

                            Image {
                                id: pdfSingleImg
                                anchors.fill: parent
                                anchors.margins: 6
                                asynchronous: true
                                cache: false
                                smooth: true
                                fillMode: Image.PreserveAspectFit
                                source: (library.hasActiveBook && library.activeBookIsPdf && !root.pdfReflowMode)
                                        ? ("image://pdfpage/" + library.activeBookId + "/" + library.currentChapterIndex + "?dpi=" + root.pdfDpi)
                                        : ""
                            }

                            BusyIndicator {
                                anchors.centerIn: parent
                                running: pdfSingleImg.status === Image.Loading
                                visible: pdfSingleImg.status === Image.Loading
                            }
                        }

                        // EPUB / TXT / MD Rich Text OR PDF Reflow Text
                        // Single column, or two balanced columns when Double Column is on.
                        RowLayout {
                            id: einkTextBody
                            readonly property var halves: root.splitHtmlHalves(library.currentChapterHtml)
                            readonly property bool twoCol: root.twoColumn
                                                          && halves[0].length > 0 && halves[1].length > 0
                            visible: !library.activeBookIsPdf || root.pdfReflowMode
                            Layout.fillWidth: true
                            spacing: twoCol ? 26 : 0

                            Text {
                                visible: !einkTextBody.twoCol
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                wrapMode: Text.WordWrap
                                textFormat: Text.RichText
                                font.family: backend.readingFontFamily
                                font.pixelSize: config.fontSize
                                lineHeight: config.lineSpacing
                                color: root.pageInk
                                text: library.currentChapterHtml
                            }

                            Text {
                                visible: einkTextBody.twoCol
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                wrapMode: Text.WordWrap
                                textFormat: Text.RichText
                                font.family: backend.readingFontFamily
                                font.pixelSize: config.fontSize
                                lineHeight: config.lineSpacing
                                color: root.pageInk
                                text: einkTextBody.twoCol ? einkTextBody.halves[0] : ""
                            }

                            Rectangle {
                                visible: einkTextBody.twoCol
                                Layout.preferredWidth: 1
                                Layout.fillHeight: true
                                Layout.topMargin: 6
                                Layout.bottomMargin: 6
                                color: root.chromeBorder
                                opacity: 0.6
                            }

                            Text {
                                visible: einkTextBody.twoCol
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                wrapMode: Text.WordWrap
                                textFormat: Text.RichText
                                font.family: backend.readingFontFamily
                                font.pixelSize: config.fontSize
                                lineHeight: config.lineSpacing
                                color: root.pageInk
                                text: einkTextBody.twoCol ? einkTextBody.halves[1] : ""
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // VIEW B: INTERACTIVE 3D PHYSICAL BOOK SPREAD MODE
                // -------------------------------------------------------------
                Item {
                    id: spreadDeskArea
                    anchors.fill: parent
                    visible: root.spreadActive

                    readonly property real marginX: Math.max(22, width * 0.045)
                    readonly property real marginY: Math.max(18, height * 0.04)
                    readonly property real bookW: Math.min(width - marginX * 2, 1220)
                    readonly property real bookH: Math.max(280, height - marginY * 2)

                    Item {
                        width: spreadDeskArea.bookW
                        height: spreadDeskArea.bookH
                        anchors.centerIn: parent

                        // Layered 3D ambient + contact drop shadows
                        Rectangle {
                            x: -9; y: 16
                            width: parent.width + 18; height: parent.height + 14
                            radius: 2
                            color: "#24000000"
                        }
                        Rectangle {
                            x: -3; y: 9
                            width: parent.width + 6; height: parent.height + 8
                            radius: 2
                            color: "#3B000000"
                        }
                        Rectangle {
                            x: 0; y: 4
                            width: parent.width; height: parent.height + 3
                            radius: 2
                            color: "#52000000"
                        }

                        // Hardcover PBR Leather Cover Slab (with software-mode textured leather fallback)
                        Rectangle {
                            anchors.fill: parent
                            radius: 5
                            color: root.bindingLiner
                            clip: true
                            Image {
                                anchors.fill: parent
                                source: "image://pbr/" + root.leatherTextureId
                                fillMode: Image.Tile
                                smooth: true
                            }
                        }
                        ShaderEffect {
                            anchors.fill: parent
                            visible: backend.shadersSupported
                            property var source: readerLeatherImg
                            property var normalMap: readerNormalImg
                            property real roughness: 0.46
                            property real bevelWidth: 0.036
                            property real normalStrength: 1.2
                            property real tileScale: 2.3
                            property vector2d lightPos: Qt.vector2d(root.hoverLightX, root.hoverLightY)
                            property color goldColor: root.bindingGold
                            fragmentShader: "qrc:/shaders/leather3d.frag.qsb"
                        }

                        // Page Block with Stacked Edges
                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: 13
                            anchors.rightMargin: 13
                            anchors.topMargin: 11
                            anchors.bottomMargin: 11

                            Rectangle {
                                anchors.fill: parent
                                color: root.bindingLiner
                                radius: 2
                            }

                            // Left stacked page edges
                            Image {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 2
                                anchors.bottomMargin: 8
                                width: root.spreadLeftDepth
                                source: "image://pbr/art_gilt_edge"
                                fillMode: Image.Tile
                                smooth: true
                                opacity: 0.85
                            }

                            // Right stacked page edges
                            Image {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 2
                                anchors.bottomMargin: 8
                                width: root.spreadRightDepth
                                source: "image://pbr/art_gilt_edge"
                                fillMode: Image.Tile
                                smooth: true
                                opacity: 0.85
                            }

                            // Bottom stacked page edges
                            Image {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 8
                                source: "image://pbr/art_gilt_edge"
                                fillMode: Image.Tile
                                smooth: true
                                opacity: 0.85
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 26
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 0.5; color: "#88000000" }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }
                            }

                            // Curved Two-Page Open Book Spread
                            Item {
                                anchors.fill: parent
                                anchors.leftMargin: root.spreadLeftDepth
                                anchors.rightMargin: root.spreadRightDepth
                                anchors.topMargin: 2
                                anchors.bottomMargin: 8
                                clip: true

                                Rectangle {
                                    anchors.fill: parent
                                    color: "#F5EFE0"
                                }

                                Image {
                                    anchors.fill: parent
                                    source: "image://pbr/bible_page_paper"
                                    fillMode: Image.Tile
                                    smooth: true
                                    opacity: 0.96
                                }

                                ShaderEffect {
                                    anchors.fill: parent
                                    visible: backend.shadersSupported
                                    property var source: readerPaperImg
                                    property real gutterSide: 0.0
                                    property real gutterDepth: 0.68
                                    property real grainAmount: Math.max(0.32, config.paperGrain)
                                    property real warmth: config.paperWarmth
                                    property real turnProgress: root.pageTurnProgress
                                    fragmentShader: "qrc:/shaders/paper3d.frag.qsb"
                                }

                                Canvas {
                                    anchors.fill: parent
                                    property bool gpuMode: backend.shadersSupported
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onGpuModeChanged: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        if (width < 20 || height < 20) return
                                        var strength = gpuMode ? 0.35 : 1.0
                                        var hGrad = ctx.createLinearGradient(0, 0, width, 0)
                                        hGrad.addColorStop(0.00, "rgba(42, 30, 16, " + (0.15 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.05, "rgba(42, 30, 16, " + (0.04 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.25, "rgba(255, 252, 244, " + (0.18 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.46, "rgba(38, 25, 12, " + (0.20 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.50, "rgba(28, 18, 8, " + (0.42 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.54, "rgba(38, 25, 12, " + (0.20 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.75, "rgba(255, 252, 244, " + (0.18 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.95, "rgba(42, 30, 16, " + (0.04 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(1.00, "rgba(42, 30, 16, " + (0.15 * strength).toFixed(3) + ")")
                                        ctx.fillStyle = hGrad
                                        ctx.fillRect(0, 0, width, height)
                                    }
                                }

                                // Center spine crease
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 1
                                    color: "#44281B0E"
                                }

                                // Left & Right Spread Pages
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 30
                                    anchors.rightMargin: 30
                                    anchors.topMargin: 20
                                    anchors.bottomMargin: 18
                                    spacing: 46
                                    opacity: 1.0 - 0.22 * Math.sin(root.pageTurnProgress * Math.PI)

                                    // LEFT PAGE (Current chapter / current PDF page)
                                    Flickable {
                                        id: spreadLeftFlick
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        contentWidth: width
                                        contentHeight: spreadLeftCol.implicitHeight + 24
                                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                        ColumnLayout {
                                            id: spreadLeftCol
                                            width: spreadLeftFlick.width - 8
                                            spacing: 10

                                            Label {
                                                Layout.fillWidth: true
                                                text: (library.activeBook.title || "").toUpperCase()
                                                color: root.pageInkMuted
                                                font.family: backend.readingFontFamily
                                                font.pixelSize: 10
                                                font.letterSpacing: 1.4
                                                elide: Text.ElideRight
                                            }

                                            Image {
                                                visible: library.activeBookIsPdf && !root.pdfReflowMode
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: Math.max(320, spreadLeftFlick.height - 46)
                                                asynchronous: true
                                                cache: false
                                                smooth: true
                                                fillMode: Image.PreserveAspectFit
                                                source: (root.spreadActive && library.activeBookIsPdf && !root.pdfReflowMode)
                                                        ? ("image://pdfpage/" + library.activeBookId + "/" + library.currentChapterIndex + "?dpi=" + root.pdfDpi)
                                                        : ""
                                            }

                                            RowLayout {
                                                id: spreadLeftBody
                                                readonly property var halves: root.splitHtmlHalves(library.currentChapterHtml)
                                                readonly property bool twoCol: root.twoColumn
                                                                              && halves[0].length > 0 && halves[1].length > 0
                                                visible: !library.activeBookIsPdf || root.pdfReflowMode
                                                Layout.fillWidth: true
                                                spacing: twoCol ? 18 : 0

                                                Text {
                                                    visible: !spreadLeftBody.twoCol
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignTop
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.RichText
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: Math.max(14, config.fontSize - 1)
                                                    lineHeight: config.lineSpacing
                                                    color: root.pageInk
                                                    text: library.currentChapterHtml
                                                }

                                                Text {
                                                    visible: spreadLeftBody.twoCol
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignTop
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.RichText
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: Math.max(14, config.fontSize - 1)
                                                    lineHeight: config.lineSpacing
                                                    color: root.pageInk
                                                    text: spreadLeftBody.twoCol ? spreadLeftBody.halves[0] : ""
                                                }

                                                Rectangle {
                                                    visible: spreadLeftBody.twoCol
                                                    Layout.preferredWidth: 1
                                                    Layout.fillHeight: true
                                                    Layout.topMargin: 4
                                                    Layout.bottomMargin: 4
                                                    color: "#33614F38"
                                                }

                                                Text {
                                                    visible: spreadLeftBody.twoCol
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignTop
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.RichText
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: Math.max(14, config.fontSize - 1)
                                                    lineHeight: config.lineSpacing
                                                    color: root.pageInk
                                                    text: spreadLeftBody.twoCol ? spreadLeftBody.halves[1] : ""
                                                }
                                            }
                                        }
                                    }

                                    // RIGHT PAGE (Next chapter / next PDF page)
                                    Flickable {
                                        id: spreadRightFlick
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        contentWidth: width
                                        contentHeight: spreadRightCol.implicitHeight + 24
                                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                        ColumnLayout {
                                            id: spreadRightCol
                                            width: spreadRightFlick.width - 8
                                            spacing: 10

                                            Label {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignRight
                                                text: (library.nextChapterTitle || "").toUpperCase()
                                                color: root.pageInkMuted
                                                font.family: backend.readingFontFamily
                                                font.pixelSize: 10
                                                font.letterSpacing: 1.4
                                                elide: Text.ElideRight
                                            }

                                            Image {
                                                visible: library.activeBookIsPdf && !root.pdfReflowMode
                                                         && (library.currentChapterIndex + 1 < library.chapterCount)
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: Math.max(320, spreadRightFlick.height - 46)
                                                asynchronous: true
                                                cache: false
                                                smooth: true
                                                fillMode: Image.PreserveAspectFit
                                                source: (root.spreadActive && library.activeBookIsPdf && !root.pdfReflowMode
                                                         && library.currentChapterIndex + 1 < library.chapterCount)
                                                        ? ("image://pdfpage/" + library.activeBookId + "/" + (library.currentChapterIndex + 1) + "?dpi=" + root.pdfDpi)
                                                        : ""
                                            }

                                            RowLayout {
                                                id: spreadRightBody
                                                readonly property var halves: root.splitHtmlHalves(library.nextChapterHtml)
                                                readonly property bool twoCol: root.twoColumn
                                                                              && halves[0].length > 0 && halves[1].length > 0
                                                visible: (!library.activeBookIsPdf || root.pdfReflowMode)
                                                         && library.nextChapterHtml.length > 0
                                                Layout.fillWidth: true
                                                spacing: twoCol ? 18 : 0

                                                Text {
                                                    visible: !spreadRightBody.twoCol
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignTop
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.RichText
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: Math.max(14, config.fontSize - 1)
                                                    lineHeight: config.lineSpacing
                                                    color: root.pageInk
                                                    text: library.nextChapterHtml
                                                }

                                                Text {
                                                    visible: spreadRightBody.twoCol
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignTop
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.RichText
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: Math.max(14, config.fontSize - 1)
                                                    lineHeight: config.lineSpacing
                                                    color: root.pageInk
                                                    text: spreadRightBody.twoCol ? spreadRightBody.halves[0] : ""
                                                }

                                                Rectangle {
                                                    visible: spreadRightBody.twoCol
                                                    Layout.preferredWidth: 1
                                                    Layout.fillHeight: true
                                                    Layout.topMargin: 4
                                                    Layout.bottomMargin: 4
                                                    color: "#33614F38"
                                                }

                                                Text {
                                                    visible: spreadRightBody.twoCol
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignTop
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.RichText
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: Math.max(14, config.fontSize - 1)
                                                    lineHeight: config.lineSpacing
                                                    color: root.pageInk
                                                    text: spreadRightBody.twoCol ? spreadRightBody.halves[1] : ""
                                                }
                                            }

                                            Label {
                                                visible: library.currentChapterIndex + 1 >= library.chapterCount
                                                Layout.fillWidth: true
                                                Layout.topMargin: 80
                                                horizontalAlignment: Text.AlignHCenter
                                                text: "\u2014 Finis \u2014"
                                                color: root.pageInkMuted
                                                font.family: backend.readingFontFamily
                                                font.pixelSize: 15
                                                font.italic: true
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Quiet Bottom Reader Navigation & Progress Strip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            color: root.chromeBg

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 1
                color: root.chromeBorder
                opacity: 0.75
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                Button {
                    Layout.preferredHeight: 28
                    flat: true
                    enabled: library.currentChapterIndex > 0
                    focusPolicy: Qt.NoFocus
                    onClicked: root.prevPage()
                    contentItem: Label {
                        text: "\u2039 Previous"
                        color: parent.enabled ? root.chromeInk : root.chromeInkMuted
                        font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                // Visual reading progress bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    radius: 2
                    color: root.chromeBorder

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * root.readingProgressRatio
                        radius: 2
                        color: root.chromeAccent
                    }
                }

                Label {
                    text: (library.activeBookIsPdf ? "Page " : "Ch ")
                          + (library.currentChapterIndex + 1) + " / " + Math.max(1, library.chapterCount)
                          + "  \u00B7  " + Math.round(root.readingProgressRatio * 100) + "%"
                    color: root.chromeInkMuted
                    font.pixelSize: 11
                }

                Button {
                    Layout.preferredHeight: 28
                    flat: true
                    enabled: library.currentChapterIndex + 1 < library.chapterCount
                    focusPolicy: Qt.NoFocus
                    onClicked: root.nextPage()
                    contentItem: Label {
                        text: "Next \u203A"
                        color: parent.enabled ? root.chromeInk : root.chromeInkMuted
                        font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }

    // =========================================================================
    // QUICK HIGHLIGHT CAPTURE POPUP
    // =========================================================================
    Popup {
        id: highlightPopup
        anchors.centerIn: Overlay.overlay
        width: Math.min(root.width - 48, 460)
        modal: true
        focus: true
        padding: 18

        background: Rectangle {
            radius: 2
            color: root.spreadActive ? "#1C1D1A" : (root.themeMap.surface || "#EFECE5")
            border.color: root.chromeBorder
            border.width: 1
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: "Save Passage Highlight"
                    color: root.chromeInk
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Item { Layout.fillWidth: true }
                ToolButton {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    text: "\u2715"
                    focusPolicy: Qt.NoFocus
                    onClicked: highlightPopup.close()
                }
            }

            Label {
                text: "Passage Quote:"
                color: root.chromeInkMuted
                font.pixelSize: 11
            }

            ScrollView {
                Layout.fillWidth: true
                Layout.preferredHeight: 88
                TextArea {
                    id: highlightQuoteInput
                    wrapMode: TextArea.Wrap
                    placeholderText: "Paste or refine the passage to highlight\u2026"
                    color: root.chromeInk
                    font.family: backend.readingFontFamily
                    font.pixelSize: 13
                }
            }

            Label {
                text: "Note (optional):"
                color: root.chromeInkMuted
                font.pixelSize: 11
            }

            TextField {
                id: highlightNoteInput
                Layout.fillWidth: true
                placeholderText: "Add a margin reflection\u2026"
                color: root.chromeInk
                font.pixelSize: 12
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Label {
                    text: "Color:"
                    color: root.chromeInkMuted
                    font.pixelSize: 11
                }

                Repeater {
                    model: root.highlightSwatches
                    delegate: Rectangle {
                        id: rHlSw
                        required property var modelData
                        readonly property bool active: root.selectedHighlightColor === modelData.color
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                        radius: 2
                        color: modelData.color
                        border.color: active ? root.chromeInk : "#44000000"
                        border.width: active ? 2 : 1

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectedHighlightColor = rHlSw.modelData.color
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Button {
                    text: "Save Highlight"
                    highlighted: true
                    focusPolicy: Qt.NoFocus
                    enabled: highlightQuoteInput.text.trim().length > 0
                    onClicked: {
                        library.addHighlight(highlightQuoteInput.text.trim(),
                                             highlightNoteInput.text.trim(),
                                             root.selectedHighlightColor)
                        backend.showStatus("Highlight saved")
                        highlightPopup.close()
                    }
                }
            }
        }
    }
}
