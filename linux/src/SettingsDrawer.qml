import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Popup {
    id: drawer
    objectName: "settingsDrawer"

    property color surfaceColor: "#1B1C19"
    property color panelColor: "#242521"
    property color borderColor: "#3A3B36"
    property color inkColor: "#EAE6DD"
    property color inkMutedColor: "#9A958A"
    property color accentColor: "#D4A351"
    property color accentForegroundColor: "#141412"
    property bool zenMode: false
    property bool rightToLeft: false

    signal zenModeToggled(bool enabled)
    signal activeModeSelected(string modeName)

    x: parent ? (rightToLeft ? 0 : parent.width - width) : 0
    y: 0
    width: parent ? Math.min(470, Math.max(340, parent.width - 40)) : 450
    height: parent ? parent.height : 760
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 110; easing.type: Easing.InCubic }
    }

    property int currentTab: 0

    function enabledTabCount() {
        return (config.showTerminalTab ? 1 : 0)
             + (config.showWriterTab ? 1 : 0)
             + (config.showReaderTab ? 1 : 0)
             + (config.showBibleTab ? 1 : 0);
    }

    function firstEnabledMode() {
        if (config.showTerminalTab) return "terminal";
        if (config.showWriterTab) return "writer";
        if (config.showReaderTab) return "reader";
        if (config.showBibleTab) return "bible";
        return "terminal";
    }

    function toggleModeVisibility(modeKey, currentValue) {
        if (currentValue && enabledTabCount() <= 1) {
            backend.showStatus(qsTr("At least one mode must stay enabled"));
            return;
        }
        const nextValue = !currentValue;
        if (modeKey === "terminal") config.setShowTerminalTab(nextValue);
        else if (modeKey === "writer") config.setShowWriterTab(nextValue);
        else if (modeKey === "reader") config.setShowReaderTab(nextValue);
        else if (modeKey === "bible") config.setShowBibleTab(nextValue);

        if (!nextValue && config.activeMode === modeKey)
            drawer.activeModeSelected(firstEnabledMode());
    }

    component SectionHeading: Label {
        Layout.fillWidth: true
        Layout.topMargin: 10
        color: drawer.inkMutedColor
        font.pixelSize: 11
        font.bold: true
        font.letterSpacing: 0.8
    }

    component SettingToggle: Rectangle {
        id: toggleCard
        property string title: ""
        property string subtitle: ""
        property bool checked: false
        signal toggled(bool newValue)

        Layout.fillWidth: true
        Layout.preferredHeight: subtitle.length > 0 ? 54 : 44
        radius: 8
        color: drawer.panelColor
        border.color: drawer.borderColor
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Label {
                    Layout.fillWidth: true
                    text: toggleCard.title
                    color: drawer.inkColor
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }

                Label {
                    Layout.fillWidth: true
                    visible: toggleCard.subtitle.length > 0
                    text: toggleCard.subtitle
                    color: drawer.inkMutedColor
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            Switch {
                checked: toggleCard.checked
                Material.accent: drawer.accentColor
                onClicked: toggleCard.toggled(checked)
            }
        }
    }

    component SettingSlider: Rectangle {
        id: sliderCard
        property string title: ""
        property string valueText: ""
        property real from: 0.0
        property real to: 1.0
        property real value: 0.5
        property real stepSize: 0.0
        property bool enabledSlider: true
        signal valueEdited(real newValue)

        Layout.fillWidth: true
        Layout.preferredHeight: 62
        radius: 8
        color: drawer.panelColor
        border.color: drawer.borderColor
        border.width: 1
        opacity: enabledSlider ? 1.0 : 0.48

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 8
            anchors.bottomMargin: 6
            spacing: 2

            RowLayout {
                Layout.fillWidth: true

                Label {
                    Layout.fillWidth: true
                    text: sliderCard.title
                    color: drawer.inkColor
                    font.pixelSize: 12
                }

                Label {
                    text: sliderCard.valueText
                    color: drawer.accentColor
                    font.family: backend.monoFontFamily
                    font.pixelSize: 11
                }
            }

            Slider {
                Layout.fillWidth: true
                enabled: sliderCard.enabledSlider
                from: sliderCard.from
                to: sliderCard.to
                value: sliderCard.value
                stepSize: sliderCard.stepSize
                Material.accent: drawer.accentColor
                onMoved: sliderCard.valueEdited(value)
            }
        }
    }

    component PillChoice: Rectangle {
        id: pill
        property string text: ""
        property bool active: false
        signal clicked()

        Layout.fillWidth: true
        Layout.preferredHeight: 32
        radius: 6
        color: active ? drawer.accentColor : drawer.panelColor
        border.color: active ? drawer.accentColor : drawer.borderColor
        border.width: 1

        Label {
            anchors.centerIn: parent
            text: pill.text
            color: pill.active ? drawer.accentForegroundColor : drawer.inkColor
            font.pixelSize: 12
            font.bold: pill.active
            elide: Text.ElideRight
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.clicked()
        }
    }

    background: Rectangle {
        color: drawer.surfaceColor

        Rectangle {
            width: 1
            height: parent.height
            anchors.left: drawer.rightToLeft ? undefined : parent.left
            anchors.right: drawer.rightToLeft ? parent.right : undefined
            color: drawer.borderColor
        }
    }

    Overlay.modal: Rectangle {
        color: Qt.rgba(0, 0, 0, 0.35)
    }

    contentItem: ColumnLayout {
        spacing: 0
        LayoutMirroring.enabled: drawer.rightToLeft
        LayoutMirroring.childrenInherit: true

        // Drawer header
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 56
            color: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 12
                spacing: 10

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Settings")
                    color: drawer.inkColor
                    font.pixelSize: 16
                    font.bold: true
                }

                ToolButton {
                    text: "✕"
                    font.pixelSize: 14
                    focusPolicy: Qt.NoFocus
                    contentItem: Label {
                        text: "✕"
                        color: drawer.inkMutedColor
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: drawer.close()
                }
            }
        }

        // 5 tidy tabs bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            color: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.bottomMargin: 8
                spacing: 4

                Repeater {
                    model: [
                        qsTr("Workspace"),
                        qsTr("Terminal"),
                        qsTr("E-Ink"),
                        qsTr("Bible"),
                        qsTr("Audio")
                    ]

                    delegate: Rectangle {
                        id: tabBtn
                        required property string modelData
                        required property int index

                        readonly property bool isActive: drawer.currentTab === index
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 6
                        color: isActive ? drawer.accentColor : drawer.panelColor
                        border.color: isActive ? drawer.accentColor : drawer.borderColor
                        border.width: 1

                        Label {
                            anchors.centerIn: parent
                            text: tabBtn.modelData
                            color: tabBtn.isActive ? drawer.accentForegroundColor : drawer.inkColor
                            font.pixelSize: 11
                            font.bold: tabBtn.isActive
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: drawer.currentTab = tabBtn.index
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: drawer.borderColor
        }

        // Scrollable tab content
        Flickable {
            id: scrollArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: tabStack.implicitHeight + 32
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            StackLayout {
                id: tabStack
                x: 16
                y: 14
                width: scrollArea.width - 32
                currentIndex: drawer.currentTab

                // ============================================================
                // TAB 0: WORKSPACE
                // ============================================================
                ColumnLayout {
                    spacing: 8

                    SectionHeading { text: qsTr("VISIBLE MODES") }

                    SettingToggle {
                        title: qsTr("Show Terminal")
                        subtitle: qsTr("CRT phosphor Markdown writer")
                        checked: config.showTerminalTab
                        onToggled: drawer.toggleModeVisibility("terminal", config.showTerminalTab)
                    }
                    SettingToggle {
                        title: qsTr("Show E-Ink Writer")
                        subtitle: qsTr("Calm blank-page Markdown studio")
                        checked: config.showWriterTab
                        onToggled: drawer.toggleModeVisibility("writer", config.showWriterTab)
                    }
                    SettingToggle {
                        title: qsTr("Show E-Reader")
                        subtitle: qsTr("EPUB, PDF, TXT & Markdown library")
                        checked: config.showReaderTab
                        onToggled: drawer.toggleModeVisibility("reader", config.showReaderTab)
                    }
                    SettingToggle {
                        title: qsTr("Show Study Bible")
                        subtitle: qsTr("3D heirloom goatskin leather study Bible")
                        checked: config.showBibleTab
                        onToggled: drawer.toggleModeVisibility("bible", config.showBibleTab)
                    }

                    SectionHeading { text: qsTr("FOCUS & SAVING") }

                    SettingToggle {
                        title: qsTr("Zen Mode")
                        subtitle: qsTr("Hide navigation dock and corner controls (F11)")
                        checked: drawer.zenMode
                        onToggled: function (v) { drawer.zenModeToggled(v); }
                    }

                    SettingToggle {
                        title: qsTr("Auto-Save Notes")
                        subtitle: qsTr("Save Markdown changes automatically after typing")
                        checked: config.autoSave
                        onToggled: function (v) { config.setAutoSave(v); }
                    }

                    SectionHeading { text: qsTr("DEFAULT STARTUP MODE") }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        PillChoice {
                            text: qsTr("Terminal")
                            active: config.activeMode === "terminal"
                            onClicked: drawer.activeModeSelected("terminal")
                        }
                        PillChoice {
                            text: qsTr("Writer")
                            active: config.activeMode === "writer"
                            onClicked: drawer.activeModeSelected("writer")
                        }
                        PillChoice {
                            text: qsTr("Reader")
                            active: config.activeMode === "reader"
                            onClicked: drawer.activeModeSelected("reader")
                        }
                        PillChoice {
                            text: qsTr("Bible")
                            active: config.activeMode === "bible"
                            onClicked: drawer.activeModeSelected("bible")
                        }
                    }

                    Item { Layout.preferredHeight: 8 }
                }

                // ============================================================
                // TAB 1: TERMINAL & CRT
                // ============================================================
                ColumnLayout {
                    spacing: 8

                    SectionHeading { text: qsTr("PHOSPHOR PRESET") }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: config.terminalPhosphors()
                            delegate: Rectangle {
                                id: phosphorCard
                                required property var modelData
                                readonly property bool isActive: config.terminalPhosphor === modelData.id

                                Layout.fillWidth: true
                                Layout.preferredHeight: 74
                                radius: 8
                                color: modelData.bg
                                border.width: isActive ? 2 : 1
                                border.color: isActive ? modelData.ink : drawer.borderColor

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 4

                                    Label {
                                        text: "Aa_"
                                        color: phosphorCard.modelData.ink
                                        font.family: backend.monoFontFamily
                                        font.pixelSize: 17
                                        font.bold: true
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: phosphorCard.modelData.name
                                        color: phosphorCard.modelData.ink
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        config.setTerminalPhosphor(phosphorCard.modelData.id);
                                        audio.playKeyClick(0);
                                    }
                                }
                            }
                        }
                    }

                    SectionHeading { text: qsTr("CRT SHADER") }

                    SettingToggle {
                        title: qsTr("Enable CRT Shader")
                        subtitle: qsTr("Glass curvature, scanlines, phosphor bloom & flicker")
                        checked: config.crtEnabled
                        onToggled: function (v) { config.setCrtEnabled(v); }
                    }

                    SettingSlider {
                        title: qsTr("Curvature")
                        valueText: Math.round(config.crtCurvature * 100) + "%"
                        from: 0.0
                        to: 0.60
                        value: config.crtCurvature
                        enabledSlider: config.crtEnabled
                        onValueEdited: function (v) { config.setCrtCurvature(v); }
                    }

                    SettingSlider {
                        title: qsTr("Scanlines")
                        valueText: Math.round(config.crtScanlines * 100) + "%"
                        from: 0.0
                        to: 1.0
                        value: config.crtScanlines
                        enabledSlider: config.crtEnabled
                        onValueEdited: function (v) { config.setCrtScanlines(v); }
                    }

                    SettingSlider {
                        title: qsTr("Phosphor Glow")
                        valueText: Math.round(config.crtGlow * 100) + "%"
                        from: 0.0
                        to: 1.0
                        value: config.crtGlow
                        enabledSlider: config.crtEnabled
                        onValueEdited: function (v) { config.setCrtGlow(v); }
                    }

                    SettingSlider {
                        title: qsTr("Subtle Flicker")
                        valueText: Math.round(config.crtFlicker * 100) + "%"
                        from: 0.0
                        to: 0.40
                        value: config.crtFlicker
                        enabledSlider: config.crtEnabled
                        onValueEdited: function (v) { config.setCrtFlicker(v); }
                    }

                    SectionHeading { text: qsTr("KITTY LASER CURSOR TRAIL") }

                    SettingToggle {
                        title: qsTr("Laser Cursor Trail")
                        subtitle: qsTr("Spring-decay phosphor beam following cursor jumps")
                        checked: config.cursorTrailEnabled
                        onToggled: function (v) { config.setCursorTrailEnabled(v); }
                    }

                    SettingSlider {
                        title: qsTr("Trail Decay Speed")
                        valueText: Math.round(config.cursorTrailDecay * 1000) + " ms"
                        from: 0.05
                        to: 0.55
                        value: config.cursorTrailDecay
                        enabledSlider: config.cursorTrailEnabled
                        onValueEdited: function (v) { config.setCursorTrailDecay(v); }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 68
                        radius: 8
                        color: drawer.panelColor
                        border.color: drawer.borderColor
                        border.width: 1
                        opacity: config.cursorTrailEnabled ? 1.0 : 0.48

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            Label {
                                text: qsTr("Trail Accent Color")
                                color: drawer.inkColor
                                font.pixelSize: 12
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: [
                                        { label: qsTr("Auto"), value: "", swatch: config.currentPhosphor.ink },
                                        { label: "Amber", value: "#FFB000", swatch: "#FFB000" },
                                        { label: "P31", value: "#33FF66", swatch: "#33FF66" },
                                        { label: "Cyan", value: "#5CE1FF", swatch: "#5CE1FF" },
                                        { label: "Ruby", value: "#FF5C7A", swatch: "#FF5C7A" },
                                        { label: "White", value: "#F5F1E6", swatch: "#F5F1E6" }
                                    ]

                                    delegate: Rectangle {
                                        id: trailColorSwatch
                                        required property var modelData
                                        readonly property bool isActive: config.cursorTrailColor === modelData.value

                                        Layout.preferredWidth: modelData.value === "" ? 48 : 26
                                        Layout.preferredHeight: 26
                                        radius: 13
                                        color: modelData.swatch
                                        border.width: isActive ? 2 : 1
                                        border.color: isActive ? drawer.inkColor : drawer.borderColor

                                        Label {
                                            visible: trailColorSwatch.modelData.value === ""
                                            anchors.centerIn: parent
                                            text: trailColorSwatch.modelData.label
                                            color: "#111111"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: config.cursorTrailEnabled
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: config.setCursorTrailColor(trailColorSwatch.modelData.value)
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }
                            }
                        }
                    }

                    Item { Layout.preferredHeight: 8 }
                }

                // ============================================================
                // TAB 2: E-INK & TYPOGRAPHY
                // ============================================================
                ColumnLayout {
                    spacing: 8

                    SectionHeading { text: qsTr("E-INK PALETTES") }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: config.eInkThemes()
                            delegate: Rectangle {
                                id: themeCard
                                required property var modelData
                                readonly property bool isActive: config.theme === modelData.id

                                Layout.fillWidth: true
                                Layout.preferredHeight: 58
                                radius: 8
                                color: modelData.paper
                                border.width: isActive ? 2 : 1
                                border.color: isActive ? modelData.accent : modelData.border

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Label {
                                        text: "Aa"
                                        color: themeCard.modelData.ink
                                        font.pixelSize: 18
                                        font.bold: true
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Label {
                                            Layout.fillWidth: true
                                            text: themeCard.modelData.name
                                            color: themeCard.modelData.ink
                                            font.pixelSize: 12
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: themeCard.modelData.subtitle
                                            color: themeCard.modelData.inkMuted
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: config.setTheme(themeCard.modelData.id)
                                }
                            }
                        }
                    }

                    SectionHeading { text: qsTr("TYPOGRAPHY") }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 6
                        rowSpacing: 6

                        Repeater {
                            model: backend.availableFonts()
                            delegate: Rectangle {
                                id: fontBtn
                                required property var modelData
                                readonly property bool isActive: config.font === modelData.id

                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                radius: 6
                                color: isActive ? drawer.accentColor : drawer.panelColor
                                border.color: isActive ? drawer.accentColor : drawer.borderColor
                                border.width: 1

                                Label {
                                    anchors.centerIn: parent
                                    text: fontBtn.modelData.name
                                    font.family: fontBtn.modelData.family
                                    font.pixelSize: 13
                                    color: fontBtn.isActive ? drawer.accentForegroundColor : drawer.inkColor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: config.setFont(fontBtn.modelData.id)
                                }
                            }
                        }
                    }

                    SettingSlider {
                        title: qsTr("Font Size")
                        valueText: Math.round(config.fontSize) + " px"
                        from: 13
                        to: 30
                        stepSize: 1
                        value: config.fontSize
                        onValueEdited: function (v) { config.setFontSize(Math.round(v)); }
                    }

                    SettingSlider {
                        title: qsTr("Line Spacing")
                        valueText: config.lineSpacing.toFixed(2)
                        from: 1.2
                        to: 2.2
                        value: config.lineSpacing
                        onValueEdited: function (v) { config.setLineSpacing(v); }
                    }

                    SectionHeading { text: qsTr("READING WIDTH") }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        PillChoice {
                            text: qsTr("Narrow")
                            active: config.columnWidth <= 720
                            onClicked: config.setColumnWidth(680)
                        }
                        PillChoice {
                            text: qsTr("Med")
                            active: config.columnWidth > 720 && config.columnWidth <= 880
                            onClicked: config.setColumnWidth(820)
                        }
                        PillChoice {
                            text: qsTr("Wide")
                            active: config.columnWidth > 880 && config.columnWidth <= 1080
                            onClicked: config.setColumnWidth(960)
                        }
                        PillChoice {
                            text: qsTr("Full")
                            active: config.columnWidth > 1080
                            onClicked: config.setColumnWidth(1280)
                        }
                    }

                    SettingSlider {
                        title: qsTr("Column Width")
                        valueText: Math.round(config.columnWidth) + " px"
                        from: 600
                        to: 1300
                        stepSize: 10
                        value: config.columnWidth
                        onValueEdited: function (v) { config.setColumnWidth(Math.round(v)); }
                    }

                    SectionHeading { text: qsTr("PAPER SURFACE") }

                    SettingSlider {
                        title: qsTr("Frontlight Warmth")
                        valueText: Math.round(config.paperWarmth * 100) + "%"
                        from: 0.0
                        to: 1.0
                        value: config.paperWarmth
                        onValueEdited: function (v) { config.setPaperWarmth(v); }
                    }

                    SettingSlider {
                        title: qsTr("Matte Paper Grain")
                        valueText: Math.round(config.paperGrain * 100) + "%"
                        from: 0.0
                        to: 1.0
                        value: config.paperGrain
                        onValueEdited: function (v) { config.setPaperGrain(v); }
                    }

                    Item { Layout.preferredHeight: 8 }
                }

                // ============================================================
                // TAB 3: BIBLE & 3D HEIRLOOM
                // ============================================================
                ColumnLayout {
                    spacing: 8

                    SectionHeading { text: qsTr("PRIMARY TRANSLATION") }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: bible.translations
                            delegate: PillChoice {
                                required property var modelData
                                text: modelData.displayName || modelData.shortName || modelData.slug
                                active: config.bibleTranslation === modelData.slug
                                onClicked: config.setBibleTranslation(modelData.slug)
                            }
                        }
                    }

                    SectionHeading { text: qsTr("PARALLEL SPLIT TRANSLATION") }

                    SettingToggle {
                        title: qsTr("Parallel Split View")
                        subtitle: qsTr("Display a second translation side by side")
                        checked: config.bibleParallelSplit
                        onToggled: function (v) { config.setBibleParallelSplit(v); }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        opacity: config.bibleParallelSplit ? 1.0 : 0.55

                        Repeater {
                            model: bible.translations
                            delegate: PillChoice {
                                required property var modelData
                                text: modelData.displayName || modelData.shortName || modelData.slug
                                active: config.bibleSecondaryTranslation === modelData.slug
                                onClicked: config.setBibleSecondaryTranslation(modelData.slug)
                            }
                        }
                    }

                    SectionHeading { text: qsTr("GOATSKIN LEATHER BINDING") }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: bible.bindings
                            delegate: Rectangle {
                                id: bindingCard
                                required property var modelData
                                readonly property bool isActive: config.bibleBinding === modelData.name

                                Layout.fillWidth: true
                                Layout.preferredHeight: 48
                                radius: 8
                                color: modelData.leatherTop
                                border.width: isActive ? 2 : 1
                                border.color: isActive ? modelData.goldFoil : drawer.borderColor

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Rectangle {
                                        Layout.preferredWidth: 10
                                        Layout.preferredHeight: 10
                                        radius: 5
                                        color: bindingCard.modelData.goldFoil
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: bindingCard.modelData.name
                                        color: "#F5EFE0"
                                        font.pixelSize: 12
                                        font.bold: bindingCard.isActive
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        config.setBibleBinding(bindingCard.modelData.name);
                                        audio.playLeatherCreak();
                                    }
                                }
                            }
                        }
                    }

                    SectionHeading { text: qsTr("YAPP OVERHANG") }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "Full Yapp", label: qsTr("Full Yapp") },
                                { id: "Half Yapp", label: qsTr("Half Yapp") },
                                { id: "No Yapp", label: qsTr("No Yapp") }
                            ]
                            delegate: PillChoice {
                                required property var modelData
                                text: modelData.label
                                active: config.bibleYapp === modelData.id
                                onClicked: config.setBibleYapp(modelData.id)
                            }
                        }
                    }

                    SectionHeading { text: qsTr("BIBLE LAYOUT") }

                    SettingToggle {
                        title: qsTr("3D Heirloom Mode")
                        subtitle: qsTr("Goatskin cover, art-gilt edges & satin ribbons")
                        checked: config.bibleHeirloomMode
                        onToggled: function (v) { config.setBibleHeirloomMode(v); }
                    }

                    SettingToggle {
                        title: qsTr("Double Column")
                        subtitle: qsTr("Traditional two-column study Bible layout")
                        checked: config.bibleDoubleColumn
                        onToggled: function (v) { config.setBibleDoubleColumn(v); }
                    }

                    SettingToggle {
                        title: qsTr("Paragraph Mode")
                        subtitle: qsTr("Flow verses together as continuous paragraphs")
                        checked: config.bibleParagraphMode
                        onToggled: function (v) { config.setBibleParagraphMode(v); }
                    }

                    SectionHeading { text: qsTr("3D PBR TEXTURE ASSETS") }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 84
                        radius: 8
                        color: drawer.panelColor
                        border.color: drawer.borderColor
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: 8
                                    Layout.preferredHeight: 8
                                    radius: 4
                                    color: backend.blenderAssetsInstalled ? "#4CAF50" : drawer.accentColor
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: backend.blenderAssetsInstalled
                                          ? qsTr("Colab Cycles Blender assets active")
                                          : qsTr("Built-in procedural PBR textures active")
                                    color: drawer.inkColor
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                            }

                            Label {
                                Layout.fillWidth: true
                                text: qsTr("Optional baked textures path:")
                                color: drawer.inkMutedColor
                                font.pixelSize: 11
                            }

                            Label {
                                Layout.fillWidth: true
                                text: "~/.local/share/seeker/assets/blender/"
                                color: drawer.accentColor
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                            }
                        }
                    }

                    Item { Layout.preferredHeight: 8 }
                }

                // ============================================================
                // TAB 4: AUDIO & CONFIG
                // ============================================================
                ColumnLayout {
                    spacing: 8

                    SectionHeading { text: qsTr("PROCEDURAL AUDIO") }

                    SettingToggle {
                        title: qsTr("Sound Effects")
                        subtitle: qsTr("Mechanical key clicks, paper turns & leather creak")
                        checked: config.soundEnabled
                        onToggled: function (v) { config.setSoundEnabled(v); }
                    }

                    SettingSlider {
                        title: qsTr("Master Volume")
                        valueText: Math.round(config.soundVolume * 100) + "%"
                        from: 0.0
                        to: 1.0
                        value: config.soundVolume
                        enabledSlider: config.soundEnabled
                        onValueEdited: function (v) { config.setSoundVolume(v); }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        PillChoice {
                            text: qsTr("Test Key Click")
                            active: false
                            onClicked: audio.playKeyClick(0)
                        }
                        PillChoice {
                            text: qsTr("Test Page Turn")
                            active: false
                            onClicked: audio.playPageTurn()
                        }
                        PillChoice {
                            text: qsTr("Test Leather Creak")
                            active: false
                            onClicked: audio.playLeatherCreak()
                        }
                    }

                    SectionHeading { text: qsTr("LINKED E-BOOK FOLDER") }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 88
                        radius: 8
                        color: drawer.panelColor
                        border.color: drawer.borderColor
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            Label {
                                Layout.fillWidth: true
                                text: config.linkedBooksFolder.length > 0
                                      ? config.linkedBooksFolder
                                      : qsTr("No linked folder configured")
                                color: config.linkedBooksFolder.length > 0 ? drawer.inkColor : drawer.inkMutedColor
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                PillChoice {
                                    text: qsTr("Link E-Book Folder")
                                    active: true
                                    onClicked: backend.linkBookFolderDialog()
                                }

                                PillChoice {
                                    visible: config.linkedBooksFolder.length > 0
                                    text: qsTr("Unlink")
                                    active: false
                                    onClicked: config.setLinkedBooksFolder("")
                                }
                            }
                        }
                    }

                    SectionHeading { text: qsTr("GHOSTTY-STYLE CONFIG") }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 98
                        radius: 8
                        color: drawer.panelColor
                        border.color: drawer.borderColor
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            Label {
                                Layout.fillWidth: true
                                text: config.configPath
                                color: drawer.inkMutedColor
                                font.family: backend.monoFontFamily
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                PillChoice {
                                    text: qsTr("Reload ~/.config/seeker/config")
                                    active: true
                                    onClicked: backend.reloadConfig()
                                }
                            }
                        }
                    }

                    Item { Layout.preferredHeight: 8 }
                }
            }
        }
    }
}
