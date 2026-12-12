import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Popup {
    id: root
    objectName: "commandPalette"

    property color surfaceColor: "#1B1C19"
    property color panelColor: "#242521"
    property color borderColor: "#3A3B36"
    property color inkColor: "#EAE6DD"
    property color inkMutedColor: "#9A958A"
    property color accentColor: "#D4A351"
    property color accentForegroundColor: "#141412"
    property bool zenMode: false
    property bool rightToLeft: false

    signal switchModeRequested(string modeName)
    signal toggleSidebarRequested()
    signal togglePreviewRequested()
    signal toggleZenRequested()
    signal toggleSpreadRequested()
    signal openSettingsRequested()
    signal toggleShortcutsRequested()
    signal newNoteRequested()
    signal openNoteFileRequested(string path)
    signal openBookRequested(string bookId)

    x: parent ? Math.round((parent.width - width) / 2) : 0
    y: parent ? Math.min(84, Math.max(24, Math.round(parent.height * 0.11))) : 48
    width: parent ? Math.min(620, Math.max(360, parent.width - 48)) : 560
    height: parent ? Math.min(510, Math.max(280, parent.height - 120)) : 460
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property var filteredItems: []
    property int selectedIndex: 0

    function fuzzyScore(query, haystack) {
        if (!query || query.length === 0)
            return 1;
        const q = query.toLowerCase().trim();
        const h = haystack.toLowerCase();
        if (q.length === 0)
            return 1;

        const exactIdx = h.indexOf(q);
        if (exactIdx === 0)
            return 1000 - h.length;
        if (exactIdx > 0) {
            const prev = h.charAt(exactIdx - 1);
            const wordBonus = (prev === " " || prev === ":" || prev === "-" || prev === "/") ? 160 : 0;
            return 600 + wordBonus - exactIdx;
        }

        let qi = 0;
        let score = 0;
        let consecutive = 0;
        for (let hi = 0; hi < h.length && qi < q.length; ++hi) {
            if (h.charAt(hi) === q.charAt(qi)) {
                score += 14 + consecutive * 8;
                if (hi === 0 || h.charAt(hi - 1) === " " || h.charAt(hi - 1) === ":")
                    score += 18;
                consecutive += 1;
                qi += 1;
            } else {
                consecutive = 0;
            }
        }
        return qi === q.length ? Math.max(1, score - Math.floor(h.length / 4)) : 0;
    }

    function buildAllItems() {
        const items = [];

        items.push({
            id: "mode:terminal",
            category: qsTr("Mode"),
            title: qsTr("Terminal Markdown"),
            subtitle: qsTr("Switch to CRT phosphor Markdown terminal"),
            shortcut: "Ctrl+1",
            keywords: "terminal crt phosphor markdown mode"
        });
        items.push({
            id: "mode:writer",
            category: qsTr("Mode"),
            title: qsTr("E-Ink Writer"),
            subtitle: qsTr("Switch to blank-page e-ink Markdown writer"),
            shortcut: "Ctrl+2",
            keywords: "writer eink paper notes mode"
        });
        items.push({
            id: "mode:reader",
            category: qsTr("Mode"),
            title: qsTr("E-Reader Library"),
            subtitle: qsTr("Switch to EPUB, PDF & text e-reader"),
            shortcut: "Ctrl+3",
            keywords: "reader epub pdf library books mode"
        });
        items.push({
            id: "mode:bible",
            category: qsTr("Mode"),
            title: qsTr("3D Heirloom Bible"),
            subtitle: qsTr("Switch to goatskin heirloom study Bible"),
            shortcut: "Ctrl+4",
            keywords: "bible scripture heirloom study mode"
        });

        items.push({
            id: "toggle:crt",
            category: qsTr("Effects"),
            title: qsTr("Toggle CRT Shader"),
            subtitle: config.crtEnabled ? qsTr("Currently on") : qsTr("Currently off"),
            shortcut: "",
            keywords: "crt shader curvature scanlines glow flicker"
        });
        items.push({
            id: "toggle:cursorTrail",
            category: qsTr("Effects"),
            title: qsTr("Toggle Kitty Laser Cursor Trail"),
            subtitle: config.cursorTrailEnabled ? qsTr("Currently on") : qsTr("Currently off"),
            shortcut: "",
            keywords: "kitty laser cursor trail beam phosphor"
        });
        items.push({
            id: "toggle:sound",
            category: qsTr("Audio"),
            title: qsTr("Toggle Sound Effects"),
            subtitle: config.soundEnabled ? qsTr("Currently on") : qsTr("Currently off"),
            shortcut: "",
            keywords: "sound audio click mechanical page turn mute"
        });
        items.push({
            id: "toggle:sidebar",
            category: qsTr("View"),
            title: qsTr("Toggle Sidebar"),
            subtitle: qsTr("Show or hide the active workspace sidebar"),
            shortcut: "Ctrl+\\",
            keywords: "sidebar panel outline notes toc"
        });
        items.push({
            id: "toggle:preview",
            category: qsTr("View"),
            title: qsTr("Toggle Markdown Preview"),
            subtitle: qsTr("Show or hide live rendered Markdown"),
            shortcut: "Ctrl+Shift+P",
            keywords: "markdown preview render split"
        });
        items.push({
            id: "toggle:zen",
            category: qsTr("View"),
            title: qsTr("Toggle Zen Mode"),
            subtitle: root.zenMode ? qsTr("Exit distraction-free view") : qsTr("Hide navigation chrome"),
            shortcut: "F11",
            keywords: "zen focus fullscreen distraction free chrome"
        });
        items.push({
            id: "toggle:heirloom",
            category: qsTr("Bible"),
            title: qsTr("Toggle 3D Heirloom Bible / E-Ink"),
            subtitle: config.bibleHeirloomMode ? qsTr("Heirloom 3D active") : qsTr("E-Ink reading active"),
            shortcut: "",
            keywords: "bible heirloom 3d leather eink"
        });
        items.push({
            id: "toggle:parallel",
            category: qsTr("Bible"),
            title: qsTr("Toggle Bible Parallel Split"),
            subtitle: config.bibleParallelSplit ? qsTr("Parallel view on") : qsTr("Single translation"),
            shortcut: "",
            keywords: "bible parallel split compare translation"
        });
        items.push({
            id: "toggle:spread",
            category: qsTr("Reader"),
            title: qsTr("Toggle 3D Book Spread"),
            subtitle: library.bookSpreadMode ? qsTr("3D spread active") : qsTr("Flat e-ink view"),
            shortcut: "Ctrl+Shift+W",
            keywords: "book spread 3d physical reader pages"
        });

        items.push({
            id: "action:newNote",
            category: qsTr("Workspace"),
            title: qsTr("New Note"),
            subtitle: qsTr("Create a fresh Markdown note"),
            shortcut: "Ctrl+N",
            keywords: "new note create markdown file"
        });
        items.push({
            id: "action:saveNote",
            category: qsTr("Workspace"),
            title: qsTr("Save Note"),
            subtitle: qsTr("Write the current note to disk"),
            shortcut: "Ctrl+S",
            keywords: "save note write file"
        });
        items.push({
            id: "action:saveNoteAs",
            category: qsTr("Workspace"),
            title: qsTr("Save Note As..."),
            subtitle: qsTr("Save the current note to a new file"),
            shortcut: "Ctrl+Shift+S",
            keywords: "save note as export file"
        });
        items.push({
            id: "action:openNote",
            category: qsTr("Workspace"),
            title: qsTr("Open Note..."),
            subtitle: qsTr("Choose a Markdown or text file"),
            shortcut: "Ctrl+O",
            keywords: "open note file dialog markdown"
        });
        items.push({
            id: "action:importBook",
            category: qsTr("Workspace"),
            title: qsTr("Import E-Book..."),
            subtitle: qsTr("Import EPUB, PDF, TXT, or Markdown into library"),
            shortcut: "",
            keywords: "import ebook epub pdf book library"
        });
        items.push({
            id: "action:settings",
            category: qsTr("Workspace"),
            title: qsTr("Open Settings"),
            subtitle: qsTr("Customize workspace, CRT, e-ink, Bible & audio"),
            shortcut: "Ctrl+,",
            keywords: "settings preferences options config drawer"
        });
        items.push({
            id: "action:shortcuts",
            category: qsTr("Workspace"),
            title: qsTr("Keyboard Shortcuts"),
            subtitle: qsTr("Show or hide keyboard shortcuts reference"),
            shortcut: "F1",
            keywords: "shortcuts help keys keybindings"
        });
        items.push({
            id: "action:reloadConfig",
            category: qsTr("Workspace"),
            title: qsTr("Reload ~/.config/seeker/config"),
            subtitle: qsTr("Hot-reload Ghostty-style Seeker config"),
            shortcut: "Ctrl+Shift+,",
            keywords: "reload config ghostty seeker file"
        });

        const phosphors = config.terminalPhosphors();
        for (let p = 0; p < phosphors.length; ++p) {
            const ph = phosphors[p];
            items.push({
                id: "phosphor:" + ph.id,
                category: qsTr("Phosphor"),
                title: qsTr("Phosphor: %1").arg(ph.name),
                subtitle: config.terminalPhosphor === ph.id ? qsTr("Active preset") : qsTr("Switch CRT terminal phosphor"),
                shortcut: "",
                swatch: ph.ink,
                payload: ph.id,
                keywords: "phosphor terminal amber green white crt " + ph.name
            });
        }

        const translations = bible.translations;
        for (let t = 0; t < translations.length; ++t) {
            const trItem = translations[t];
            const label = trItem.displayName || trItem.shortName || trItem.slug;
            items.push({
                id: "bible:" + trItem.slug,
                category: qsTr("Bible"),
                title: qsTr("Bible: %1").arg(label),
                subtitle: trItem.fullName || trItem.description || "",
                shortcut: "",
                payload: trItem.slug,
                keywords: "bible translation kjv bsb fbv " + label + " " + (trItem.slug || "")
            });
        }

        const themes = config.eInkThemes();
        for (let e = 0; e < themes.length; ++e) {
            const th = themes[e];
            items.push({
                id: "theme:" + th.id,
                category: qsTr("E-Ink Theme"),
                title: qsTr("E-Ink Theme: %1").arg(th.name),
                subtitle: th.subtitle || "",
                shortcut: "",
                swatch: th.paper,
                payload: th.id,
                keywords: "eink theme paper dark light " + th.name + " " + (th.subtitle || "")
            });
        }

        const bindings = bible.bindings;
        for (let b = 0; b < bindings.length; ++b) {
            const bd = bindings[b];
            items.push({
                id: "binding:" + bd.name,
                category: qsTr("Leather Binding"),
                title: qsTr("Leather Binding: %1").arg(bd.name),
                subtitle: config.bibleBinding === bd.name ? qsTr("Active binding") : qsTr("Apply goatskin leather cover"),
                shortcut: "",
                swatch: bd.leatherTop,
                payload: bd.name,
                keywords: "leather binding goatskin heirloom bible " + bd.name
            });
        }

        const noteList = notes.notes;
        for (let n = 0; n < noteList.length; ++n) {
            const note = noteList[n];
            items.push({
                id: "note:" + note.path,
                category: qsTr("Note"),
                title: note.title || note.name || qsTr("Untitled Note"),
                subtitle: note.preview || note.name || "",
                shortcut: "",
                payload: note.path,
                keywords: "note markdown open " + (note.title || "") + " " + (note.name || "")
            });
        }

        const bookList = library.books;
        for (let k = 0; k < bookList.length; ++k) {
            const book = bookList[k];
            const authorPart = book.author ? (book.author + " · ") : "";
            items.push({
                id: "book:" + book.id,
                category: qsTr("Book"),
                title: book.title || qsTr("Untitled Book"),
                subtitle: authorPart + (book.format || "").toUpperCase(),
                shortcut: "",
                payload: book.id,
                keywords: "book library read epub pdf " + (book.title || "") + " " + (book.author || "")
            });
        }

        return items;
    }

    function rebuildItems() {
        const query = searchField.text;
        const all = buildAllItems();
        if (!query || query.trim().length === 0) {
            filteredItems = all;
        } else {
            const scored = [];
            for (let i = 0; i < all.length; ++i) {
                const it = all[i];
                const hay = it.title + " " + it.category + " " + it.subtitle + " " + (it.keywords || "");
                const s = fuzzyScore(query, hay);
                if (s > 0)
                    scored.push({ score: s, item: it });
            }
            scored.sort(function (a, b) { return b.score - a.score; });
            const out = [];
            for (let j = 0; j < scored.length; ++j)
                out.push(scored[j].item);
            filteredItems = out;
        }
        selectedIndex = filteredItems.length > 0 ? Math.min(selectedIndex, filteredItems.length - 1) : 0;
        if (filteredItems.length > 0 && selectedIndex < 0)
            selectedIndex = 0;
    }

    function runItem(item) {
        if (!item)
            return;
        const id = item.id;
        root.close();

        if (id === "mode:terminal") {
            root.switchModeRequested("terminal");
        } else if (id === "mode:writer") {
            root.switchModeRequested("writer");
        } else if (id === "mode:reader") {
            root.switchModeRequested("reader");
        } else if (id === "mode:bible") {
            root.switchModeRequested("bible");
        } else if (id === "toggle:crt") {
            config.setCrtEnabled(!config.crtEnabled);
            backend.showStatus(config.crtEnabled ? qsTr("CRT shader enabled") : qsTr("CRT shader disabled"));
        } else if (id === "toggle:cursorTrail") {
            config.setCursorTrailEnabled(!config.cursorTrailEnabled);
            backend.showStatus(config.cursorTrailEnabled ? qsTr("Laser cursor trail enabled") : qsTr("Laser cursor trail disabled"));
        } else if (id === "toggle:sound") {
            config.setSoundEnabled(!config.soundEnabled);
            backend.showStatus(config.soundEnabled ? qsTr("Sound effects enabled") : qsTr("Sound effects muted"));
        } else if (id === "toggle:sidebar") {
            root.toggleSidebarRequested();
        } else if (id === "toggle:preview") {
            root.togglePreviewRequested();
        } else if (id === "toggle:zen") {
            root.toggleZenRequested();
        } else if (id === "toggle:heirloom") {
            config.setBibleHeirloomMode(!config.bibleHeirloomMode);
            root.switchModeRequested("bible");
        } else if (id === "toggle:parallel") {
            config.setBibleParallelSplit(!config.bibleParallelSplit);
            root.switchModeRequested("bible");
        } else if (id === "toggle:spread") {
            root.toggleSpreadRequested();
        } else if (id === "action:newNote") {
            root.newNoteRequested();
        } else if (id === "action:saveNote") {
            notes.saveCurrent();
        } else if (id === "action:saveNoteAs") {
            backend.saveNoteAsDialog();
        } else if (id === "action:openNote") {
            backend.openNoteDialog();
        } else if (id === "action:importBook") {
            backend.importBookFileDialog();
        } else if (id === "action:settings") {
            root.openSettingsRequested();
        } else if (id === "action:shortcuts") {
            root.toggleShortcutsRequested();
        } else if (id === "action:reloadConfig") {
            backend.reloadConfig();
        } else if (id.indexOf("phosphor:") === 0) {
            config.setTerminalPhosphor(item.payload);
            root.switchModeRequested("terminal");
        } else if (id.indexOf("bible:") === 0) {
            config.setBibleTranslation(item.payload);
            root.switchModeRequested("bible");
        } else if (id.indexOf("theme:") === 0) {
            config.setTheme(item.payload);
        } else if (id.indexOf("binding:") === 0) {
            config.setBibleBinding(item.payload);
            audio.playLeatherCreak();
            root.switchModeRequested("bible");
        } else if (id.indexOf("note:") === 0) {
            root.openNoteFileRequested(item.payload);
        } else if (id.indexOf("book:") === 0) {
            root.openBookRequested(item.payload);
        }
    }

    onOpened: {
        searchField.text = "";
        selectedIndex = 0;
        rebuildItems();
        searchField.forceActiveFocus();
    }

    background: Rectangle {
        color: root.surfaceColor
        border.color: root.borderColor
        border.width: 1
        radius: Math.max(8, theme.radius)
    }

    Overlay.modal: Rectangle {
        color: Qt.rgba(0, 0, 0, 0.45)
    }

    contentItem: ColumnLayout {
        spacing: 0
        LayoutMirroring.enabled: root.rightToLeft
        LayoutMirroring.childrenInherit: true

        // Search input row
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            color: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 10

                Label {
                    text: ">"
                    color: root.accentColor
                    font.family: backend.monoFontFamily
                    font.pixelSize: 16
                    font.bold: true
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Label {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: searchField.text.length === 0
                        text: qsTr("Type a command, note, book, or theme...")
                        color: root.inkMutedColor
                        font.pixelSize: 15
                        elide: Text.ElideRight
                    }

                    TextInput {
                        id: searchField
                        objectName: "commandPaletteSearch"
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.inkColor
                        selectionColor: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.35)
                        selectedTextColor: root.inkColor
                        font.pixelSize: 15
                        verticalAlignment: TextInput.AlignVCenter
                        selectByMouse: true
                        clip: true

                        onTextChanged: {
                            root.selectedIndex = 0;
                            root.rebuildItems();
                        }

                        Keys.onUpPressed: {
                            if (root.filteredItems.length === 0)
                                return;
                            root.selectedIndex = (root.selectedIndex - 1 + root.filteredItems.length) % root.filteredItems.length;
                            resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                        }
                        Keys.onDownPressed: {
                            if (root.filteredItems.length === 0)
                                return;
                            root.selectedIndex = (root.selectedIndex + 1) % root.filteredItems.length;
                            resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                        }
                        Keys.onReturnPressed: {
                            if (root.filteredItems.length > 0)
                                root.runItem(root.filteredItems[root.selectedIndex]);
                        }
                        Keys.onEnterPressed: {
                            if (root.filteredItems.length > 0)
                                root.runItem(root.filteredItems[root.selectedIndex]);
                        }
                        Keys.onEscapePressed: root.close()
                    }
                }

                Label {
                    text: "ESC"
                    color: root.inkMutedColor
                    font.family: backend.monoFontFamily
                    font.pixelSize: 11
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.borderColor
        }

        // Results list
        ListView {
            id: resultsList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.filteredItems
            currentIndex: root.selectedIndex
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            delegate: Item {
                id: rowDelegate
                required property var modelData
                required property int index

                width: resultsList.width
                height: 46

                readonly property bool isCurrent: index === root.selectedIndex

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.topMargin: 2
                    anchors.bottomMargin: 2
                    radius: 6
                    color: rowDelegate.isCurrent
                           ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.18)
                           : (rowMouse.containsMouse ? root.panelColor : "transparent")
                    border.width: rowDelegate.isCurrent ? 1 : 0
                    border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.55)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        // Category pill
                        Rectangle {
                            Layout.preferredWidth: categoryLabel.implicitWidth + 14
                            Layout.preferredHeight: 20
                            radius: 4
                            color: root.panelColor
                            border.color: root.borderColor
                            border.width: 1

                            Label {
                                id: categoryLabel
                                anchors.centerIn: parent
                                text: rowDelegate.modelData.category
                                color: root.inkMutedColor
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        // Optional color swatch
                        Rectangle {
                            visible: !!rowDelegate.modelData.swatch
                            Layout.preferredWidth: 12
                            Layout.preferredHeight: 12
                            radius: 6
                            color: rowDelegate.modelData.swatch ? rowDelegate.modelData.swatch : "transparent"
                            border.color: root.borderColor
                            border.width: 1
                        }

                        // Title + subtitle
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Label {
                                Layout.fillWidth: true
                                text: rowDelegate.modelData.title
                                color: root.inkColor
                                font.pixelSize: 13
                                font.bold: rowDelegate.isCurrent
                                elide: Text.ElideRight
                            }

                            Label {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: rowDelegate.modelData.subtitle || ""
                                color: root.inkMutedColor
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        // Shortcut hint
                        Label {
                            visible: !!(rowDelegate.modelData.shortcut && rowDelegate.modelData.shortcut.length > 0)
                            text: rowDelegate.modelData.shortcut || ""
                            color: rowDelegate.isCurrent ? root.accentColor : root.inkMutedColor
                            font.family: backend.monoFontFamily
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = rowDelegate.index
                        onClicked: root.runItem(rowDelegate.modelData)
                    }
                }
            }

            Label {
                anchors.centerIn: parent
                visible: root.filteredItems.length === 0
                text: qsTr("No matching commands")
                color: root.inkMutedColor
                font.pixelSize: 13
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.borderColor
        }

        // Quiet footer hint
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            color: "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 14

                Label {
                    text: qsTr("Up/Down to navigate  ·  Enter to run  ·  Esc to close")
                    color: root.inkMutedColor
                    font.pixelSize: 11
                }

                Item { Layout.fillWidth: true }

                Label {
                    text: qsTr("%Ln items", "", root.filteredItems.length)
                    color: root.inkMutedColor
                    font.family: backend.monoFontFamily
                    font.pixelSize: 11
                }
            }
        }
    }
}
