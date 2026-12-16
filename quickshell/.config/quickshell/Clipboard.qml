import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property bool isOpen: false
    property real openProgress: 0.0
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property string query: ""
    property int filterIndex: 0
    property var entries: []
    property bool available: true
    property bool loading: false
    property bool confirmWipe: false

    property string previewId: ""
    property string previewText: ""
    property bool previewTruncated: false
    property string previewImage: ""

    readonly property var filters: [
        { id: "all",   label: "Tudo",    icon: "󰅍" },
        { id: "text",  label: "Texto",   icon: "󰦨" },
        { id: "link",  label: "Links",   icon: "󰌷" },
        { id: "image", label: "Imagens", icon: "󰋩" },
        { id: "color", label: "Cores",   icon: "󰏘" },
        { id: "file",  label: "Arquivos", icon: "󰈙" }
    ]
    readonly property string imageCacheDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quickshell-clipboard"
    readonly property int previewMaxBytes: 20000
    readonly property var terminalClasses: [
        "kitty", "Alacritty", "foot", "footclient", "org.wezfurlong.wezterm",
        "com.mitchellh.ghostty", "ghostty", "org.gnome.Console", "org.gnome.Ptyxis", "konsole"
    ]

    signal opened()

    function resolveFocusedScreen() {
        const focused = Hyprland.focusedMonitor;
        if (focused) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === focused.name) return Quickshell.screens[i];
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    function open() {
        targetScreen = resolveFocusedScreen();
        query = "";
        searchInput.text = "";
        filterIndex = 0;
        confirmWipe = false;
        list.currentIndex = 0;
        refresh();
        opened();
        isOpen = true;
        closeAnim.stop();
        openAnim.restart();
        focusTimer.restart();
    }

    function close() {
        if (!isOpen) return;
        isOpen = false;
        openAnim.stop();
        closeAnim.restart();
    }

    function toggle() {
        if (isOpen) close(); else open();
    }

    function refresh() {
        loading = true;
        listProc.running = false;
        listProc.running = true;
    }

    function hexToQtColor(hex) {
        const h = hex.slice(1);
        if (h.length === 3 || h.length === 6) return "#" + h;
        if (h.length === 4) return "#" + h[3] + h[3] + h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
        // CSS #RRGGBBAA vs Qt #AARRGGBB
        if (h.length === 8) return "#" + h.slice(6) + h.slice(0, 6);
        return "";
    }

    function parseColor(text) {
        const t = text.trim();
        if (/^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(t)) return hexToQtColor(t);
        const m = t.match(/^rgba?\(\s*(\d{1,3})[\s,]+(\d{1,3})[\s,]+(\d{1,3})(?:[\s,\/]+([\d.]+%?))?\s*\)$/i);
        if (m) {
            let a = 1;
            if (m[4] !== undefined) a = m[4].endsWith("%") ? parseFloat(m[4]) / 100 : parseFloat(m[4]);
            return Qt.rgba(Math.min(255, m[1]) / 255, Math.min(255, m[2]) / 255, Math.min(255, m[3]) / 255, a).toString();
        }
        return "";
    }

    readonly property var imageExtensions: /\.(png|jpe?g|gif|webp|bmp|svg|ico|avif|tiff?)$/i

    function decodeUri(uri) {
        try {
            return decodeURIComponent(uri.replace(/^file:\/\//, ""));
        } catch (err) {
            return uri.replace(/^file:\/\//, "");
        }
    }

    function fileName(uri) {
        const path = decodeUri(uri);
        return path.slice(path.lastIndexOf("/") + 1);
    }

    function parseLine(line) {
        const tab = line.indexOf("\t");
        if (tab <= 0) return null;
        const id = line.slice(0, tab);
        const preview = line.slice(tab + 1);
        const entry = { id: id, line: line, preview: preview, kind: "text", color: "", image: null,
                        files: [], isImage: false, search: preview.toLowerCase() };

        const img = preview.match(/^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/);
        if (img) {
            entry.kind = "image";
            entry.image = { size: img[1], format: img[2], width: parseInt(img[3]), height: parseInt(img[4]) };
            return entry;
        }
        if (preview.startsWith("[[ binary data")) {
            entry.kind = "binary";
            return entry;
        }
        if (/^file:\/\/\S+(\s+file:\/\/\S+)*$/.test(preview.trim())) {
            // Spaces in file names are percent-encoded, so whitespace only separates URIs.
            entry.kind = "file";
            entry.files = preview.trim().split(/\s+/);
            entry.isImage = imageExtensions.test(entry.files[0]);
            entry.search = entry.files.map(u => decodeUri(u)).join(" ").toLowerCase();
            return entry;
        }
        const color = parseColor(preview);
        if (color.length > 0) {
            entry.kind = "color";
            entry.color = color;
        } else if (/^(https?:\/\/|www\.)\S+$/i.test(preview.trim())) {
            entry.kind = "link";
        }
        return entry;
    }

    readonly property var filteredEntries: {
        const q = root.query.toLowerCase().trim();
        const kind = root.filters[root.filterIndex].id;
        return root.entries.filter(e => {
            if (kind === "image") {
                if (e.kind !== "image" && !e.isImage) return false;
            } else if (kind !== "all" && e.kind !== kind) {
                return false;
            }
            if (q.length === 0) return true;
            return e.search.includes(q);
        });
    }

    readonly property var currentEntry: {
        const n = filteredEntries.length;
        if (n === 0) return null;
        return filteredEntries[Math.max(0, Math.min(list.currentIndex, n - 1))];
    }

    onCurrentEntryChanged: previewTimer.restart()

    function entryIcon(e) {
        if (e.kind === "file") return e.isImage ? "󰋩" : "󰈙";
        return kindIcon(e.kind);
    }

    function kindIcon(kind) {
        switch (kind) {
        case "link":   return "󰌷";
        case "image":  return "󰋩";
        case "color":  return "󰏘";
        case "binary": return "󰈙";
        default:       return "󰦨";
        }
    }

    function kindLabel(kind) {
        switch (kind) {
        case "link":   return "Link";
        case "image":  return "Imagem";
        case "color":  return "Cor";
        case "binary": return "Binário";
        case "file":   return "Arquivo";
        default:       return "Texto";
        }
    }

    function kindTint(kind) {
        switch (kind) {
        case "link":  return Theme.cyan;
        case "image": return Theme.green;
        case "color": return Theme.purple;
        case "file":  return Theme.yellow;
        default:      return Theme.blue;
        }
    }

    function loadPreview() {
        const e = currentEntry;
        if (e && e.id === previewId) return;
        previewText = "";
        previewTruncated = false;
        previewImage = "";
        previewId = e ? e.id : "";
        if (!e) return;

        if (e.kind === "image") {
            const ext = e.image.format === "jpeg" ? "jpg" : e.image.format;
            const path = imageCacheDir + "/" + e.id + "." + ext;
            imageProc.running = false;
            imageProc.command = ["sh", "-c",
                'mkdir -p "$(dirname "$2")" && { [ -s "$2" ] || printf "%s\\n" "$1" | cliphist decode > "$2"; } && printf "%s" "$2"',
                "sh", e.line, path];
            imageProc.running = true;
        } else if (e.kind !== "binary" && e.kind !== "file") {
            textProc.running = false;
            textProc.command = ["sh", "-c",
                'printf "%s\\n" "$2"; printf "%s\\n" "$1" | cliphist decode | head -c "$3"',
                "sh", e.line, e.id, String(previewMaxBytes + 1)];
            textProc.running = true;
        }
    }

    function copySelected() {
        const e = currentEntry;
        if (!e) return;
        close();
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist decode | wl-copy', "sh", e.line]);
    }

    function pasteSelected() {
        const e = currentEntry;
        if (!e) return;
        close();
        // The sleep lets the layer surface drop keyboard focus so the shortcut reaches the app window.
        Quickshell.execDetached(["sh", "-c",
            'printf "%s\\n" "$1" | cliphist decode | wl-copy\n'
            + 'sleep 0.2\n'
            + 'cls=$(hyprctl activewindow -j | jq -r ".class // empty")\n'
            + 'mods=CTRL\n'
            + 'for t in $2; do [ "$cls" = "$t" ] && mods="CTRL SHIFT"; done\n'
            + 'hyprctl eval "hl.dispatch(hl.dsp.send_shortcut({ mods = \\"$mods\\", key = \\"V\\" }))" >/dev/null',
            "sh", e.line, terminalClasses.join(" ")]);
    }

    function deleteSelected() {
        const e = currentEntry;
        if (!e) return;
        deleteProc.command = ["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "sh", e.line];
        deleteProc.running = true;
    }

    function wipe() {
        if (!confirmWipe) {
            confirmWipe = true;
            wipeResetTimer.restart();
            return;
        }
        confirmWipe = false;
        deleteProc.command = ["sh", "-c", 'cliphist wipe; rm -rf "$1"', "sh", imageCacheDir];
        deleteProc.running = true;
    }

    function moveSelection(delta) {
        const n = filteredEntries.length;
        if (n === 0) return;
        list.currentIndex = (list.currentIndex + delta + n) % n;
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }

    function cycleFilter(delta) {
        filterIndex = (filterIndex + delta + filters.length) % filters.length;
        list.currentIndex = 0;
    }

    Process {
        id: listProc
        command: ["sh", "-c", "command -v cliphist >/dev/null || exit 127; exec cliphist -preview-width 400 list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const e = root.parseLine(lines[i]);
                    if (e) out.push(e);
                }
                root.entries = out;
                root.loading = false;
            }
        }
        onExited: (code) => {
            root.available = code !== 127;
            root.loading = false;
        }
    }

    Process {
        id: textProc
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n");
                if (nl < 0) return;
                // Output of a killed earlier decode can land late; the id header tells it apart.
                if (text.slice(0, nl) !== root.previewId) return;
                let body = text.slice(nl + 1);
                root.previewTruncated = body.length > root.previewMaxBytes;
                if (root.previewTruncated) body = body.slice(0, root.previewMaxBytes);
                root.previewText = body;
            }
        }
    }

    Process {
        id: imageProc
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                if (path.length > 0 && path.indexOf("/" + root.previewId + ".") >= 0) {
                    root.previewImage = "file://" + path;
                }
            }
        }
    }

    Process {
        id: deleteProc
        onExited: root.refresh()
    }

    Timer {
        id: previewTimer
        interval: 40
        onTriggered: root.loadPreview()
    }

    Timer {
        id: wipeResetTimer
        interval: 3000
        onTriggered: root.confirmWipe = false
    }

    Timer {
        id: focusTimer
        interval: 25
        onTriggered: searchInput.forceActiveFocus()
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "openProgress"
        to: 1.0
        duration: 280
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "openProgress"
        to: 0.0
        duration: 160
        easing.type: Easing.InCubic
    }

    PanelWindow {
        id: overlay
        screen: root.targetScreen
        visible: root.isOpen || root.openProgress > 0.001

        WlrLayershell.namespace: "quickshell:clipboard"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "#6616161e"
            opacity: root.openProgress

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Rectangle {
            id: panel
            width: Math.min(820, overlay.width - 48)
            height: Math.min(500, overlay.height - 96)
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(overlay.height * 0.18)

            radius: 18
            color: Theme.bgDrawer
            border.color: Theme.border
            border.width: 1
            clip: true

            opacity: Math.min(1.0, root.openProgress * 1.45)
            scale: 0.95 + 0.05 * root.openProgress
            transform: Translate { y: (1.0 - root.openProgress) * -24 }

            Behavior on color { ColorAnimation { duration: 160 } }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 56
                    Layout.fillHeight: false
                    Layout.leftMargin: 18
                    Layout.rightMargin: 12
                    spacing: 12

                    Text {
                        text: "󰍉"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        color: Theme.blue
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchInput.text.length === 0
                            text: "Pesquisar no histórico..."
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: Theme.fgDim
                        }

                        TextInput {
                            id: searchInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: Theme.fg
                            selectionColor: Theme.blue
                            selectedTextColor: Theme.bgDark
                            clip: true

                            onTextChanged: {
                                root.query = text;
                                list.currentIndex = 0;
                            }

                            Keys.onEscapePressed: root.close()
                            Keys.onUpPressed: root.moveSelection(-1)
                            Keys.onDownPressed: root.moveSelection(1)
                            Keys.onTabPressed: root.cycleFilter(1)
                            Keys.onBacktabPressed: root.cycleFilter(-1)
                            Keys.onReturnPressed: (event) => {
                                if (event.modifiers & Qt.ControlModifier) root.copySelected();
                                else root.pasteSelected();
                            }
                            Keys.onEnterPressed: (event) => {
                                if (event.modifiers & Qt.ControlModifier) root.copySelected();
                                else root.pasteSelected();
                            }
                            Keys.onPressed: (event) => {
                                if (!(event.modifiers & Qt.ControlModifier)) return;
                                if (event.key === Qt.Key_D) {
                                    root.deleteSelected();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_J || event.key === Qt.Key_N) {
                                    root.moveSelection(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_K || event.key === Qt.Key_P) {
                                    root.moveSelection(-1);
                                    event.accepted = true;
                                }
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: filterRow.implicitWidth + 20
                        implicitHeight: 30
                        radius: 9
                        color: filterMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt
                        border.color: Theme.border
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            id: filterRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: root.filters[root.filterIndex].icon
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: Theme.blue
                            }

                            Text {
                                text: root.filters[root.filterIndex].label
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.fg
                            }

                            Text {
                                text: "⇥"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.fgDim
                            }
                        }

                        MouseArea {
                            id: filterMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (mouse) => root.cycleFilter(mouse.button === Qt.RightButton ? -1 : 1)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.border
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    ListView {
                        id: list
                        Layout.preferredWidth: Math.round(panel.width * 0.42)
                        Layout.fillHeight: true
                        Layout.margins: 8
                        clip: true
                        spacing: 2
                        currentIndex: 0
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.filteredEntries

                        highlightFollowsCurrentItem: true
                        highlightMoveDuration: 140
                        highlightMoveVelocity: -1
                        highlight: Rectangle {
                            visible: root.filteredEntries.length > 0
                            radius: 10
                            color: Theme.surface
                        }

                        delegate: Item {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool isCurrent: index === list.currentIndex

                            width: list.width
                            height: 38

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: (!row.isCurrent && rowMouse.containsMouse) ? Theme.bgAlt : "transparent"
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Item {
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20

                                    Rectangle {
                                        anchors.centerIn: parent
                                        visible: row.modelData.kind === "color"
                                        width: 16
                                        height: 16
                                        radius: 5
                                        color: row.modelData.color || "transparent"
                                        border.color: Theme.border
                                        border.width: 1
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: row.modelData.kind !== "color"
                                        text: root.entryIcon(row.modelData)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 15
                                        color: row.isCurrent ? root.kindTint(row.modelData.kind) : Theme.fgDim
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: row.modelData.kind === "image"
                                        ? "Imagem " + row.modelData.image.width + "×" + row.modelData.image.height
                                        : row.modelData.kind === "file"
                                            ? root.fileName(row.modelData.files[0])
                                                + (row.modelData.files.length > 1 ? "  +" + (row.modelData.files.length - 1) : "")
                                            : row.modelData.preview.trim()
                                    textFormat: Text.PlainText
                                    maximumLineCount: 1
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    color: row.isCurrent ? Theme.fg : Theme.fgMuted
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: list.currentIndex = row.index
                                onDoubleClicked: {
                                    list.currentIndex = row.index;
                                    root.pasteSelected();
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 24
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            visible: root.filteredEntries.length === 0 && !root.loading
                            text: !root.available
                                ? "cliphist não encontrado.\nInstale com: sudo pacman -S cliphist"
                                : (root.entries.length === 0 ? "Nada copiado ainda" : "Nenhum resultado")
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            color: Theme.fgDim
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: Theme.border
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 16
                        spacing: 12

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Rectangle {
                                anchors.centerIn: parent
                                visible: root.currentEntry !== null && root.currentEntry.kind === "color"
                                width: Math.min(parent.width, 180)
                                height: width
                                radius: 20
                                color: root.currentEntry && root.currentEntry.color ? root.currentEntry.color : "transparent"
                                border.color: Theme.border
                                border.width: 1
                            }

                            Image {
                                id: previewImg
                                readonly property bool isFileImage: root.currentEntry !== null && root.currentEntry.isImage
                                anchors.fill: parent
                                visible: root.currentEntry !== null && (root.currentEntry.kind === "image" || isFileImage)
                                source: isFileImage ? root.currentEntry.files[0] : root.previewImage
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                                mipmap: true
                                sourceSize.width: 900
                            }

                            Flickable {
                                id: textFlick
                                anchors.fill: parent
                                visible: root.currentEntry !== null
                                    && root.currentEntry.kind !== "image"
                                    && root.currentEntry.kind !== "color"
                                    && !root.currentEntry.isImage
                                clip: true
                                contentWidth: width
                                contentHeight: previewLabel.implicitHeight
                                boundsBehavior: Flickable.StopAtBounds

                                Connections {
                                    target: root
                                    function onPreviewIdChanged() { textFlick.contentY = 0; }
                                }

                                Text {
                                    id: previewLabel
                                    width: textFlick.width
                                    text: !root.currentEntry ? ""
                                        : root.currentEntry.kind === "binary" ? "Conteúdo binário sem preview"
                                        : root.currentEntry.kind === "file" ? root.currentEntry.files.map(u => root.decodeUri(u)).join("\n")
                                        : root.previewText
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WrapAnywhere
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    color: Theme.fg
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.border
                            visible: root.currentEntry !== null
                        }

                        GridLayout {
                            id: metaGrid
                            Layout.fillWidth: true
                            visible: root.currentEntry !== null
                            columns: 2
                            rowSpacing: 4
                            columnSpacing: 12

                            readonly property var rows: {
                                const e = root.currentEntry;
                                if (!e) return [];
                                const out = [["Tipo", root.kindLabel(e.kind)]];
                                if (e.kind === "image") {
                                    out.push(["Dimensões", e.image.width + " × " + e.image.height]);
                                    out.push(["Formato", e.image.format.toUpperCase()]);
                                    out.push(["Tamanho", e.image.size]);
                                } else if (e.kind === "file") {
                                    const path = root.decodeUri(e.files[0]);
                                    if (e.files.length > 1) out.push(["Arquivos", String(e.files.length)]);
                                    out.push(["Nome", root.fileName(e.files[0])]);
                                    out.push(["Pasta", path.slice(0, path.lastIndexOf("/")) || "/"]);
                                    if (e.isImage && previewImg.status === Image.Error)
                                        out.push(["Status", "Arquivo não encontrado"]);
                                } else if (e.kind === "color") {
                                    out.push(["Valor", e.preview.trim()]);
                                } else if (e.kind !== "binary") {
                                    const t = root.previewText;
                                    const plus = root.previewTruncated ? "+" : "";
                                    out.push(["Caracteres", t.length + plus]);
                                    out.push(["Palavras", (t.trim().length ? t.trim().split(/\s+/).length : 0) + plus]);
                                    out.push(["Linhas", (t.length ? t.split("\n").length : 0) + plus]);
                                }
                                return out;
                            }

                            Repeater {
                                model: metaGrid.rows.length * 2

                                Text {
                                    required property int index
                                    readonly property var pair: metaGrid.rows[Math.floor(index / 2)]
                                    Layout.fillWidth: index % 2 === 1
                                    horizontalAlignment: index % 2 === 1 ? Text.AlignRight : Text.AlignLeft
                                    text: pair ? pair[index % 2] : ""
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: index % 2 === 1 ? Theme.fgMuted : Theme.fgDim
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    color: Theme.bgAlt

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 10
                        spacing: 14

                        Text {
                            text: "󰅍"
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            color: Theme.blue
                        }

                        Text {
                            text: root.filteredEntries.length + (root.filteredEntries.length === 1 ? " item" : " itens")
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.fgDim
                        }

                        Item { Layout.fillWidth: true }

                        Repeater {
                            model: [
                                { label: "Colar",   keys: "↵",  action: "paste" },
                                { label: "Copiar",  keys: "⌃↵", action: "copy" },
                                { label: "Excluir", keys: "⌃D", action: "delete" }
                            ]

                            Rectangle {
                                id: actionBtn
                                required property var modelData
                                implicitWidth: actionRow.implicitWidth + 14
                                implicitHeight: 26
                                radius: 7
                                color: actionMouse.containsMouse ? Theme.surfaceHi : "transparent"

                                RowLayout {
                                    id: actionRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: actionBtn.modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: Theme.fgMuted
                                    }

                                    Rectangle {
                                        implicitWidth: keyText.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: 5
                                        color: Theme.surface

                                        Text {
                                            id: keyText
                                            anchors.centerIn: parent
                                            text: actionBtn.modelData.keys
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            color: Theme.fg
                                        }
                                    }
                                }

                                MouseArea {
                                    id: actionMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (actionBtn.modelData.action === "paste") root.pasteSelected();
                                        else if (actionBtn.modelData.action === "copy") root.copySelected();
                                        else root.deleteSelected();
                                    }
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: wipeText.implicitWidth + 16
                            implicitHeight: 26
                            radius: 7
                            color: root.confirmWipe ? Theme.red : (wipeMouse.containsMouse ? Theme.surfaceHi : "transparent")

                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                id: wipeText
                                anchors.centerIn: parent
                                text: root.confirmWipe ? "Confirmar limpeza" : "󰩺 Limpar"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: root.confirmWipe ? Theme.bgDark : Theme.red
                            }

                            MouseArea {
                                id: wipeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.wipe()
                            }
                        }
                    }
                }
            }
        }
    }
}
