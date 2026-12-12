import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Item {
    id: root
    objectName: "bibleView"

    // Public interface required by Main.qml
    property bool sidebarOpen: false

    function toggleSidebar() {
        sidebarOpen = !sidebarOpen
    }

    function toggleHeirloom() {
        config.setBibleHeirloomMode(!config.bibleHeirloomMode)
        if (config.bibleHeirloomMode) {
            audio.playLeatherCreak()
        }
    }

    function toggleParallel() {
        config.setBibleParallelSplit(!config.bibleParallelSplit)
    }

    function nextChapter() {
        triggerPageTurn(true)
        bible.nextChapter()
    }

    function prevChapter() {
        triggerPageTurn(false)
        bible.prevChapter()
    }

    // Visual & interaction state
    property real pageTurnProgress: 0.0
    property bool turningForward: true
    property real hoverLightX: 0.34
    property real hoverLightY: 0.22
    property int sidebarTab: 0 // 0: Notes & Highlights, 1: Cross-References, 2: Offline Search
    property string testamentFilter: "ALL" // "ALL", "OT", "NT"
    property int pickerBookNumber: bible.currentBookNumber

    // Selected verse state for highlight / note popover
    property int selectedVerseNumber: -1
    property string selectedVerseText: ""

    Behavior on hoverLightX {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on hoverLightY {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    readonly property bool heirloom: config.bibleHeirloomMode
    readonly property var themeMap: config.currentTheme
    readonly property var currentBinding: bible.bindingByName(config.bibleBinding)
    readonly property string bindingTextureId: (currentBinding && currentBinding.textureId)
                                               ? currentBinding.textureId
                                               : "leather_imperial_blue_albedo"
    readonly property color bindingGold: (currentBinding && currentBinding.goldFoil)
                                         ? currentBinding.goldFoil
                                         : "#E5C168"
    readonly property color bindingLiner: (currentBinding && currentBinding.linerColor)
                                          ? currentBinding.linerColor
                                          : "#13223A"
    readonly property color bindingStitch: (currentBinding && currentBinding.stitchColor)
                                           ? currentBinding.stitchColor
                                           : "#2F4E7A"
    readonly property var bindingRibbonColors: (currentBinding && currentBinding.ribbonColors)
                                               ? currentBinding.ribbonColors
                                               : ["#1E3A63", "#8C2228", "#C8A04A"]

    // Yapp overhang geometry matching Full / Half / No Yapp
    readonly property int yappH: config.bibleYapp === "No Yapp" ? 4
                                 : (config.bibleYapp === "Half Yapp" ? 13 : 22)
    readonly property int yappV: config.bibleYapp === "No Yapp" ? 4
                                 : (config.bibleYapp === "Half Yapp" ? 10 : 18)

    // Physical page-stack thickness driven by reading progress across the 1189 chapters
    readonly property int leftEdgeDepth: Math.round(6 + bible.readingProgress * 10)
    readonly property int rightEdgeDepth: Math.round(16 - bible.readingProgress * 10)

    // Paper & ink colors
    readonly property color pageInk: heirloom ? "#231E18" : (themeMap.ink || "#1E1D1B")
    readonly property color pageInkMuted: heirloom ? "#726454" : (themeMap.inkMuted || "#6B675E")
    readonly property color pageRedLetter: (heirloom || !themeMap.isDark) ? "#8E1E22" : "#E07276"
    readonly property color chromeBg: heirloom ? "#CC1B1C1A" : (themeMap.surface || "#ECE9E2")
    readonly property color chromeBorder: heirloom ? "#36332D" : (themeMap.border || "#D6D1C6")
    readonly property color chromeInk: heirloom ? "#EAE4D7" : (themeMap.ink || "#1E1D1B")
    readonly property color chromeInkMuted: heirloom ? "#9E9789" : (themeMap.inkMuted || "#6B675E")
    readonly property color chromeAccent: heirloom ? bindingGold : (themeMap.accent || "#8A6B3E")

    readonly property var highlightSwatches: [
        { name: "Gold", color: "#E6C56B" },
        { name: "Sage", color: "#8FBC94" },
        { name: "Sky",  color: "#7DA8C9" },
        { name: "Rose", color: "#D48B94" }
    ]

    function triggerPageTurn(forward) {
        turningForward = forward
        audio.playPageTurn()
        if (heirloom) {
            pageTurnAnim.stop()
            pageTurnAnim.start()
        }
        primaryFlick.contentY = 0
        if (leftColFlick) leftColFlick.contentY = 0
        if (rightColFlick) rightColFlick.contentY = 0
    }

    function verseHighlightColor(verseNum) {
        var key = bible.currentBookNumber + "-" + bible.currentChapter + "-" + verseNum
        var entry = bible.verseHighlights[key]
        return entry ? (entry.color || "") : ""
    }

    function verseNoteText(verseNum) {
        var key = bible.currentBookNumber + "-" + bible.currentChapter + "-" + verseNum
        var entry = bible.verseNotes[key]
        return entry ? (entry.note || "") : ""
    }

    function openVerseInspector(verseNum, verseText) {
        selectedVerseNumber = verseNum
        selectedVerseText = verseText
        verseNoteField.text = verseNoteText(verseNum)
        versePopup.open()
    }

    function translationLabel(slug) {
        for (let i = 0; i < bible.translations.length; ++i) {
            if (bible.translations[i].slug === slug) {
                return bible.translations[i].shortName
            }
        }
        return slug
    }

    function splitPoint(list) {
        if (!list || list.length <= 1) return list ? list.length : 0
        return Math.ceil(list.length / 2)
    }

    function sliceVerses(list, startIdx, endIdx) {
        if (!list || list.length === 0) return []
        const out = []
        const hi = Math.min(endIdx, list.length)
        for (let i = Math.max(0, startIdx); i < hi; ++i) {
            out.push(list[i])
        }
        return out
    }

    function buildParagraphHtml(list, includeDropCap, useRedLetter) {
        if (!list || list.length === 0) return ""
        const parts = []
        for (let i = 0; i < list.length; ++i) {
            const v = list[i]
            const vNum = v.verse
            const hl = verseHighlightColor(vNum)
            const hasNote = verseNoteText(vNum).length > 0
            const body = v.richText || v.text || ""
            const textColor = (useRedLetter && v.isRedLetter) ? root.pageRedLetter : root.pageInk
            const supColor = root.heirloom ? "#8C6D3F" : root.chromeAccent

            let spanStyle = "color:" + textColor + ";"
            if (hl.length === 7 && hl[0] === "#") {
                const r = parseInt(hl.substr(1, 2), 16)
                const g = parseInt(hl.substr(3, 2), 16)
                const b = parseInt(hl.substr(5, 2), 16)
                spanStyle += "background-color:rgba(" + r + "," + g + "," + b + ",0.34);"
            }

            let prefix = ""
            if (includeDropCap && i === 0 && vNum === 1) {
                prefix = "<span style='font-size:" + Math.round(config.fontSize * 1.65)
                         + "px;font-weight:700;color:" + supColor + ";'>"
                         + bible.currentChapter + "</span>&nbsp;"
            } else {
                prefix = "<sup style='font-size:" + Math.max(10, Math.round(config.fontSize * 0.62))
                         + "px;font-weight:600;color:" + supColor + ";'>"
                         + vNum + "</sup>&nbsp;"
            }
            const noteMark = hasNote ? "<sup style='color:" + supColor + ";'>&#9998;</sup>" : ""
            parts.push("<a href='verse:" + vNum + "' style='text-decoration:none;" + spanStyle + "'>"
                       + prefix + body + noteMark + "</a>")
        }
        return parts.join(" ")
    }

    function handleParagraphLink(link) {
        if (!link || link.indexOf("verse:") !== 0) return
        const vNum = parseInt(link.substr(6), 10)
        if (isNaN(vNum)) return
        for (let i = 0; i < bible.verses.length; ++i) {
            if (bible.verses[i].verse === vNum) {
                openVerseInspector(vNum, bible.verses[i].text)
                return
            }
        }
    }

    SequentialAnimation {
        id: pageTurnAnim
        NumberAnimation {
            target: root
            property: "pageTurnProgress"
            from: root.turningForward ? 0.002 : 0.998
            to: root.turningForward ? 0.998 : 0.002
            duration: 440
            easing.type: Easing.InOutCubic
        }
        PropertyAction {
            target: root
            property: "pageTurnProgress"
            value: 0.0
        }
    }

    // Hidden PBR texture providers for GPU shaders
    Image {
        id: leatherAlbedoImg
        source: "image://pbr/" + root.bindingTextureId
        visible: false
        smooth: true
    }
    Image {
        id: leatherNormalImg
        source: "image://pbr/leather_pebble_normal"
        visible: false
        smooth: true
    }
    Image {
        id: biblePaperImg
        source: "image://pbr/bible_page_paper"
        visible: false
        smooth: true
    }

    // =========================================================================
    // FULL-BLEED BACKGROUND DESK / E-INK CANVAS
    // =========================================================================
    Rectangle {
        anchors.fill: parent
        color: root.heirloom ? "#151614" : (root.themeMap.paper || "#F4F1EA")
        Behavior on color { ColorAnimation { duration: 240 } }
    }

    // Soft E-Ink Charcoal-Black Textured Cotton-Rag Paper Desk (Heirloom Mode)
    Image {
        anchors.fill: parent
        visible: root.heirloom
        source: "image://pbr/desk_eink_black_paper"
        fillMode: Image.Tile
        smooth: true
        opacity: 0.96
    }

    // Subtle warm overhead study-lamp radial vignette on the charcoal desk
    Canvas {
        id: deskLampVignette
        anchors.fill: parent
        visible: root.heirloom
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var cx = width * 0.48
            var cy = height * 0.42
            var outerR = Math.max(width, height) * 0.78
            var grad = ctx.createRadialGradient(cx, cy, outerR * 0.06, cx, cy, outerR)
            grad.addColorStop(0.0, "rgba(255, 232, 192, 0.075)")
            grad.addColorStop(0.42, "rgba(255, 224, 178, 0.025)")
            grad.addColorStop(0.78, "rgba(0, 0, 0, 0.24)")
            grad.addColorStop(1.0, "rgba(0, 0, 0, 0.56)")
            ctx.fillStyle = grad
            ctx.fillRect(0, 0, width, height)
        }
    }

    // Subtle matte E-Ink paper grain when in clean E-Ink mode
    ShaderEffect {
        anchors.fill: parent
        visible: !root.heirloom && backend.shadersSupported && (config.paperGrain > 0.02 || config.paperWarmth > 0.02)
        opacity: root.themeMap.isDark ? 0.09 : 0.22
        property var source: biblePaperImg
        property real gutterSide: 0.0
        property real gutterDepth: 0.0
        property real grainAmount: config.paperGrain
        property real warmth: config.paperWarmth
        property real turnProgress: 0.0
        fragmentShader: "qrc:/shaders/paper3d.frag.qsb"
    }

    // =========================================================================
    // MAIN WORKSPACE LAYOUT (Top Study Bar + Bible Stage + Collapsible Margin)
    // =========================================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Quiet Study Controls Top Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            color: root.chromeBg
            border.width: 0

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
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 8

                // Prev Chapter
                ToolButton {
                    id: prevChapterBtn
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    text: "\u2039"
                    font.pixelSize: 18
                    focusPolicy: Qt.NoFocus
                    onClicked: root.prevChapter()
                    contentItem: Label {
                        text: prevChapterBtn.text
                        font: prevChapterBtn.font
                        color: root.chromeInk
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Previous Chapter"
                }

                // Book & Chapter Picker Pill
                Button {
                    id: chapterPickerBtn
                    Layout.preferredHeight: 30
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 10
                    rightPadding: 8
                    focusPolicy: Qt.NoFocus
                    onClicked: {
                        root.pickerBookNumber = bible.currentBookNumber
                        bookChapterPopup.open()
                    }
                    background: Rectangle {
                        radius: 7
                        color: chapterPickerBtn.hovered
                               ? (root.heirloom ? "#2A2B27" : (root.themeMap.selection || "#E4DFD3"))
                               : (root.heirloom ? "#20211E" : (root.themeMap.paper || "#F4F1EA"))
                        border.color: root.chromeBorder
                        border.width: 1
                    }
                    contentItem: RowLayout {
                        spacing: 6
                        Label {
                            Layout.alignment: Qt.AlignVCenter
                            text: bible.currentBookName + " " + bible.currentChapter
                            color: root.chromeInk
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            verticalAlignment: Text.AlignVCenter
                        }
                        Label {
                            Layout.alignment: Qt.AlignVCenter
                            text: "\u25BE"
                            color: root.chromeInkMuted
                            font.pixelSize: 10
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                // Next Chapter
                ToolButton {
                    id: nextChapterBtn
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    text: "\u203A"
                    font.pixelSize: 18
                    focusPolicy: Qt.NoFocus
                    onClicked: root.nextChapter()
                    contentItem: Label {
                        text: nextChapterBtn.text
                        font: nextChapterBtn.font
                        color: root.chromeInk
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Next Chapter"
                }

                // Divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 18
                    color: root.chromeBorder
                    opacity: 0.7
                }

                // Primary Translation Selector Pills (KJV, BSB, FBV)
                RowLayout {
                    spacing: 3
                    Repeater {
                        model: bible.translations
                        delegate: Button {
                            id: trBtn
                            required property var modelData
                            readonly property bool active: bible.currentTranslation === modelData.slug
                            Layout.preferredHeight: 28
                            topPadding: 0
                            bottomPadding: 0
                            leftPadding: 4
                            rightPadding: 4
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                config.setBibleTranslation(modelData.slug)
                                bible.setTranslation(modelData.slug)
                            }
                            background: Rectangle {
                                radius: 6
                                color: trBtn.active
                                       ? (root.heirloom ? "#322E24" : (root.themeMap.selection || "#E4DFD3"))
                                       : (trBtn.hovered ? (root.heirloom ? "#242521" : "#12000000") : "transparent")
                                border.color: trBtn.active ? root.chromeAccent : "transparent"
                                border.width: trBtn.active ? 1 : 0
                            }
                            contentItem: Label {
                                text: trBtn.modelData.shortName
                                color: trBtn.active ? root.chromeAccent : root.chromeInkMuted
                                font.pixelSize: 11
                                font.weight: trBtn.active ? Font.DemiBold : Font.Medium
                                leftPadding: 7
                                rightPadding: 7
                                verticalAlignment: Text.AlignVCenter
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }
                }

                // Parallel Split Toggle + Secondary Selector
                Button {
                    id: parallelBtn
                    Layout.preferredHeight: 28
                    focusPolicy: Qt.NoFocus
                    onClicked: root.toggleParallel()
                    background: Rectangle {
                        radius: 6
                        color: config.bibleParallelSplit
                               ? (root.heirloom ? "#322E24" : (root.themeMap.selection || "#E4DFD3"))
                               : (parallelBtn.hovered ? (root.heirloom ? "#242521" : "#12000000") : "transparent")
                        border.color: config.bibleParallelSplit ? root.chromeAccent : root.chromeBorder
                        border.width: 1
                    }
                    contentItem: Label {
                        text: config.bibleParallelSplit ? "Parallel \u2713" : "Parallel"
                        color: config.bibleParallelSplit ? root.chromeAccent : root.chromeInkMuted
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                // Secondary translation pills when Parallel Split is active
                RowLayout {
                    visible: config.bibleParallelSplit
                    spacing: 2
                    Label {
                        text: "vs"
                        color: root.chromeInkMuted
                        font.pixelSize: 10
                        leftPadding: 2
                        rightPadding: 2
                    }
                    Repeater {
                        model: bible.translations
                        delegate: Button {
                            id: secTrBtn
                            required property var modelData
                            readonly property bool active: bible.secondaryTranslation === modelData.slug
                            Layout.preferredHeight: 26
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                config.setBibleSecondaryTranslation(modelData.slug)
                                bible.setSecondaryTranslation(modelData.slug)
                            }
                            background: Rectangle {
                                radius: 5
                                color: secTrBtn.active
                                       ? (root.heirloom ? "#2B2D28" : (root.themeMap.selection || "#E4DFD3"))
                                       : "transparent"
                                border.color: secTrBtn.active ? root.chromeBorder : "transparent"
                                border.width: 1
                            }
                            contentItem: Label {
                                text: secTrBtn.modelData.shortName
                                color: secTrBtn.active ? root.chromeInk : root.chromeInkMuted
                                font.pixelSize: 10
                                font.weight: secTrBtn.active ? Font.DemiBold : Font.Normal
                                leftPadding: 6
                                rightPadding: 6
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Column Toggle (1 Col / 2 Col)
                Button {
                    id: colToggleBtn
                    visible: !config.bibleParallelSplit
                    Layout.preferredHeight: 28
                    focusPolicy: Qt.NoFocus
                    onClicked: config.setBibleDoubleColumn(!config.bibleDoubleColumn)
                    background: Rectangle {
                        radius: 6
                        color: colToggleBtn.hovered ? (root.heirloom ? "#262723" : "#12000000") : "transparent"
                        border.color: root.chromeBorder
                        border.width: 1
                    }
                    contentItem: Label {
                        text: config.bibleDoubleColumn ? "2 Col" : "1 Col"
                        color: root.chromeInk
                        font.pixelSize: 11
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Toggle Single / Double Column"
                }

                // Verse / Paragraph Toggle
                Button {
                    id: paraToggleBtn
                    Layout.preferredHeight: 28
                    focusPolicy: Qt.NoFocus
                    onClicked: config.setBibleParagraphMode(!config.bibleParagraphMode)
                    background: Rectangle {
                        radius: 6
                        color: paraToggleBtn.hovered ? (root.heirloom ? "#262723" : "#12000000") : "transparent"
                        border.color: root.chromeBorder
                        border.width: 1
                    }
                    contentItem: Label {
                        text: config.bibleParagraphMode ? "Paragraph" : "Verses"
                        color: root.chromeInk
                        font.pixelSize: 11
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Toggle Verse-by-Verse / Paragraph Layout"
                }

                // Binding & Yapp Quick Picker Button (when in Heirloom 3D)
                Button {
                    id: bindingBtn
                    visible: root.heirloom
                    Layout.preferredHeight: 28
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 9
                    rightPadding: 9
                    focusPolicy: Qt.NoFocus
                    onClicked: bindingPopup.open()
                    background: Rectangle {
                        radius: 6
                        color: bindingBtn.hovered ? "#262723" : "#1E1F1C"
                        border.color: root.bindingGold
                        border.width: 1
                    }
                    contentItem: RowLayout {
                        spacing: 6
                        Rectangle {
                            Layout.preferredWidth: 10
                            Layout.preferredHeight: 10
                            Layout.alignment: Qt.AlignVCenter
                            radius: 5
                            color: (root.currentBinding && root.currentBinding.leatherTop) ? root.currentBinding.leatherTop : "#1E3557"
                            border.color: root.bindingGold
                            border.width: 1
                        }
                        Label {
                            Layout.alignment: Qt.AlignVCenter
                            text: config.bibleBinding
                            color: root.chromeInk
                            font.pixelSize: 11
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Goatskin Binding, Yapp & Ribbons"
                }

                // Heirloom 3D / E-Ink Mode Toggle
                Button {
                    id: heirloomBtn
                    Layout.preferredHeight: 28
                    focusPolicy: Qt.NoFocus
                    onClicked: root.toggleHeirloom()
                    background: Rectangle {
                        radius: 6
                        color: root.heirloom ? "#2D281E" : (heirloomBtn.hovered ? "#12000000" : "transparent")
                        border.color: root.heirloom ? root.bindingGold : root.chromeBorder
                        border.width: 1
                    }
                    contentItem: Label {
                        text: root.heirloom ? "Heirloom 3D" : "E-Ink"
                        color: root.heirloom ? root.bindingGold : root.chromeInk
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Switch between 3D Goatskin Heirloom Bible and Clean E-Ink Mode"
                }

                // Study Margin Sidebar Toggle
                Button {
                    id: sidebarBtn
                    Layout.preferredHeight: 28
                    focusPolicy: Qt.NoFocus
                    onClicked: root.toggleSidebar()
                    background: Rectangle {
                        radius: 6
                        color: root.sidebarOpen
                               ? (root.heirloom ? "#322E24" : (root.themeMap.selection || "#E4DFD3"))
                               : (sidebarBtn.hovered ? (root.heirloom ? "#262723" : "#12000000") : "transparent")
                        border.color: root.sidebarOpen ? root.chromeAccent : root.chromeBorder
                        border.width: 1
                    }
                    contentItem: Label {
                        text: "Study"
                        color: root.sidebarOpen ? root.chromeAccent : root.chromeInk
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: Text.AlignVCenter
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Toggle Study Margin (Notes, Cross-References, Search)"
                }
            }
        }

        // =====================================================================
        // BODY: BIBLE STAGE + COLLAPSIBLE STUDY SIDEBAR
        // =====================================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Main Bible Reading Stage
            Item {
                id: bibleStage
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                // Live overhead light interaction across leather & gold tooling (non-blocking)
                HoverHandler {
                    enabled: root.heirloom
                    onPointChanged: {
                        if (bibleStage.width > 10 && bibleStage.height > 10) {
                            root.hoverLightX = Math.max(0.12, Math.min(0.88, point.position.x / bibleStage.width))
                            root.hoverLightY = Math.max(0.08, Math.min(0.75, point.position.y / bibleStage.height))
                        }
                    }
                }

                // =============================================================
                // MODE A: 3D VIRTUAL HEIRLOOM LEATHER STUDY BIBLE
                // =============================================================
                Item {
                    id: heirloomDeskContainer
                    anchors.fill: parent
                    visible: root.heirloom

                    readonly property real outerMarginX: Math.max(24, width * 0.045)
                    readonly property real outerMarginTop: Math.max(18, height * 0.032)
                    readonly property real outerMarginBottom: Math.max(58, height * 0.085)
                    readonly property real maxBookW: Math.min(width - outerMarginX * 2, 1260)
                    readonly property real maxBookH: Math.max(300, height - outerMarginTop - outerMarginBottom)

                    Item {
                        id: heirloomBookAssembly
                        width: heirloomDeskContainer.maxBookW
                        height: heirloomDeskContainer.maxBookH
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: heirloomDeskContainer.outerMarginTop

                        // 1. Multi-layered soft 3D ambient + contact drop shadows on charcoal desk
                        Rectangle {
                            x: -10; y: 18
                            width: parent.width + 20; height: parent.height + 16
                            radius: 16
                            color: "#22000000"
                        }
                        Rectangle {
                            x: -4; y: 11
                            width: parent.width + 8; height: parent.height + 10
                            radius: 13
                            color: "#36000000"
                        }
                        Rectangle {
                            x: 0; y: 5
                            width: parent.width; height: parent.height + 4
                            radius: 10
                            color: "#52000000"
                        }

                        // 2. 3 Interactive 3D Draped Satin Ribbons hanging below bottom spine
                        Item {
                            id: ribbonShelf
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: leatherCoverSlab.bottom
                            anchors.topMargin: -14
                            width: 140
                            height: 66
                            z: 1

                            Repeater {
                                model: bible.ribbons
                                delegate: Item {
                                    id: ribbonItem
                                    required property var modelData
                                    required property int index
                                    readonly property color ribbonHex: (index < root.bindingRibbonColors.length)
                                                                       ? root.bindingRibbonColors[index]
                                                                       : (modelData.color || "#8C2228")
                                    readonly property bool hovered: ribbonMouse.containsMouse
                                    readonly property real baseAngle: index === 0 ? -7.5 : (index === 1 ? 0.8 : 8.5)
                                    readonly property real baseLen: index === 0 ? 54 : (index === 1 ? 62 : 50)

                                    x: 34 + index * 28
                                    y: hovered ? 3 : 0
                                    width: 18
                                    height: hovered ? baseLen + 6 : baseLen
                                    transformOrigin: Item.Top
                                    rotation: hovered ? baseAngle * 0.65 : baseAngle

                                    Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                    Canvas {
                                        id: ribbonCanvas
                                        anchors.fill: parent
                                        property color fillHex: ribbonItem.ribbonHex
                                        onFillHexChanged: requestPaint()
                                        onHeightChanged: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var w = width
                                            var h = height
                                            var notch = 7

                                            // Soft cast shadow on charcoal desk
                                            ctx.save()
                                            ctx.beginPath()
                                            ctx.moveTo(3, 2)
                                            ctx.lineTo(w - 1, 2)
                                            ctx.lineTo(w - 1, h)
                                            ctx.lineTo(w * 0.5 + 1, h - notch)
                                            ctx.lineTo(3, h)
                                            ctx.closePath()
                                            ctx.fillStyle = "rgba(0,0,0,0.42)"
                                            ctx.fill()
                                            ctx.restore()

                                            // Dovetail ribbon path
                                            ctx.beginPath()
                                            ctx.moveTo(1, 0)
                                            ctx.lineTo(w - 3, 0)
                                            ctx.lineTo(w - 3, h - 2)
                                            ctx.lineTo((w - 2) * 0.5, h - notch - 2)
                                            ctx.lineTo(1, h - 2)
                                            ctx.closePath()

                                            var grad = ctx.createLinearGradient(1, 0, w - 3, 0)
                                            grad.addColorStop(0.0, Qt.darker(fillHex, 1.38).toString())
                                            grad.addColorStop(0.28, fillHex.toString())
                                            grad.addColorStop(0.54, Qt.lighter(fillHex, 1.28).toString())
                                            grad.addColorStop(0.82, fillHex.toString())
                                            grad.addColorStop(1.0, Qt.darker(fillHex, 1.45).toString())
                                            ctx.fillStyle = grad
                                            ctx.fill()

                                            // Subtle top shadow emerging from book spine
                                            var topShade = ctx.createLinearGradient(0, 0, 0, 18)
                                            topShade.addColorStop(0.0, "rgba(0,0,0,0.52)")
                                            topShade.addColorStop(1.0, "rgba(0,0,0,0.0)")
                                            ctx.fillStyle = topShade
                                            ctx.fill()

                                            // Fine gold-tinted woven selvedge edges
                                            ctx.strokeStyle = "rgba(255,244,214,0.22)"
                                            ctx.lineWidth = 0.8
                                            ctx.beginPath()
                                            ctx.moveTo(2.5, 0)
                                            ctx.lineTo(2.5, h - 4)
                                            ctx.moveTo(w - 4.5, 0)
                                            ctx.lineTo(w - 4.5, h - 4)
                                            ctx.stroke()
                                        }
                                    }

                                    MouseArea {
                                        id: ribbonMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(mouse) {
                                            audio.playRibbonSlide()
                                            if (mouse.button === Qt.RightButton) {
                                                bible.setRibbonToCurrent(ribbonItem.index)
                                                backend.showStatus("Pinned Ribbon " + (ribbonItem.index + 1) + " to "
                                                                   + bible.currentBookName + " " + bible.currentChapter)
                                            } else {
                                                root.triggerPageTurn(true)
                                                bible.jumpToRibbon(ribbonItem.index)
                                            }
                                        }
                                    }

                                    ToolTip.visible: ribbonMouse.containsMouse
                                    ToolTip.delay: 260
                                    ToolTip.text: "Ribbon " + (ribbonItem.index + 1) + " \u00B7 "
                                                  + (ribbonItem.modelData.reference || "")
                                                  + " (Click to jump \u00B7 Right-click to pin)"
                                }
                            }
                        }

                        // 3. GPU Normal-Mapped Goatskin Leather Cover Slab (Yapp Overhang)
                        Item {
                            id: leatherCoverSlab
                            anchors.fill: parent
                            z: 2

                            // Tactile goatskin leather texture base (visible under software fallback & guarantees texture backing)
                            Rectangle {
                                anchors.fill: parent
                                radius: 5
                                color: (root.currentBinding && root.currentBinding.leatherTop) ? root.currentBinding.leatherTop : "#1E3557"
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: "image://pbr/" + root.bindingTextureId
                                    fillMode: Image.Tile
                                    smooth: true
                                }

                                // Soft 3D yapp perimeter bevel & warm overhead lamp sheen for software fallback
                                Rectangle {
                                    anchors.fill: parent
                                    visible: !backend.shadersSupported
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#28FFF2DC" }
                                        GradientStop { position: 0.14; color: "#00000000" }
                                        GradientStop { position: 0.86; color: "#14000000" }
                                        GradientStop { position: 1.0; color: "#52000000" }
                                    }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    visible: !backend.shadersSupported
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#42000000" }
                                        GradientStop { position: 0.04; color: "#00000000" }
                                        GradientStop { position: 0.96; color: "#00000000" }
                                        GradientStop { position: 1.0; color: "#4A000000" }
                                    }
                                }
                            }

                            ShaderEffect {
                                id: leatherShader
                                anchors.fill: parent
                                visible: backend.shadersSupported
                                property var source: leatherAlbedoImg
                                property var normalMap: leatherNormalImg
                                property real roughness: 0.42
                                property real bevelWidth: 0.045
                                property real normalStrength: 1.35
                                property real tileScale: 2.4
                                property vector2d lightPos: Qt.vector2d(root.hoverLightX, root.hoverLightY)
                                property color goldColor: root.bindingGold
                                fragmentShader: "qrc:/shaders/leather3d.frag.qsb"
                            }

                            // Perimeter recessed saddle stitching & gold-foil corner tooling
                            Canvas {
                                id: leatherStitchCanvas
                                anchors.fill: parent
                                property color stitchHex: root.bindingStitch
                                property color foilHex: root.bindingGold
                                property int insetX: Math.max(4, Math.round(root.yappH * 0.48))
                                property int insetY: Math.max(4, Math.round(root.yappV * 0.48))
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                onStitchHexChanged: requestPaint()
                                onFoilHexChanged: requestPaint()
                                onInsetXChanged: requestPaint()
                                onInsetYChanged: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    if (width < 40 || height < 40) return

                                    // Perimeter saddle stitch groove
                                    var ix = insetX
                                    var iy = insetY
                                    ctx.save()
                                    ctx.strokeStyle = "rgba(0,0,0,0.45)"
                                    ctx.lineWidth = 1.6
                                    ctx.strokeRect(ix, iy, width - ix * 2, height - iy * 2)

                                    ctx.setLineDash([4, 3])
                                    ctx.strokeStyle = stitchHex.toString()
                                    ctx.globalAlpha = 0.72
                                    ctx.lineWidth = 1.0
                                    ctx.strokeRect(ix, iy, width - ix * 2, height - iy * 2)
                                    ctx.restore()

                                    // Subtle gold-foil heirloom corner brackets
                                    var cLen = 18
                                    var cx = ix + 3
                                    var cy = iy + 3
                                    ctx.save()
                                    ctx.strokeStyle = foilHex.toString()
                                    ctx.globalAlpha = 0.48
                                    ctx.lineWidth = 1.1
                                    ctx.beginPath()
                                    // Top-left
                                    ctx.moveTo(cx, cy + cLen); ctx.lineTo(cx, cy); ctx.lineTo(cx + cLen, cy)
                                    // Top-right
                                    ctx.moveTo(width - cx - cLen, cy); ctx.lineTo(width - cx, cy); ctx.lineTo(width - cx, cy + cLen)
                                    // Bottom-left
                                    ctx.moveTo(cx, height - cy - cLen); ctx.lineTo(cx, height - cy); ctx.lineTo(cx + cLen, height - cy)
                                    // Bottom-right
                                    ctx.moveTo(width - cx - cLen, height - cy); ctx.lineTo(width - cx, height - cy); ctx.lineTo(width - cx, height - cy - cLen)
                                    ctx.stroke()
                                    ctx.restore()
                                }
                            }

                            // Crisp edge sheen border around cover
                            Rectangle {
                                anchors.fill: parent
                                color: "transparent"
                                border.color: "#44FFFFFF"
                                border.width: 1
                                opacity: 0.25
                            }
                        }

                        // 4. Inside Leather Liner & Red-under-Gold Art-Gilt Stacked Page Block
                        Item {
                            id: pageBlockOuter
                            anchors.fill: parent
                            anchors.leftMargin: root.yappH
                            anchors.rightMargin: root.yappH
                            anchors.topMargin: root.yappV
                            anchors.bottomMargin: root.yappV
                            z: 3

                            // Inner leather liner recess
                            Rectangle {
                                anchors.fill: parent
                                color: root.bindingLiner
                                radius: 2
                            }

                            // Left Art-Gilt Stacked Page Block Edge
                            Image {
                                id: leftGiltEdge
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 2
                                anchors.bottomMargin: 8
                                width: root.leftEdgeDepth
                                source: "image://pbr/art_gilt_edge"
                                fillMode: Image.Tile
                                smooth: true
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#58000000" }
                                        GradientStop { position: 0.55; color: "#12000000" }
                                        GradientStop { position: 1.0; color: "#34000000" }
                                    }
                                }
                            }

                            // Right Art-Gilt Stacked Page Block Edge
                            Image {
                                id: rightGiltEdge
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 2
                                anchors.bottomMargin: 8
                                width: root.rightEdgeDepth
                                source: "image://pbr/art_gilt_edge"
                                fillMode: Image.Tile
                                smooth: true
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#34000000" }
                                        GradientStop { position: 0.45; color: "#10000000" }
                                        GradientStop { position: 1.0; color: "#58000000" }
                                    }
                                }
                            }

                            // Bottom Art-Gilt Stacked Page Block Edge (red-under-gold)
                            Image {
                                id: bottomGiltEdge
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 2
                                anchors.rightMargin: 2
                                height: 9
                                source: "image://pbr/art_gilt_edge"
                                fillMode: Image.Tile
                                smooth: true
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#44000000" }
                                        GradientStop { position: 0.45; color: "#0C000000" }
                                        GradientStop { position: 1.0; color: "#68000000" }
                                    }
                                }
                                // Center spine pinch shadow on bottom edge
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 28
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 0.5; color: "#90000000" }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }
                            }

                            // 5. 3D Curved Open-Book Spread Surface
                            Item {
                                id: openSpreadSurface
                                anchors.fill: parent
                                anchors.leftMargin: root.leftEdgeDepth
                                anchors.rightMargin: root.rightEdgeDepth
                                anchors.topMargin: 2
                                anchors.bottomMargin: 9
                                clip: true

                                // Archival warm ivory India Bible paper base (ensures warm cream paper in software mode too)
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

                                // GPU Curved Paper + Spine Shadow + Page-Turn Curl Shader
                                ShaderEffect {
                                    id: spreadPaperShader
                                    anchors.fill: parent
                                    visible: backend.shadersSupported
                                    property var source: biblePaperImg
                                    property real gutterSide: 0.0
                                    property real gutterDepth: 0.72
                                    property real grainAmount: Math.max(0.35, config.paperGrain)
                                    property real warmth: config.paperWarmth
                                    property real turnProgress: root.pageTurnProgress
                                    fragmentShader: "qrc:/shaders/paper3d.frag.qsb"
                                }

                                // Subtle frontlight warmth tint on software backend
                                Rectangle {
                                    anchors.fill: parent
                                    visible: !backend.shadersSupported && config.paperWarmth > 0.02
                                    color: "#F5D08A"
                                    opacity: Math.min(0.12, config.paperWarmth * 0.14)
                                }

                                // Cylindrical 3D open-book spine-gutter AO & arched page crown illumination
                                Canvas {
                                    id: spreadCurvatureCanvas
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

                                        // Horizontal two-page cylindrical shading (fore-edge roll -> lit crown -> deep stitched gutter -> lit crown -> fore-edge)
                                        var hGrad = ctx.createLinearGradient(0, 0, width, 0)
                                        hGrad.addColorStop(0.00, "rgba(42, 30, 16, " + (0.16 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.05, "rgba(42, 30, 16, " + (0.04 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.24, "rgba(255, 252, 244, " + (0.20 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.41, "rgba(48, 34, 18, " + (0.05 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.47, "rgba(38, 25, 12, " + (0.22 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.50, "rgba(28, 18, 8, " + (0.44 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.53, "rgba(38, 25, 12, " + (0.22 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.59, "rgba(48, 34, 18, " + (0.05 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.76, "rgba(255, 252, 244, " + (0.20 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(0.95, "rgba(42, 30, 16, " + (0.04 * strength).toFixed(3) + ")")
                                        hGrad.addColorStop(1.00, "rgba(42, 30, 16, " + (0.16 * strength).toFixed(3) + ")")
                                        ctx.fillStyle = hGrad
                                        ctx.fillRect(0, 0, width, height)

                                        // Subtle top & bottom paper-block deckle shadow
                                        var vGrad = ctx.createLinearGradient(0, 0, 0, height)
                                        vGrad.addColorStop(0.00, "rgba(42, 30, 16, " + (0.10 * strength).toFixed(3) + ")")
                                        vGrad.addColorStop(0.04, "rgba(0, 0, 0, 0.0)")
                                        vGrad.addColorStop(0.96, "rgba(0, 0, 0, 0.0)")
                                        vGrad.addColorStop(1.00, "rgba(42, 30, 16, " + (0.12 * strength).toFixed(3) + ")")
                                        ctx.fillStyle = vGrad
                                        ctx.fillRect(0, 0, width, height)
                                    }
                                }

                                // Center stitched spine crease line
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 1
                                    color: "#55281B0E"
                                }

                                // Top running header inside heirloom Bible pages
                                RowLayout {
                                    id: runningHeader
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.leftMargin: 34
                                    anchors.rightMargin: 34
                                    anchors.topMargin: 12
                                    height: 22

                                    Label {
                                        text: bible.currentBookName.toUpperCase() + "  " + bible.currentChapter
                                        color: root.pageInkMuted
                                        font.family: backend.readingFontFamily
                                        font.pixelSize: 10
                                        font.letterSpacing: 1.8
                                    }
                                    Item { Layout.fillWidth: true }
                                    Label {
                                        text: config.bibleParallelSplit
                                              ? (root.translationLabel(bible.currentTranslation)
                                                 + "  \u2022  "
                                                 + root.translationLabel(bible.secondaryTranslation))
                                              : root.translationLabel(bible.currentTranslation)
                                        color: root.pageInkMuted
                                        font.family: backend.readingFontFamily
                                        font.pixelSize: 10
                                        font.letterSpacing: 1.4
                                    }
                                }

                                // Thin classical rule beneath running header
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: runningHeader.bottom
                                    anchors.leftMargin: 34
                                    anchors.rightMargin: 34
                                    anchors.topMargin: 4
                                    height: 1
                                    color: "#22614F38"
                                }

                                // Scripture Content Area on the 3D Spread
                                Item {
                                    id: heirloomTextHost
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: runningHeader.bottom
                                    anchors.bottom: parent.bottom
                                    anchors.topMargin: 10
                                    anchors.bottomMargin: 16
                                    opacity: 1.0 - 0.22 * Math.sin(root.pageTurnProgress * Math.PI)

                                    // Layout 1: Two-Page Spread (Double Column OR Parallel Split)
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 32
                                        anchors.rightMargin: 32
                                        spacing: 48
                                        visible: config.bibleDoubleColumn || config.bibleParallelSplit

                                        // LEFT PAGE
                                        Flickable {
                                            id: leftColFlick
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            clip: true
                                            contentWidth: width
                                            contentHeight: leftColContent.implicitHeight + 24
                                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                            ColumnLayout {
                                                id: leftColContent
                                                width: leftColFlick.width - 8
                                                spacing: 6

                                                Label {
                                                    visible: config.bibleParallelSplit
                                                    text: root.translationLabel(bible.currentTranslation)
                                                    color: "#8C6D3F"
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: 11
                                                    font.weight: Font.DemiBold
                                                    font.letterSpacing: 1.2
                                                    bottomPadding: 4
                                                }

                                                // Paragraph view (left half or primary parallel)
                                                Text {
                                                    visible: config.bibleParagraphMode
                                                    Layout.fillWidth: true
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.RichText
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: config.fontSize
                                                    lineHeight: config.lineSpacing
                                                    color: root.pageInk
                                                    text: root.buildParagraphHtml(
                                                        config.bibleParallelSplit
                                                            ? bible.verses
                                                            : root.sliceVerses(bible.verses, 0, root.splitPoint(bible.verses)),
                                                        true, true)
                                                    onLinkActivated: function(link) { root.handleParagraphLink(link) }
                                                }

                                                // Verse-by-verse view (left half or primary parallel)
                                                Repeater {
                                                    model: config.bibleParagraphMode
                                                           ? []
                                                           : (config.bibleParallelSplit
                                                              ? bible.verses
                                                              : root.sliceVerses(bible.verses, 0, root.splitPoint(bible.verses)))
                                                    delegate: Rectangle {
                                                        id: leftVerseRow
                                                        required property var modelData
                                                        readonly property string hlColor: root.verseHighlightColor(modelData.verse)
                                                        readonly property bool hasNote: root.verseNoteText(modelData.verse).length > 0
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: leftVerseText.implicitHeight + 8
                                                        radius: 4
                                                        color: hlColor.length > 0
                                                               ? Qt.alpha(hlColor, 0.28)
                                                               : (leftVerseMouse.containsMouse ? "#10614F38" : "transparent")

                                                        Text {
                                                            id: leftVerseText
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            anchors.leftMargin: 4
                                                            anchors.rightMargin: 4
                                                            wrapMode: Text.WordWrap
                                                            textFormat: Text.RichText
                                                            font.family: backend.readingFontFamily
                                                            font.pixelSize: config.fontSize
                                                            lineHeight: config.lineSpacing
                                                            color: leftVerseRow.modelData.isRedLetter ? root.pageRedLetter : root.pageInk
                                                            text: "<sup style='font-size:" + Math.max(10, Math.round(config.fontSize * 0.62))
                                                                  + "px;font-weight:600;color:#8C6D3F;'>"
                                                                  + leftVerseRow.modelData.verse + "</sup>&nbsp;"
                                                                  + (leftVerseRow.modelData.richText || leftVerseRow.modelData.text || "")
                                                                  + (leftVerseRow.hasNote ? "&nbsp;<sup style='color:#8C6D3F;'>&#9998;</sup>" : "")
                                                        }

                                                        MouseArea {
                                                            id: leftVerseMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.openVerseInspector(leftVerseRow.modelData.verse, leftVerseRow.modelData.text)
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // RIGHT PAGE
                                        Flickable {
                                            id: rightColFlick
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            clip: true
                                            contentWidth: width
                                            contentHeight: rightColContent.implicitHeight + 24
                                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                            ColumnLayout {
                                                id: rightColContent
                                                width: rightColFlick.width - 8
                                                spacing: 6

                                                Label {
                                                    visible: config.bibleParallelSplit
                                                    text: root.translationLabel(bible.secondaryTranslation)
                                                    color: "#8C6D3F"
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: 11
                                                    font.weight: Font.DemiBold
                                                    font.letterSpacing: 1.2
                                                    bottomPadding: 4
                                                }

                                                Text {
                                                    visible: config.bibleParagraphMode
                                                    Layout.fillWidth: true
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.RichText
                                                    font.family: backend.readingFontFamily
                                                    font.pixelSize: config.fontSize
                                                    lineHeight: config.lineSpacing
                                                    color: root.pageInk
                                                    text: root.buildParagraphHtml(
                                                        config.bibleParallelSplit
                                                            ? bible.secondaryVerses
                                                            : root.sliceVerses(bible.verses, root.splitPoint(bible.verses), bible.verses.length),
                                                        config.bibleParallelSplit, true)
                                                    onLinkActivated: function(link) { root.handleParagraphLink(link) }
                                                }

                                                Repeater {
                                                    model: config.bibleParagraphMode
                                                           ? []
                                                           : (config.bibleParallelSplit
                                                              ? bible.secondaryVerses
                                                              : root.sliceVerses(bible.verses, root.splitPoint(bible.verses), bible.verses.length))
                                                    delegate: Rectangle {
                                                        id: rightVerseRow
                                                        required property var modelData
                                                        readonly property string hlColor: root.verseHighlightColor(modelData.verse)
                                                        readonly property bool hasNote: root.verseNoteText(modelData.verse).length > 0
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: rightVerseText.implicitHeight + 8
                                                        radius: 4
                                                        color: hlColor.length > 0
                                                               ? Qt.alpha(hlColor, 0.28)
                                                               : (rightVerseMouse.containsMouse ? "#10614F38" : "transparent")

                                                        Text {
                                                            id: rightVerseText
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            anchors.leftMargin: 4
                                                            anchors.rightMargin: 4
                                                            wrapMode: Text.WordWrap
                                                            textFormat: Text.RichText
                                                            font.family: backend.readingFontFamily
                                                            font.pixelSize: config.fontSize
                                                            lineHeight: config.lineSpacing
                                                            color: rightVerseRow.modelData.isRedLetter ? root.pageRedLetter : root.pageInk
                                                            text: "<sup style='font-size:" + Math.max(10, Math.round(config.fontSize * 0.62))
                                                                  + "px;font-weight:600;color:#8C6D3F;'>"
                                                                  + rightVerseRow.modelData.verse + "</sup>&nbsp;"
                                                                  + (rightVerseRow.modelData.richText || rightVerseRow.modelData.text || "")
                                                                  + (rightVerseRow.hasNote ? "&nbsp;<sup style='color:#8C6D3F;'>&#9998;</sup>" : "")
                                                        }

                                                        MouseArea {
                                                            id: rightVerseMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.openVerseInspector(rightVerseRow.modelData.verse, rightVerseRow.modelData.text)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Layout 2: Single Column centered on Heirloom Spread
                                    Flickable {
                                        id: heirloomSingleFlick
                                        anchors.fill: parent
                                        visible: !config.bibleDoubleColumn && !config.bibleParallelSplit
                                        clip: true
                                        contentWidth: width
                                        contentHeight: heirloomSingleCol.implicitHeight + 40
                                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                        ColumnLayout {
                                            id: heirloomSingleCol
                                            width: Math.min(heirloomSingleFlick.width - 80, config.columnWidth)
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            spacing: 6

                                            Text {
                                                visible: config.bibleParagraphMode
                                                Layout.fillWidth: true
                                                wrapMode: Text.WordWrap
                                                textFormat: Text.RichText
                                                font.family: backend.readingFontFamily
                                                font.pixelSize: config.fontSize
                                                lineHeight: config.lineSpacing
                                                color: root.pageInk
                                                text: root.buildParagraphHtml(bible.verses, true, true)
                                                onLinkActivated: function(link) { root.handleParagraphLink(link) }
                                            }

                                            Repeater {
                                                model: config.bibleParagraphMode ? [] : bible.verses
                                                delegate: Rectangle {
                                                    id: singleHeirloomRow
                                                    required property var modelData
                                                    readonly property string hlColor: root.verseHighlightColor(modelData.verse)
                                                    readonly property bool hasNote: root.verseNoteText(modelData.verse).length > 0
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: singleHeirloomText.implicitHeight + 8
                                                    radius: 4
                                                    color: hlColor.length > 0
                                                           ? Qt.alpha(hlColor, 0.28)
                                                           : (singleHeirloomMouse.containsMouse ? "#10614F38" : "transparent")

                                                    Text {
                                                        id: singleHeirloomText
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        anchors.leftMargin: 6
                                                        anchors.rightMargin: 6
                                                        wrapMode: Text.WordWrap
                                                        textFormat: Text.RichText
                                                        font.family: backend.readingFontFamily
                                                        font.pixelSize: config.fontSize
                                                        lineHeight: config.lineSpacing
                                                        color: singleHeirloomRow.modelData.isRedLetter ? root.pageRedLetter : root.pageInk
                                                        text: "<sup style='font-size:" + Math.max(10, Math.round(config.fontSize * 0.62))
                                                              + "px;font-weight:600;color:#8C6D3F;'>"
                                                              + singleHeirloomRow.modelData.verse + "</sup>&nbsp;"
                                                              + (singleHeirloomRow.modelData.richText || singleHeirloomRow.modelData.text || "")
                                                              + (singleHeirloomRow.hasNote ? "&nbsp;<sup style='color:#8C6D3F;'>&#9998;</sup>" : "")
                                                    }

                                                    MouseArea {
                                                        id: singleHeirloomMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.openVerseInspector(singleHeirloomRow.modelData.verse, singleHeirloomRow.modelData.text)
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

                // =============================================================
                // MODE B: CLEAN E-INK BIBLE READER MODE
                // =============================================================
                Flickable {
                    id: primaryFlick
                    anchors.fill: parent
                    visible: !root.heirloom
                    clip: true
                    contentWidth: width
                    contentHeight: einkBibleColumn.implicitHeight + 72
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    ColumnLayout {
                        id: einkBibleColumn
                        width: Math.min(primaryFlick.width - 64,
                                        (config.bibleParallelSplit || config.bibleDoubleColumn)
                                            ? Math.min(1160, primaryFlick.width - 64)
                                            : config.columnWidth)
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 28
                        spacing: 14

                        // Chapter editorial header
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.translationLabel(bible.currentTranslation)
                                      + (config.bibleParallelSplit
                                         ? ("  \u00B7  " + root.translationLabel(bible.secondaryTranslation))
                                         : "")
                                color: root.pageInkMuted
                                font.pixelSize: 11
                                font.letterSpacing: 1.8
                            }
                            Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: bible.currentBookName + " " + bible.currentChapter
                                color: root.pageInk
                                font.family: backend.readingFontFamily
                                font.pixelSize: Math.round(config.fontSize * 1.55)
                                font.weight: Font.DemiBold
                            }
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 56
                                Layout.preferredHeight: 1
                                Layout.topMargin: 6
                                color: root.chromeBorder
                            }
                        }

                        // Parallel split or single column in E-Ink mode
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 32

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                spacing: 6

                                Label {
                                    visible: config.bibleParallelSplit
                                    text: root.translationLabel(bible.currentTranslation)
                                    color: root.chromeAccent
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 1.1
                                }

                                Text {
                                    visible: config.bibleParagraphMode
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    textFormat: Text.RichText
                                    font.family: backend.readingFontFamily
                                    font.pixelSize: config.fontSize
                                    lineHeight: config.lineSpacing
                                    color: root.pageInk
                                    text: root.buildParagraphHtml(bible.verses, true, true)
                                    onLinkActivated: function(link) { root.handleParagraphLink(link) }
                                }

                                Repeater {
                                    model: config.bibleParagraphMode ? [] : bible.verses
                                    delegate: Rectangle {
                                        id: einkRow
                                        required property var modelData
                                        readonly property string hlColor: root.verseHighlightColor(modelData.verse)
                                        readonly property bool hasNote: root.verseNoteText(modelData.verse).length > 0
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: einkText.implicitHeight + 10
                                        radius: 5
                                        color: hlColor.length > 0
                                               ? Qt.alpha(hlColor, root.themeMap.isDark ? 0.24 : 0.30)
                                               : (einkMouse.containsMouse ? (root.themeMap.selection || "#14000000") : "transparent")

                                        Text {
                                            id: einkText
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: 6
                                            anchors.rightMargin: 6
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.RichText
                                            font.family: backend.readingFontFamily
                                            font.pixelSize: config.fontSize
                                            lineHeight: config.lineSpacing
                                            color: einkRow.modelData.isRedLetter ? root.pageRedLetter : root.pageInk
                                            text: "<sup style='font-size:" + Math.max(10, Math.round(config.fontSize * 0.62))
                                                  + "px;font-weight:600;color:" + root.chromeAccent + ";'>"
                                                  + einkRow.modelData.verse + "</sup>&nbsp;"
                                                  + (einkRow.modelData.richText || einkRow.modelData.text || "")
                                                  + (einkRow.hasNote ? "&nbsp;<sup style='color:" + root.chromeAccent + ";'>&#9998;</sup>" : "")
                                        }

                                        MouseArea {
                                            id: einkMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.openVerseInspector(einkRow.modelData.verse, einkRow.modelData.text)
                                        }
                                    }
                                }
                            }

                            // Secondary parallel column in E-Ink mode
                            ColumnLayout {
                                visible: config.bibleParallelSplit
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                spacing: 6

                                Label {
                                    text: root.translationLabel(bible.secondaryTranslation)
                                    color: root.chromeAccent
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 1.1
                                }

                                Text {
                                    visible: config.bibleParagraphMode
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    textFormat: Text.RichText
                                    font.family: backend.readingFontFamily
                                    font.pixelSize: config.fontSize
                                    lineHeight: config.lineSpacing
                                    color: root.pageInk
                                    text: root.buildParagraphHtml(bible.secondaryVerses, true, true)
                                    onLinkActivated: function(link) { root.handleParagraphLink(link) }
                                }

                                Repeater {
                                    model: config.bibleParagraphMode ? [] : bible.secondaryVerses
                                    delegate: Rectangle {
                                        id: einkSecRow
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: einkSecText.implicitHeight + 10
                                        radius: 5
                                        color: einkSecMouse.containsMouse ? (root.themeMap.selection || "#14000000") : "transparent"

                                        Text {
                                            id: einkSecText
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: 6
                                            anchors.rightMargin: 6
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.RichText
                                            font.family: backend.readingFontFamily
                                            font.pixelSize: config.fontSize
                                            lineHeight: config.lineSpacing
                                            color: einkSecRow.modelData.isRedLetter ? root.pageRedLetter : root.pageInk
                                            text: "<sup style='font-size:" + Math.max(10, Math.round(config.fontSize * 0.62))
                                                  + "px;font-weight:600;color:" + root.chromeAccent + ";'>"
                                                  + einkSecRow.modelData.verse + "</sup>&nbsp;"
                                                  + (einkSecRow.modelData.richText || einkSecRow.modelData.text || "")
                                        }

                                        MouseArea {
                                            id: einkSecMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.openVerseInspector(einkSecRow.modelData.verse, einkSecRow.modelData.text)
                                        }
                                    }
                                }
                            }
                        }

                        // Chapter footer navigation in E-Ink mode
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 20
                            Button {
                                text: "\u2039 Previous Chapter"
                                flat: true
                                focusPolicy: Qt.NoFocus
                                onClicked: root.prevChapter()
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "Next Chapter \u203A"
                                flat: true
                                focusPolicy: Qt.NoFocus
                                onClicked: root.nextChapter()
                            }
                        }
                    }
                }

                // Loading / Network status pill
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    visible: bible.loading || bible.errorMessage.length > 0
                    width: statusRow.implicitWidth + 24
                    height: 30
                    radius: 15
                    color: root.heirloom ? "#DD1E1F1C" : (root.themeMap.surface || "#ECE9E2")
                    border.color: root.chromeBorder
                    border.width: 1
                    z: 10

                    RowLayout {
                        id: statusRow
                        anchors.centerIn: parent
                        spacing: 8
                        BusyIndicator {
                            visible: bible.loading
                            running: bible.loading
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                        }
                        Label {
                            text: bible.loading
                                  ? ("Loading " + bible.currentBookName + " " + bible.currentChapter + "\u2026")
                                  : bible.errorMessage
                            color: root.chromeInk
                            font.pixelSize: 11
                        }
                    }
                }
            }

            // =================================================================
            // COLLAPSIBLE STUDY MARGIN SIDEBAR (Notes, Cross-Refs, Search)
            // =================================================================
            Rectangle {
                id: studySidebar
                Layout.preferredWidth: root.sidebarOpen ? 316 : 0
                Layout.fillHeight: true
                clip: true
                color: root.heirloom ? "#1A1B19" : (root.themeMap.sidebar || "#EBE7DF")

                Behavior on Layout.preferredWidth {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 1
                    color: root.chromeBorder
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10
                    visible: studySidebar.width > 40

                    // Sidebar Tab Bar
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: ["Notes", "Cross-Refs", "Search"]
                            delegate: Button {
                                id: sTabBtn
                                required property string modelData
                                required property int index
                                readonly property bool active: root.sidebarTab === index
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                focusPolicy: Qt.NoFocus
                                onClicked: root.sidebarTab = index
                                background: Rectangle {
                                    radius: 6
                                    color: sTabBtn.active
                                           ? (root.heirloom ? "#2A2922" : (root.themeMap.selection || "#E2DDD1"))
                                           : "transparent"
                                    border.color: sTabBtn.active ? root.chromeAccent : root.chromeBorder
                                    border.width: 1
                                }
                                contentItem: Label {
                                    text: sTabBtn.modelData
                                    color: sTabBtn.active ? root.chromeAccent : root.chromeInkMuted
                                    font.pixelSize: 11
                                    font.weight: sTabBtn.active ? Font.DemiBold : Font.Normal
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }

                    // TAB 0: NOTES & HIGHLIGHTS (Current Chapter)
                    Flickable {
                        visible: root.sidebarTab === 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: notesTabCol.implicitHeight + 16
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        ColumnLayout {
                            id: notesTabCol
                            width: parent.width
                            spacing: 10

                            Label {
                                text: "CHAPTER NOTES (" + bible.currentBookName + " " + bible.currentChapter + ")"
                                color: root.chromeInkMuted
                                font.pixelSize: 10
                                font.letterSpacing: 1.2
                            }

                            Repeater {
                                model: {
                                    // Re-evaluate whenever verseNotes or chapter changes
                                    var _n = bible.verseNotes
                                    var _c = bible.currentChapter
                                    var _b = bible.currentBookNumber
                                    return bible.currentChapterNotes()
                                }
                                delegate: Rectangle {
                                    id: noteCard
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: noteCardCol.implicitHeight + 16
                                    radius: 7
                                    color: root.heirloom ? "#222320" : (root.themeMap.paper || "#F4F1EA")
                                    border.color: root.chromeBorder
                                    border.width: 1

                                    ColumnLayout {
                                        id: noteCardCol
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 4

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Label {
                                                text: noteCard.modelData.reference || ("v." + noteCard.modelData.verse)
                                                color: root.chromeAccent
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                            }
                                            Item { Layout.fillWidth: true }
                                            ToolButton {
                                                Layout.preferredWidth: 22
                                                Layout.preferredHeight: 22
                                                text: "\u2715"
                                                font.pixelSize: 10
                                                focusPolicy: Qt.NoFocus
                                                onClicked: bible.setVerseNote(noteCard.modelData.bookNumber,
                                                                              noteCard.modelData.chapter,
                                                                              noteCard.modelData.verse, "")
                                                contentItem: Label {
                                                    text: "\u2715"
                                                    color: root.chromeInkMuted
                                                    font.pixelSize: 10
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                }
                                            }
                                        }
                                        Label {
                                            Layout.fillWidth: true
                                            text: noteCard.modelData.note || ""
                                            color: root.chromeInk
                                            font.pixelSize: 12
                                            wrapMode: Text.WordWrap
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        z: -1
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.openVerseInspector(noteCard.modelData.verse, noteCard.modelData.preview || "")
                                    }
                                }
                            }

                            Label {
                                visible: {
                                    var _n = bible.verseNotes
                                    var _c = bible.currentChapter
                                    var _b = bible.currentBookNumber
                                    return bible.currentChapterNotes().length === 0
                                }
                                Layout.fillWidth: true
                                text: "Click any verse to add a margin note."
                                color: root.chromeInkMuted
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                Layout.topMargin: 4
                                color: root.chromeBorder
                                opacity: 0.6
                            }

                            Label {
                                text: "CHAPTER HIGHLIGHTS"
                                color: root.chromeInkMuted
                                font.pixelSize: 10
                                font.letterSpacing: 1.2
                            }

                            Repeater {
                                model: {
                                    var _h = bible.verseHighlights
                                    var _c = bible.currentChapter
                                    var _b = bible.currentBookNumber
                                    return bible.currentChapterHighlights()
                                }
                                delegate: Rectangle {
                                    id: hlCard
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: hlCardRow.implicitHeight + 14
                                    radius: 7
                                    color: root.heirloom ? "#222320" : (root.themeMap.paper || "#F4F1EA")
                                    border.color: root.chromeBorder
                                    border.width: 1

                                    RowLayout {
                                        id: hlCardRow
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 8

                                        Rectangle {
                                            Layout.preferredWidth: 4
                                            Layout.fillHeight: true
                                            radius: 2
                                            color: hlCard.modelData.color || "#E6C56B"
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            Label {
                                                text: hlCard.modelData.reference || ("v." + hlCard.modelData.verse)
                                                color: root.chromeAccent
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                            }
                                            Label {
                                                Layout.fillWidth: true
                                                text: hlCard.modelData.preview || ""
                                                color: root.chromeInk
                                                font.pixelSize: 11
                                                wrapMode: Text.WordWrap
                                                maximumLineCount: 2
                                                elide: Text.ElideRight
                                            }
                                        }
                                        ToolButton {
                                            Layout.preferredWidth: 22
                                            Layout.preferredHeight: 22
                                            text: "\u2715"
                                            font.pixelSize: 10
                                            focusPolicy: Qt.NoFocus
                                            onClicked: bible.setVerseHighlight(hlCard.modelData.bookNumber,
                                                                               hlCard.modelData.chapter,
                                                                               hlCard.modelData.verse, "")
                                            contentItem: Label {
                                                text: "\u2715"
                                                color: root.chromeInkMuted
                                                font.pixelSize: 10
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                            }
                                        }
                                    }
                                }
                            }

                            Label {
                                visible: {
                                    var _h = bible.verseHighlights
                                    var _c = bible.currentChapter
                                    var _b = bible.currentBookNumber
                                    return bible.currentChapterHighlights().length === 0
                                }
                                Layout.fillWidth: true
                                text: "No highlights in this chapter yet."
                                color: root.chromeInkMuted
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    // TAB 1: CROSS-REFERENCES
                    ListView {
                        visible: root.sidebarTab === 1
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 8
                        model: bible.crossReferences
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: xrefCard
                            required property var modelData
                            width: ListView.view.width
                            height: xrefCol.implicitHeight + 16
                            radius: 7
                            color: xrefMouse.containsMouse
                                   ? (root.heirloom ? "#282924" : (root.themeMap.selection || "#E2DDD1"))
                                   : (root.heirloom ? "#222320" : (root.themeMap.paper || "#F4F1EA"))
                            border.color: root.chromeBorder
                            border.width: 1

                            ColumnLayout {
                                id: xrefCol
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 3

                                RowLayout {
                                    Layout.fillWidth: true
                                    Label {
                                        text: "v." + xrefCard.modelData.verse + "  \u2192  " + (xrefCard.modelData.label || "")
                                        color: root.chromeAccent
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                    Item { Layout.fillWidth: true }
                                    Label {
                                        text: xrefCard.modelData.kind || ""
                                        color: root.chromeInkMuted
                                        font.pixelSize: 10
                                    }
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: xrefCard.modelData.detail || ""
                                    color: root.chromeInk
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                }
                            }

                            MouseArea {
                                id: xrefMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.triggerPageTurn(true)
                                    bible.selectBookAndChapter(xrefCard.modelData.targetBookNumber,
                                                               xrefCard.modelData.targetChapter)
                                }
                            }
                        }

                        Label {
                            anchors.centerIn: parent
                            width: parent.width - 24
                            visible: bible.crossReferences.length === 0
                            text: "No curated cross-references for this chapter.\nTry Genesis 1, Psalm 23, John 1, John 3, Romans 8, or Revelation 21."
                            color: root.chromeInkMuted
                            font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                        }
                    }

                    // TAB 2: OFFLINE SEARCH
                    ColumnLayout {
                        visible: root.sidebarTab === 2
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            TextField {
                                id: bibleSearchField
                                Layout.fillWidth: true
                                placeholderText: "Search cached Scripture\u2026"
                                font.pixelSize: 12
                                color: root.chromeInk
                                onAccepted: bible.searchOffline(text)
                            }
                            Button {
                                text: "Find"
                                Layout.preferredHeight: 34
                                focusPolicy: Qt.NoFocus
                                onClicked: bible.searchOffline(bibleSearchField.text)
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 7
                            model: bible.searchResults
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            delegate: Rectangle {
                                id: searchCard
                                required property var modelData
                                width: ListView.view.width
                                height: searchCol.implicitHeight + 14
                                radius: 7
                                color: searchMouse.containsMouse
                                       ? (root.heirloom ? "#282924" : (root.themeMap.selection || "#E2DDD1"))
                                       : (root.heirloom ? "#222320" : (root.themeMap.paper || "#F4F1EA"))
                                border.color: root.chromeBorder
                                border.width: 1

                                ColumnLayout {
                                    id: searchCol
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 3

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label {
                                            text: searchCard.modelData.reference || ""
                                            color: root.chromeAccent
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                        }
                                        Item { Layout.fillWidth: true }
                                        Label {
                                            text: searchCard.modelData.translation || ""
                                            color: root.chromeInkMuted
                                            font.pixelSize: 10
                                        }
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        text: searchCard.modelData.text || ""
                                        color: root.chromeInk
                                        font.pixelSize: 11
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: searchMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.triggerPageTurn(true)
                                        bible.selectBookAndChapter(searchCard.modelData.bookNumber,
                                                                   searchCard.modelData.chapter)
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
    // POPUP 1: 66-BOOK OT/NT & CHAPTER PICKER
    // =========================================================================
    Popup {
        id: bookChapterPopup
        anchors.centerIn: Overlay.overlay
        width: Math.min(root.width - 48, 760)
        height: Math.min(root.height - 64, 540)
        modal: true
        focus: true
        padding: 18

        background: Rectangle {
            radius: 12
            color: root.heirloom ? "#1C1D1A" : (root.themeMap.surface || "#EFECE5")
            border.color: root.chromeBorder
            border.width: 1
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Label {
                    text: "Scripture Navigation"
                    color: root.chromeInk
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Item { Layout.fillWidth: true }

                Repeater {
                    model: ["ALL", "OT", "NT"]
                    delegate: Button {
                        id: testBtn
                        required property string modelData
                        readonly property bool active: root.testamentFilter === modelData
                        Layout.preferredHeight: 28
                        focusPolicy: Qt.NoFocus
                        onClicked: root.testamentFilter = modelData
                        background: Rectangle {
                            radius: 6
                            color: testBtn.active ? (root.heirloom ? "#2F2B20" : (root.themeMap.selection || "#E4DFD3")) : "transparent"
                            border.color: testBtn.active ? root.chromeAccent : root.chromeBorder
                            border.width: 1
                        }
                        contentItem: Label {
                            text: testBtn.modelData === "ALL" ? "All 66" : (testBtn.modelData === "OT" ? "Old Testament" : "New Testament")
                            color: testBtn.active ? root.chromeAccent : root.chromeInkMuted
                            font.pixelSize: 11
                            leftPadding: 8
                            rightPadding: 8
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                // 66-Book Grid
                GridView {
                    id: bookGrid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 460
                    clip: true
                    cellWidth: 146
                    cellHeight: 34
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    model: {
                        const out = []
                        for (let i = 0; i < bible.books.length; ++i) {
                            const b = bible.books[i]
                            if (root.testamentFilter === "ALL" || b.testament === root.testamentFilter) {
                                out.push(b)
                            }
                        }
                        return out
                    }

                    delegate: Item {
                        id: bookCell
                        required property var modelData
                        width: bookGrid.cellWidth
                        height: bookGrid.cellHeight
                        readonly property bool selected: root.pickerBookNumber === modelData.bookNumber

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 6
                            color: bookCell.selected
                                   ? (root.heirloom ? "#322D21" : (root.themeMap.selection || "#E4DFD3"))
                                   : (bookCellMouse.containsMouse ? (root.heirloom ? "#252622" : "#10000000") : "transparent")
                            border.color: bookCell.selected ? root.chromeAccent : "transparent"
                            border.width: 1

                            Label {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                text: bookCell.modelData.name
                                color: bookCell.selected ? root.chromeAccent : root.chromeInk
                                font.pixelSize: 12
                                font.weight: bookCell.selected ? Font.DemiBold : Font.Normal
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: bookCellMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.pickerBookNumber = bookCell.modelData.bookNumber
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: root.chromeBorder
                }

                // Chapter Number Grid for selected book
                ColumnLayout {
                    id: chapterPickerCol
                    Layout.preferredWidth: 230
                    Layout.fillHeight: true
                    spacing: 8

                    readonly property var pickedBookObj: {
                        for (let i = 0; i < bible.books.length; ++i) {
                            if (bible.books[i].bookNumber === root.pickerBookNumber) {
                                return bible.books[i]
                            }
                        }
                        return bible.books.length > 0 ? bible.books[0] : ({ name: "Genesis", chapterCount: 50, bookNumber: 1 })
                    }

                    Label {
                        text: chapterPickerCol.pickedBookObj.name + " \u00B7 " + chapterPickerCol.pickedBookObj.chapterCount + " ch"
                        color: root.chromeAccent
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    GridView {
                        id: chapterGrid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        cellWidth: 44
                        cellHeight: 36
                        model: chapterPickerCol.pickedBookObj.chapterCount
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Item {
                            id: chapCell
                            required property int index
                            readonly property int chapNum: index + 1
                            readonly property bool isCurrent: root.pickerBookNumber === bible.currentBookNumber
                                                              && chapNum === bible.currentChapter
                            width: chapterGrid.cellWidth
                            height: chapterGrid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: 6
                                color: chapCell.isCurrent
                                       ? root.chromeAccent
                                       : (chapMouse.containsMouse ? (root.heirloom ? "#2A2B26" : "#18000000") : (root.heirloom ? "#222320" : "#0A000000"))

                                Label {
                                    anchors.centerIn: parent
                                    text: chapCell.chapNum
                                    color: chapCell.isCurrent ? "#161614" : root.chromeInk
                                    font.pixelSize: 12
                                    font.weight: chapCell.isCurrent ? Font.Bold : Font.Normal
                                }

                                MouseArea {
                                    id: chapMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.triggerPageTurn(true)
                                        bible.selectBookAndChapter(root.pickerBookNumber, chapCell.chapNum)
                                        bookChapterPopup.close()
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
    // POPUP 2: BINDING, YAPP & RIBBON QUICK PICKER
    // =========================================================================
    Popup {
        id: bindingPopup
        anchors.centerIn: Overlay.overlay
        width: 390
        modal: true
        focus: true
        padding: 18

        background: Rectangle {
            radius: 12
            color: "#1B1C19"
            border.color: root.bindingGold
            border.width: 1
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 14

            Label {
                text: "Heirloom Goatskin Binding"
                color: "#EFE9DC"
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            // 5 Goatskin Swatches
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: bible.bindings
                    delegate: ColumnLayout {
                        id: swCol
                        required property var modelData
                        readonly property bool active: config.bibleBinding === modelData.name
                        Layout.fillWidth: true
                        spacing: 4

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 42
                            Layout.preferredHeight: 42
                            radius: 21
                            color: swCol.modelData.leatherTop || "#1E3557"
                            border.color: swCol.active ? (swCol.modelData.goldFoil || "#E5C168") : "#44FFFFFF"
                            border.width: swCol.active ? 2.5 : 1

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    config.setBibleBinding(swCol.modelData.name)
                                    audio.playLeatherCreak()
                                }
                            }
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: swCol.modelData.name.split(" ")[0]
                            color: swCol.active ? root.bindingGold : "#A69E90"
                            font.pixelSize: 10
                        }
                    }
                }
            }

            Label {
                text: "YAPP OVERHANG"
                color: "#9E9789"
                font.pixelSize: 10
                font.letterSpacing: 1.2
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: ["Full Yapp", "Half Yapp", "No Yapp"]
                    delegate: Button {
                        id: yappBtn
                        required property string modelData
                        readonly property bool active: config.bibleYapp === modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        focusPolicy: Qt.NoFocus
                        onClicked: {
                            config.setBibleYapp(modelData)
                            audio.playLeatherCreak()
                        }
                        background: Rectangle {
                            radius: 6
                            color: yappBtn.active ? "#302B1F" : "#242521"
                            border.color: yappBtn.active ? root.bindingGold : "#3B3A35"
                            border.width: 1
                        }
                        contentItem: Label {
                            text: yappBtn.modelData
                            color: yappBtn.active ? root.bindingGold : "#DDD6C7"
                            font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            Label {
                text: "SATIN RIBBON MARKERS"
                color: "#9E9789"
                font.pixelSize: 10
                font.letterSpacing: 1.2
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: bible.ribbons
                    delegate: RowLayout {
                        id: ribRow
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 10
                            Layout.preferredHeight: 18
                            radius: 2
                            color: (ribRow.index < root.bindingRibbonColors.length)
                                   ? root.bindingRibbonColors[ribRow.index]
                                   : (ribRow.modelData.color || "#8C2228")
                        }
                        Label {
                            Layout.fillWidth: true
                            text: "Ribbon " + (ribRow.index + 1) + " \u00B7 " + (ribRow.modelData.reference || "")
                            color: "#EAE4D7"
                            font.pixelSize: 12
                        }
                        Button {
                            Layout.preferredHeight: 26
                            text: "Jump"
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                audio.playRibbonSlide()
                                root.triggerPageTurn(true)
                                bible.jumpToRibbon(ribRow.index)
                                bindingPopup.close()
                            }
                        }
                        Button {
                            Layout.preferredHeight: 26
                            text: "Pin Here"
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                audio.playRibbonSlide()
                                bible.setRibbonToCurrent(ribRow.index)
                                backend.showStatus("Pinned Ribbon " + (ribRow.index + 1) + " to "
                                                   + bible.currentBookName + " " + bible.currentChapter)
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // POPUP 3: VERSE HIGHLIGHT & MARGIN NOTE INSPECTOR
    // =========================================================================
    Popup {
        id: versePopup
        anchors.centerIn: Overlay.overlay
        width: Math.min(root.width - 48, 440)
        modal: true
        focus: true
        padding: 18

        background: Rectangle {
            radius: 12
            color: root.heirloom ? "#1C1D1A" : (root.themeMap.surface || "#EFECE5")
            border.color: root.chromeBorder
            border.width: 1
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: bible.currentBookName + " " + bible.currentChapter + ":" + root.selectedVerseNumber
                    color: root.chromeAccent
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Item { Layout.fillWidth: true }
                ToolButton {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    text: "\u2715"
                    focusPolicy: Qt.NoFocus
                    onClicked: versePopup.close()
                }
            }

            Label {
                Layout.fillWidth: true
                text: root.selectedVerseText
                color: root.chromeInkMuted
                font.family: backend.readingFontFamily
                font.pixelSize: 12
                font.italic: true
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            // 4 Archival Highlight Swatches + Clear
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Label {
                    text: "Highlight:"
                    color: root.chromeInkMuted
                    font.pixelSize: 11
                }

                Repeater {
                    model: root.highlightSwatches
                    delegate: Rectangle {
                        id: hlSw
                        required property var modelData
                        readonly property bool active: root.verseHighlightColor(root.selectedVerseNumber) === modelData.color
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: modelData.color
                        border.color: active ? root.chromeInk : "#44000000"
                        border.width: active ? 2 : 1

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bible.setVerseHighlight(bible.currentBookNumber,
                                                               bible.currentChapter,
                                                               root.selectedVerseNumber,
                                                               hlSw.modelData.color)
                        }
                        ToolTip.visible: false
                    }
                }

                Button {
                    Layout.preferredHeight: 26
                    text: "Clear"
                    flat: true
                    focusPolicy: Qt.NoFocus
                    onClicked: bible.setVerseHighlight(bible.currentBookNumber,
                                                       bible.currentChapter,
                                                       root.selectedVerseNumber,
                                                       "")
                }
            }

            Label {
                text: "Margin Note:"
                color: root.chromeInkMuted
                font.pixelSize: 11
            }

            ScrollView {
                Layout.fillWidth: true
                Layout.preferredHeight: 96
                TextArea {
                    id: verseNoteField
                    placeholderText: "Write a personal reflection or study note\u2026"
                    wrapMode: TextArea.Wrap
                    color: root.chromeInk
                    font.pixelSize: 13
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item { Layout.fillWidth: true }
                Button {
                    text: "Remove Note"
                    flat: true
                    focusPolicy: Qt.NoFocus
                    visible: root.verseNoteText(root.selectedVerseNumber).length > 0
                    onClicked: {
                        bible.setVerseNote(bible.currentBookNumber, bible.currentChapter, root.selectedVerseNumber, "")
                        verseNoteField.text = ""
                        versePopup.close()
                    }
                }
                Button {
                    text: "Save Note"
                    highlighted: true
                    focusPolicy: Qt.NoFocus
                    onClicked: {
                        bible.setVerseNote(bible.currentBookNumber, bible.currentChapter, root.selectedVerseNumber, verseNoteField.text.trim())
                        versePopup.close()
                    }
                }
            }
        }
    }
}
