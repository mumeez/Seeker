import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1280
    height: 820
    minimumWidth: 820
    minimumHeight: 560
    visible: true
    title: "Seeker"
    color: chromeBg

    // qmllint disable missing-property
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    // qmllint enable missing-property
    property bool zenMode: false
    property string lastWriterMode: "terminal"
    property string lastNonBibleMode: "terminal"

    readonly property int activeModeIndex: modeIndexFor(config.activeMode)
    readonly property bool inDesk3DMode: (activeModeIndex === 3 && config.bibleHeirloomMode)
                                         || (activeModeIndex === 2 && library.hasActiveBook && library.bookSpreadMode)

    readonly property bool chromeIsDark: activeModeIndex === 0
                                         ? true
                                         : (inDesk3DMode ? true : !!config.currentTheme.isDark)
    readonly property color chromeBg: activeModeIndex === 0
                                      ? (config.currentPhosphor.bg || "#120E08")
                                      : (inDesk3DMode ? "#151614" : (config.currentTheme.paper || "#F6F3EC"))
    readonly property color chromeSurface: activeModeIndex === 0
                                           ? (config.currentPhosphor.surface || "#1B150D")
                                           : (inDesk3DMode ? "#1E1F1C" : (config.currentTheme.surface || "#EFEAE0"))
    readonly property color chromePanel: activeModeIndex === 0
                                         ? (config.currentPhosphor.surface || "#231B11")
                                         : (inDesk3DMode ? "#272824" : (config.currentTheme.sidebar || "#E7E1D5"))
    readonly property color chromeBorder: activeModeIndex === 0
                                          ? (config.currentPhosphor.border || "#3A2B18")
                                          : (inDesk3DMode ? "#383732" : (config.currentTheme.border || "#D5CEC0"))
    readonly property color chromeInk: activeModeIndex === 0
                                       ? (config.currentPhosphor.ink || "#FFB000")
                                       : (inDesk3DMode ? "#EDE6D6" : (config.currentTheme.ink || "#1E1C1A"))
    readonly property color chromeInkMuted: activeModeIndex === 0
                                            ? (config.currentPhosphor.inkMuted || "#A67618")
                                            : (inDesk3DMode ? "#A09888" : (config.currentTheme.inkMuted || "#6B655B"))
    readonly property color chromeAccent: activeModeIndex === 0
                                          ? (config.currentPhosphor.ink || "#FFB000")
                                          : (inDesk3DMode ? "#C9A45C" : (config.currentTheme.accent || theme.accent))
    readonly property color chromeAccentFg: activeModeIndex === 0
                                            ? (config.currentPhosphor.bg || "#120E08")
                                            : (inDesk3DMode ? "#151614" : (config.currentTheme.accentForeground || theme.accentForeground))

    Material.theme: chromeIsDark ? Material.Dark : Material.Light
    Material.accent: chromeAccent
    Material.background: chromeBg
    Material.foreground: chromeInk

    // Flush the note and the settings on quit, so a changed theme, mode, or
    // typography survives the next launch.
    Component.onDestruction: {
        if (notes.dirty)
            notes.saveCurrent()
        config.save()
    }

    Component.onCompleted: {
        if (activeModeIndex === 0)
            terminalView.focusEditor();
        else if (activeModeIndex === 1)
            writerView.focusEditor();
    }

    function modeIndexFor(name) {
        if (name === "writer") return 1;
        if (name === "reader") return 2;
        if (name === "bible") return 3;
        return 0;
    }

    function modeLabel(name) {
        if (name === "writer") return qsTr("Writer");
        if (name === "reader") return qsTr("Reader");
        if (name === "bible") return qsTr("Bible");
        return qsTr("Terminal");
    }

    // Only the workspaces the user kept enabled, in a flat list.
    function modeEntries() {
        const out = [];
        if (config.showTerminalTab) out.push({ key: "terminal", label: qsTr("Terminal"), keys: "Ctrl+1" });
        if (config.showWriterTab) out.push({ key: "writer", label: qsTr("Writer"), keys: "Ctrl+2" });
        if (config.showReaderTab) out.push({ key: "reader", label: qsTr("Reader"), keys: "Ctrl+3" });
        if (config.showBibleTab) out.push({ key: "bible", label: qsTr("Bible"), keys: "Ctrl+4" });
        return out;
    }

    function switchToMode(modeName) {
        if (modeName === "terminal" || modeName === "writer")
            lastWriterMode = modeName;
        if (modeName !== "bible")
            lastNonBibleMode = modeName;
        config.setActiveMode(modeName);
        if (modeName === "terminal")
            terminalView.focusEditor();
        else if (modeName === "writer")
            writerView.focusEditor();
    }

    function toggleActiveSidebar() {
        if (activeModeIndex === 0) terminalView.toggleSidebar();
        else if (activeModeIndex === 1) writerView.toggleSidebar();
        else if (activeModeIndex === 2) readerView.toggleSidebar();
        else if (activeModeIndex === 3) bibleView.toggleSidebar();
    }

    function activeSidebarOpen() {
        if (activeModeIndex === 0) return terminalView.sidebarOpen;
        if (activeModeIndex === 1) return writerView.sidebarOpen;
        if (activeModeIndex === 2) return readerView.sidebarOpen;
        return bibleView.sidebarOpen;
    }

    function toggleActivePreview() {
        if (activeModeIndex === 0) {
            terminalView.togglePreview();
        } else if (activeModeIndex === 1) {
            writerView.togglePreview();
        } else {
            switchToMode(lastWriterMode);
            if (lastWriterMode === "terminal") terminalView.togglePreview();
            else writerView.togglePreview();
        }
    }

    function toggleContextual3DOrCrt() {
        if (activeModeIndex === 2) {
            readerView.toggleSpreadMode();
        } else if (activeModeIndex === 3) {
            bibleView.toggleHeirloom();
        } else if (activeModeIndex === 0) {
            config.setCrtEnabled(!config.crtEnabled);
            backend.showStatus(config.crtEnabled ? qsTr("CRT shader enabled") : qsTr("CRT shader disabled"));
        } else {
            switchToMode("reader");
            readerView.toggleSpreadMode();
        }
    }

    function ensureWriterAndNewNote() {
        if (activeModeIndex !== 0 && activeModeIndex !== 1)
            switchToMode(lastWriterMode);
        notes.newNote();
        if (activeModeIndex === 0) terminalView.focusEditor();
        else writerView.focusEditor();
    }

    // =========================================================================
    // GLOBAL KEYBOARD SHORTCUTS (never steal bare typing keys)
    // =========================================================================
    Shortcut {
        sequence: "Ctrl+P"
        onActivated: commandPalette.opened ? commandPalette.close() : commandPalette.open()
    }
    Shortcut { sequence: "Ctrl+1"; onActivated: win.switchToMode("terminal") }
    Shortcut { sequence: "Ctrl+2"; onActivated: win.switchToMode("writer") }
    Shortcut { sequence: "Ctrl+3"; onActivated: win.switchToMode("reader") }
    Shortcut { sequence: "Ctrl+4"; onActivated: win.switchToMode("bible") }
    Shortcut {
        sequence: "Ctrl+E"
        onActivated: {
            if (win.activeModeIndex === 2)
                win.switchToMode(win.lastWriterMode);
            else
                win.switchToMode("reader");
        }
    }
    Shortcut {
        sequence: "Ctrl+Shift+B"
        onActivated: {
            if (win.activeModeIndex === 3)
                win.switchToMode(win.lastNonBibleMode);
            else
                win.switchToMode("bible");
        }
    }
    Shortcut {
        sequence: "Ctrl+Shift+T"
        onActivated: {
            if (win.activeModeIndex === 0)
                win.switchToMode("writer");
            else
                win.switchToMode("terminal");
        }
    }
    Shortcut { sequence: "Ctrl+\\"; onActivated: win.toggleActiveSidebar() }
    Shortcut { sequence: "Ctrl+N"; onActivated: win.ensureWriterAndNewNote() }
    Shortcut { sequence: "Ctrl+S"; onActivated: notes.saveCurrent() }
    Shortcut { sequence: "Ctrl+Shift+S"; onActivated: backend.saveNoteAsDialog() }
    Shortcut { sequence: "Ctrl+O"; onActivated: backend.openNoteDialog() }
    Shortcut { sequence: "Ctrl+Shift+P"; onActivated: win.toggleActivePreview() }
    Shortcut {
        sequence: "Ctrl+B"
        enabled: win.activeModeIndex === 0 || win.activeModeIndex === 1
        onActivated: {
            if (win.activeModeIndex === 0) terminalView.applyBold();
            else if (win.activeModeIndex === 1) writerView.applyBold();
        }
    }
    Shortcut {
        sequence: "Ctrl+I"
        enabled: win.activeModeIndex === 0 || win.activeModeIndex === 1
        onActivated: {
            if (win.activeModeIndex === 0) terminalView.applyItalic();
            else if (win.activeModeIndex === 1) writerView.applyItalic();
        }
    }
    Shortcut {
        sequence: "Ctrl+K"
        enabled: win.activeModeIndex === 0 || win.activeModeIndex === 1
        onActivated: {
            if (win.activeModeIndex === 0) terminalView.insertLink();
            else if (win.activeModeIndex === 1) writerView.insertLink();
        }
    }
    Shortcut {
        sequence: "Ctrl+Return"
        enabled: win.activeModeIndex === 0 || win.activeModeIndex === 1
        onActivated: {
            if (win.activeModeIndex === 0) terminalView.toggleCheckbox();
            else if (win.activeModeIndex === 1) writerView.toggleCheckbox();
        }
    }
    Shortcut { sequence: "Ctrl+Shift+W"; onActivated: win.toggleContextual3DOrCrt() }
    Shortcut {
        sequence: "Ctrl+L"
        onActivated: {
            win.switchToMode("reader");
            readerView.goLibrary();
        }
    }
    Shortcut {
        sequence: "Ctrl+D"
        enabled: win.activeModeIndex === 2
        onActivated: readerView.toggleBookmark()
    }
    Shortcut {
        sequence: "Ctrl+,"
        onActivated: settingsDrawer.opened ? settingsDrawer.close() : settingsDrawer.open()
    }
    Shortcut { sequence: "Ctrl+Shift+,"; onActivated: backend.reloadConfig() }
    Shortcut {
        sequence: "Ctrl+Shift+Z"
        onActivated: win.zenMode = !win.zenMode
    }
    Shortcut {
        sequence: "F11"
        onActivated: win.zenMode = !win.zenMode
    }
    Shortcut {
        sequence: "F1"
        onActivated: helpPopup.opened ? helpPopup.close() : helpPopup.open()
    }
    Shortcut {
        sequence: "Ctrl+Shift+/"
        onActivated: helpPopup.opened ? helpPopup.close() : helpPopup.open()
    }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }

    // Auto-clear status toast after 2.6 seconds
    Timer {
        id: toastTimer
        interval: 2600
        repeat: false
        onTriggered: backend.clearStatus()
    }

    Connections {
        target: backend
        function onStatusMessageChanged() {
            if (backend.statusMessage.length > 0)
                toastTimer.restart();
            else
                toastTimer.stop();
        }
    }

    // =========================================================================
    // MAIN WORKSPACE SHELL
    // =========================================================================
    Item {
        id: shellRoot
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Quiet top chrome: the current workspace on the left opens a flat
            // mode list, three plain glyph controls sit on the right. No tab
            // bar, no pills, no filled rounded shapes.
            Item {
                id: topChrome
                objectName: "topChrome"
                Layout.fillWidth: true
                Layout.preferredHeight: win.zenMode ? 0 : 40
                visible: !win.zenMode

                Rectangle {
                    anchors.fill: parent
                    color: win.chromeBg
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: win.chromeBorder
                    opacity: 0.55
                }

                // Left: the current workspace; a click opens the flat mode list.
                Item {
                    id: modeButton
                    objectName: "modeButton"
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: modeButtonRow.width
                    height: 24

                    Row {
                        id: modeButtonRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7

                        Label {
                            text: win.modeLabel(config.activeMode)
                            color: modeHover.containsMouse || modeMenu.visible ? win.chromeInk : win.chromeInkMuted
                            font.family: backend.monoFontFamily
                            font.pixelSize: 11
                            font.letterSpacing: 1.8
                            font.capitalization: Font.AllUppercase
                        }

                        Label {
                            text: "\u25BE"
                            color: win.chromeInkMuted
                            font.pixelSize: 9
                        }
                    }

                    MouseArea {
                        id: modeHover
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modeMenu.visible ? modeMenu.close() : modeMenu.open()
                    }

                    Popup {
                        id: modeMenu
                        objectName: "modeMenu"
                        parent: modeButton
                        x: -8
                        y: modeButton.height + 10
                        width: 208
                        padding: 0
                        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

                        background: Rectangle {
                            color: win.chromeSurface
                            border.color: win.chromeBorder
                            border.width: 1
                            radius: 0
                        }

                        contentItem: Column {
                            spacing: 0

                            Repeater {
                                model: win.modeEntries()

                                delegate: Item {
                                    id: modeEntry
                                    required property var modelData
                                    width: modeMenu.width
                                    height: 34

                                    Rectangle {
                                        anchors.fill: parent
                                        color: modeEntryMouse.containsMouse ? win.chromePanel : "transparent"
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: 2
                                        color: win.chromeAccent
                                        visible: config.activeMode === modeEntry.modelData.key
                                    }

                                    Label {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modeEntry.modelData.label
                                        color: config.activeMode === modeEntry.modelData.key
                                               ? win.chromeInk : win.chromeInkMuted
                                        font.pixelSize: 12
                                        font.bold: config.activeMode === modeEntry.modelData.key
                                    }

                                    Label {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modeEntry.modelData.keys
                                        color: win.chromeInkMuted
                                        font.family: backend.monoFontFamily
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        id: modeEntryMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            win.switchToMode(modeEntry.modelData.key)
                                            modeMenu.close()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Right: sidebar, command palette, settings.
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 16

                    Item {
                        id: sidebarBtn
                        objectName: "sidebarToggleButton"
                        width: 22
                        height: 24

                        Label {
                            anchors.centerIn: parent
                            text: "\u2630"
                            color: win.activeSidebarOpen() ? win.chromeAccent
                                                           : (sidebarHover.containsMouse ? win.chromeInk : win.chromeInkMuted)
                            font.pixelSize: 13
                        }

                        MouseArea {
                            id: sidebarHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.toggleActiveSidebar()
                        }

                        ToolTip.visible: sidebarHover.containsMouse
                        ToolTip.delay: 500
                        ToolTip.text: qsTr("Toggle Sidebar (Ctrl+\\)")
                    }

                    Item {
                        id: paletteBtn
                        objectName: "commandPaletteButton"
                        width: 22
                        height: 24

                        Label {
                            anchors.centerIn: parent
                            text: "\u2318"
                            color: paletteHover.containsMouse ? win.chromeInk : win.chromeInkMuted
                            font.pixelSize: 12
                        }

                        MouseArea {
                            id: paletteHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: commandPalette.open()
                        }

                        ToolTip.visible: paletteHover.containsMouse
                        ToolTip.delay: 500
                        ToolTip.text: qsTr("Command Palette (Ctrl+P)")
                    }

                    Item {
                        id: settingsBtn
                        objectName: "settingsButton"
                        width: 22
                        height: 24

                        Canvas {
                            id: settingsGearCanvas
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            property color iconColor: settingsDrawer.opened || settingsHover.containsMouse
                                                      ? win.chromeInk : win.chromeInkMuted
                            onIconColorChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.save();
                                ctx.translate(width * 0.5, height * 0.5);
                                ctx.strokeStyle = iconColor.toString();
                                ctx.fillStyle = iconColor.toString();
                                ctx.lineWidth = 1.45;
                                for (let i = 0; i < 8; ++i) {
                                    ctx.save();
                                    ctx.rotate(i * Math.PI / 4.0);
                                    ctx.fillRect(-1.1, -6.6, 2.2, 2.3);
                                    ctx.restore();
                                }
                                ctx.beginPath();
                                ctx.arc(0, 0, 4.1, 0, Math.PI * 2);
                                ctx.stroke();
                                ctx.beginPath();
                                ctx.arc(0, 0, 1.5, 0, Math.PI * 2);
                                ctx.fill();
                                ctx.restore();
                            }
                        }

                        MouseArea {
                            id: settingsHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: settingsDrawer.open()
                        }

                        ToolTip.visible: settingsHover.containsMouse
                        ToolTip.delay: 500
                        ToolTip.text: qsTr("Settings (Ctrl+,)")
                    }
                }
            }

            // Primary mode StackLayout — bound cleanly to activeModeIndex
            StackLayout {
                id: modeStack
                objectName: "modeStack"
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: win.activeModeIndex

                TerminalWriterView {
                    id: terminalView
                    objectName: "terminalView"
                }

                EInkWriterView {
                    id: writerView
                    objectName: "writerView"
                }

                ReaderView {
                    id: readerView
                    objectName: "readerView"
                }

                BibleView {
                    id: bibleView
                    objectName: "bibleView"
                }
            }
        }

        // Subtle floating Zen Mode exit chip (only visible in Zen Mode on hover)
        Rectangle {
            visible: win.zenMode
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 10
            width: zenExitLabel.implicitWidth + 18
            height: 24
            radius: 0
            color: win.chromeSurface
            border.color: win.chromeBorder
            border.width: 1
            opacity: zenExitMouse.containsMouse ? 0.95 : 0.22

            Behavior on opacity { NumberAnimation { duration: 160 } }

            Label {
                id: zenExitLabel
                anchors.centerIn: parent
                text: qsTr("Exit Zen (F11)")
                color: win.chromeInkMuted
                font.pixelSize: 11
            }

            MouseArea {
                id: zenExitMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: win.zenMode = false
            }
        }

        // Quiet bottom-right toast banner for backend.statusMessage
        Rectangle {
            id: statusToast
            objectName: "statusToast"
            visible: backend.statusMessage.length > 0
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 18
            anchors.bottomMargin: 18
            width: Math.min(420, toastLabel.implicitWidth + 28)
            height: 34
            radius: 0
            color: win.chromeSurface
            border.color: win.chromeBorder
            border.width: 1
            z: 20

            Label {
                id: toastLabel
                anchors.centerIn: parent
                width: parent.width - 20
                text: backend.statusMessage
                color: win.chromeInk
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
        }
    }

    // =========================================================================
    // COMMAND PALETTE (Ctrl+P)
    // =========================================================================
    CommandPalette {
        id: commandPalette
        surfaceColor: win.chromeSurface
        panelColor: win.chromePanel
        borderColor: win.chromeBorder
        inkColor: win.chromeInk
        inkMutedColor: win.chromeInkMuted
        accentColor: win.chromeAccent
        accentForegroundColor: win.chromeAccentFg
        zenMode: win.zenMode
        rightToLeft: win.rightToLeft

        onSwitchModeRequested: function (modeName) { win.switchToMode(modeName); }
        onToggleSidebarRequested: win.toggleActiveSidebar()
        onTogglePreviewRequested: win.toggleActivePreview()
        onToggleZenRequested: win.zenMode = !win.zenMode
        onToggleSpreadRequested: {
            win.switchToMode("reader");
            readerView.toggleSpreadMode();
        }
        onOpenSettingsRequested: settingsDrawer.open()
        onToggleShortcutsRequested: helpPopup.opened ? helpPopup.close() : helpPopup.open()
        onNewNoteRequested: win.ensureWriterAndNewNote()
        onOpenNoteFileRequested: function (path) {
            notes.openNote(path);
            if (win.activeModeIndex !== 0 && win.activeModeIndex !== 1)
                win.switchToMode(win.lastWriterMode);
        }
        onOpenBookRequested: function (bookId) {
            library.openBook(bookId);
            win.switchToMode("reader");
        }
    }

    // =========================================================================
    // SETTINGS DRAWER (Ctrl+,)
    // =========================================================================
    SettingsDrawer {
        id: settingsDrawer
        surfaceColor: win.chromeSurface
        panelColor: win.chromePanel
        borderColor: win.chromeBorder
        inkColor: win.chromeInk
        inkMutedColor: win.chromeInkMuted
        accentColor: win.chromeAccent
        accentForegroundColor: win.chromeAccentFg
        zenMode: win.zenMode
        rightToLeft: win.rightToLeft
        onClosed: config.save()

        onZenModeToggled: function (enabled) { win.zenMode = enabled; }
        onActiveModeSelected: function (modeName) { win.switchToMode(modeName); }
    }

    // =========================================================================
    // KEYBOARD SHORTCUTS OVERLAY (F1 / Ctrl+?)
    // =========================================================================
    Popup {
        id: helpPopup
        objectName: "help"
        anchors.centerIn: Overlay.overlay
        width: Math.min(640, win.width - 48)
        modal: true
        focus: true
        padding: 24
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color: win.chromeSurface
            border.color: win.chromeBorder
            border.width: 1
            radius: 0
        }

        Overlay.modal: Rectangle {
            color: Qt.rgba(0, 0, 0, 0.45)
        }

        contentItem: ColumnLayout {
            spacing: 14
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true

            RowLayout {
                Layout.fillWidth: true

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Keyboard Shortcuts")
                    color: win.chromeInk
                    font.pixelSize: 17
                    font.bold: true
                }

                Label {
                    text: "ESC"
                    color: win.chromeInkMuted
                    font.family: backend.monoFontFamily
                    font.pixelSize: 11
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: win.chromeBorder
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 24
                rowSpacing: 8

                Repeater {
                    model: [
                        { keys: "Ctrl+P", action: qsTr("Open Command Palette") },
                        { keys: "Ctrl+1 / 2 / 3 / 4", action: qsTr("Switch Workspace Mode") },
                        { keys: "Ctrl+E", action: qsTr("Toggle Writer & Reader") },
                        { keys: "Ctrl+Shift+B", action: qsTr("Toggle Study Bible") },
                        { keys: "Ctrl+Shift+T", action: qsTr("Toggle Terminal & E-Ink") },
                        { keys: "Ctrl+\\", action: qsTr("Toggle Sidebar") },
                        { keys: "Ctrl+N / O / S", action: qsTr("New, Open, or Save Note") },
                        { keys: "Ctrl+Shift+P", action: qsTr("Toggle Markdown Preview") },
                        { keys: "Ctrl+B / I / K", action: qsTr("Bold, Italic, or Link") },
                        { keys: "Ctrl+Return", action: qsTr("Toggle Markdown Checkbox") },
                        { keys: "Ctrl+Shift+W", action: qsTr("Toggle 3D Book / Heirloom / CRT") },
                        { keys: "Ctrl+L / D", action: qsTr("E-Reader Library / Bookmark") },
                        { keys: "Ctrl+,", action: qsTr("Open Settings") },
                        { keys: "Ctrl+Shift+,", action: qsTr("Reload Config") },
                        { keys: "F11 / Ctrl+Shift+Z", action: qsTr("Toggle Zen Mode") },
                        { keys: "F1 / Ctrl+Q", action: qsTr("Shortcuts / Quit") }
                    ]

                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 10

                        Label {
                            Layout.preferredWidth: 126
                            text: modelData.keys
                            color: win.chromeAccent
                            font.family: backend.monoFontFamily
                            font.pixelSize: 11
                            font.bold: true
                        }

                        Label {
                            Layout.fillWidth: true
                            text: modelData.action
                            color: win.chromeInk
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
