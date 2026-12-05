import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../.."

ColumnLayout {
    id: root

    spacing: 10
    signal requestClose()

    readonly property string chatScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/ai-chat.py"

    property string provider: "agy"          // "agy" | "ollama"
    property var agyModels: []
    property var ollamaModels: []
    property string selectedAgyModel: "gemini-4-neon-medium"
    property string selectedOllamaModel: ""
    property bool modelDropdownOpen: false

    property string conversationId: ""
    property bool busy: false
    property var messages: []                // [{ role: "user"|"assistant"|"error", text, meta }]

    readonly property var activeModels: provider === "ollama" ? ollamaModels : agyModels
    readonly property string activeModelId: provider === "ollama" ? selectedOllamaModel : selectedAgyModel
    readonly property string activeModelLabel: {
        for (let i = 0; i < activeModels.length; i++) {
            if (activeModels[i].id === activeModelId) return activeModels[i].name;
        }
        if (provider === "ollama") return activeModelId || "Nenhum modelo instalado";
        return activeModelId || "Padrão (Antigravity)";
    }

    function focusInput() {
        chatInput.forceActiveFocus();
    }

    function refreshModels() {
        if (!modelsProc.running) modelsProc.running = true;
    }

    function clearChat() {
        messages = [];
        conversationId = "";
        modelDropdownOpen = false;
    }

    function copyText(str) {
        if (!str) return;
        copyProc.command = ["wl-copy", str];
        copyProc.running = false;
        copyProc.running = true;
    }

    function copyLastResponse() {
        for (let i = messages.length - 1; i >= 0; i--) {
            if (messages[i].role === "assistant") {
                copyText(messages[i].text);
                return;
            }
        }
    }

    // Parse markdown fenced code blocks into clean segments: [{ isCode, lang, text }]
    function parseSegments(raw) {
        const text = raw || "";
        const segs = [];
        const re = /```([a-zA-Z0-9_+-]*)\n([\s\S]*?)```/g;
        let lastIdx = 0;
        let m;
        while ((m = re.exec(text)) !== null) {
            if (m.index > lastIdx) {
                const plain = text.slice(lastIdx, m.index).trim();
                if (plain.length > 0) segs.push({ isCode: false, lang: "", text: plain });
            }
            segs.push({ isCode: true, lang: m[1] || "code", text: m[2].replace(/\n$/, "") });
            lastIdx = re.lastIndex;
        }
        if (lastIdx < text.length) {
            const tail = text.slice(lastIdx).trim();
            if (tail.length > 0) segs.push({ isCode: false, lang: "", text: tail });
        }
        if (segs.length === 0) segs.push({ isCode: false, lang: "", text: text });
        return segs;
    }

    function sendPrompt(rawPrompt) {
        const p = (rawPrompt || "").trim();
        if (p.length === 0 || busy) return;

        if (p === "/clear") {
            clearChat();
            return;
        }
        if (p === "/model") {
            modelDropdownOpen = !modelDropdownOpen;
            return;
        }
        if (p === "/copy") {
            copyLastResponse();
            return;
        }

        modelDropdownOpen = false;
        const historySnapshot = JSON.stringify(messages.filter(m => m.role === "user" || m.role === "assistant"));
        messages = messages.concat([{ role: "user", text: p, meta: "" }]);
        scrollToBottomTimer.restart();

        busy = true;
        sendProc.command = [
            "python3",
            chatScript,
            "send",
            provider,
            activeModelId,
            conversationId,
            historySnapshot,
            p
        ];
        sendProc.running = false;
        sendProc.running = true;
    }

    Process {
        id: modelsProc
        running: false
        command: ["python3", root.chatScript, "models"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim());
                    if (Array.isArray(data.agy)) {
                        root.agyModels = data.agy;
                        const hasDefault = data.agy.some(m => m.id === root.selectedAgyModel);
                        if (!hasDefault && data.agy.length > 0) {
                            root.selectedAgyModel = data.agy[0].id;
                        }
                    }
                    if (Array.isArray(data.ollama)) {
                        root.ollamaModels = data.ollama;
                        if (!root.selectedOllamaModel && data.ollama.length > 0) {
                            root.selectedOllamaModel = data.ollama[0].id;
                        }
                    }
                } catch (e) {
                    // ignore
                }
            }
        }
    }

    Process {
        id: sendProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                try {
                    const res = JSON.parse(text.trim());
                    if (res.ok) {
                        if (res.conversation_id) root.conversationId = res.conversation_id;
                        const meta = (root.provider === "ollama" ? root.activeModelLabel : root.activeModelLabel)
                            + (res.duration ? (" · " + res.duration + "s") : "");
                        root.messages = root.messages.concat([{
                            role: "assistant",
                            text: res.response || "",
                            meta: meta
                        }]);
                    } else {
                        root.messages = root.messages.concat([{
                            role: "error",
                            text: res.error || "Erro desconhecido ao chamar o modelo.",
                            meta: "Erro"
                        }]);
                    }
                } catch (e) {
                    root.messages = root.messages.concat([{
                        role: "error",
                        text: text.trim() || "Falha ao ler resposta do CLI.",
                        meta: "Erro"
                    }]);
                }
                scrollToBottomTimer.restart();
            }
        }
    }

    Process {
        id: copyProc
        running: false
    }

    Timer {
        id: scrollToBottomTimer
        interval: 40
        repeat: false
        onTriggered: msgList.positionViewAtEnd()
    }

    Component.onCompleted: refreshModels()

    // --- 1. PROVIDER SWITCHER (Antigravity CLI | Ollama) ---
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 32
            radius: 10
            color: root.provider === "agy"
                ? Theme.blue
                : (agyM.containsMouse ? Theme.surfaceHi : Theme.bgAlt)

            Behavior on color { ColorAnimation { duration: 120 } }

            RowLayout {
                anchors.centerIn: parent
                spacing: 6

                Text {
                    text: "󰚩"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    color: root.provider === "agy" ? Theme.bgDark : Theme.blue
                }

                Text {
                    text: "Antigravity"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: root.provider === "agy" ? Theme.bgDark : Theme.fgMuted
                }
            }

            MouseArea {
                id: agyM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.provider = "agy";
                    root.modelDropdownOpen = false;
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 32
            radius: 10
            color: root.provider === "ollama"
                ? Theme.blue
                : (ollM.containsMouse ? Theme.surfaceHi : Theme.bgAlt)

            Behavior on color { ColorAnimation { duration: 120 } }

            RowLayout {
                anchors.centerIn: parent
                spacing: 6

                Text {
                    text: "󰳆"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    color: root.provider === "ollama" ? Theme.bgDark : Theme.cyan
                }

                Text {
                    text: "Ollama"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: root.provider === "ollama" ? Theme.bgDark : Theme.fgMuted
                }
            }

            MouseArea {
                id: ollM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.provider = "ollama";
                    root.modelDropdownOpen = false;
                    root.refreshModels();
                }
            }
        }

        Rectangle {
            implicitWidth: 32
            implicitHeight: 32
            radius: 10
            color: refM.containsMouse ? Theme.surfaceHi : Theme.bgAlt

            Text {
                anchors.centerIn: parent
                text: "󰑐"
                font.family: Theme.fontFamily
                font.pixelSize: 14
                color: Theme.fgMuted
            }

            MouseArea {
                id: refM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.refreshModels()
            }
        }
    }

    // --- 2. MODEL SELECTOR PILL + DROPDOWN ---
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 32
        radius: 10
        color: modBtnM.containsMouse ? Theme.surfaceHi : Theme.surface
        border.color: root.modelDropdownOpen ? Theme.blue : Theme.border
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            Text {
                text: root.provider === "ollama" ? "󰳆" : "󰘦"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: Theme.purple
            }

            Text {
                Layout.fillWidth: true
                text: root.activeModelLabel
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: Theme.fg
                elide: Text.ElideRight
            }

            Text {
                text: root.modelDropdownOpen ? "󰅃" : "󰅀"
                font.family: Theme.fontFamily
                font.pixelSize: 14
                color: Theme.fgDim
            }
        }

        MouseArea {
            id: modBtnM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.modelDropdownOpen = !root.modelDropdownOpen
        }
    }

    Rectangle {
        visible: root.modelDropdownOpen
        Layout.fillWidth: true
        implicitHeight: Math.min(180, Math.max(46, root.activeModels.length * 32 + 10))
        radius: 12
        color: Theme.bgDark
        border.color: Theme.border
        border.width: 1
        clip: true

        ListView {
            anchors.fill: parent
            anchors.margins: 5
            spacing: 3
            clip: true
            model: root.activeModels

            delegate: Rectangle {
                id: mOpt
                required property var modelData
                readonly property bool isSel: modelData.id === root.activeModelId

                width: ListView.view.width
                height: 29
                radius: 8
                color: isSel ? Theme.surface : (mOptM.containsMouse ? Theme.bgAlt : "transparent")

                Text {
                    anchors {
                        verticalCenter: parent.verticalCenter
                        left: parent.left
                        right: parent.right
                        leftMargin: 8
                        rightMargin: 8
                    }
                    text: mOpt.modelData.name
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: mOpt.isSel
                    color: mOpt.isSel ? Theme.blue : Theme.fgMuted
                    elide: Text.ElideRight
                }

                MouseArea {
                    id: mOptM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.provider === "ollama") {
                            root.selectedOllamaModel = mOpt.modelData.id;
                        } else {
                            root.selectedAgyModel = mOpt.modelData.id;
                        }
                        root.modelDropdownOpen = false;
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.activeModels.length === 0
                text: root.provider === "ollama"
                    ? "Rode: ollama pull qwen2.5:3b"
                    : "Nenhum modelo encontrado"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fgDim
            }
        }
    }

    // --- 3. CHAT MESSAGES CANVAS ---
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 16
        color: Theme.bgDark
        border.color: Theme.border
        border.width: 1
        clip: true

        ListView {
            id: msgList
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.messages

            delegate: Rectangle {
                id: bubble
                required property var modelData
                readonly property bool isUser: modelData.role === "user"
                readonly property bool isError: modelData.role === "error"
                readonly property var segments: isUser ? [{ isCode: false, lang: "", text: modelData.text }] : root.parseSegments(modelData.text)

                width: msgList.width
                height: bubbleCol.implicitHeight + 18
                radius: 12
                color: isUser ? Theme.surface : Theme.bgAlt
                border.color: isError ? Theme.red : (isUser ? Theme.blue : Theme.border)
                border.width: 1

                ColumnLayout {
                    id: bubbleCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 9
                    }
                    spacing: 6

                    // Role / model badge header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            implicitWidth: roleLbl.implicitWidth + 12
                            implicitHeight: 18
                            radius: 6
                            color: bubble.isError
                                ? Theme.red
                                : (bubble.isUser ? Theme.bgDark : Theme.blue)

                            Text {
                                id: roleLbl
                                anchors.centerIn: parent
                                text: bubble.isUser ? "você" : (bubble.modelData.meta || "AI")
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                font.bold: true
                                color: bubble.isUser ? Theme.fgMuted : Theme.bgDark
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            visible: !bubble.isUser && !bubble.isError
                            text: "󰆏"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: cpAllM.containsMouse ? Theme.fg : Theme.fgDim

                            MouseArea {
                                id: cpAllM
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyText(bubble.modelData.text)
                            }
                        }
                    }

                    // Rendered text + code block segments
                    Repeater {
                        model: bubble.segments

                        delegate: Item {
                            id: segItem
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: modelData.isCode ? codeCard.implicitHeight : plainTxt.implicitHeight

                            Text {
                                id: plainTxt
                                visible: !segItem.modelData.isCode
                                width: parent.width
                                text: segItem.modelData.text
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: bubble.isError ? Theme.red : Theme.fg
                                wrapMode: Text.Wrap
                            }

                            Rectangle {
                                id: codeCard
                                visible: segItem.modelData.isCode
                                width: parent.width
                                implicitHeight: codeCol.implicitHeight + 12
                                radius: 10
                                color: Theme.bgDark
                                border.color: Theme.border
                                border.width: 1

                                ColumnLayout {
                                    id: codeCol
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        top: parent.top
                                        margins: 6
                                    }
                                    spacing: 4

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            text: segItem.modelData.lang
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: Theme.cyan
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            text: "󰆏 Copiar"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            color: cpCodeM.containsMouse ? Theme.blue : Theme.fgDim

                                            MouseArea {
                                                id: cpCodeM
                                                anchors.fill: parent
                                                anchors.margins: -3
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.copyText(segItem.modelData.text)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: segItem.modelData.text
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        wrapMode: Text.WrapAnywhere
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Empty welcome state (matching reference screenshot!)
            ColumnLayout {
                anchors.centerIn: parent
                visible: root.messages.length === 0 && !root.busy
                spacing: 8

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 52
                    height: 52
                    radius: 26
                    color: Theme.surface

                    Text {
                        anchors.centerIn: parent
                        text: root.provider === "ollama" ? "󰳆" : "󰚩"
                        font.family: Theme.fontFamily
                        font.pixelSize: 26
                        color: Theme.blue
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.provider === "ollama" ? "Ollama Local" : "Antigravity CLI"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.provider === "ollama"
                        ? "Chat local via localhost:11434"
                        : "Chat direto pelo agy · sem API key"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fgDim
                }
            }
        }

        // Thinking bar overlay at bottom of chat canvas
        Rectangle {
            visible: root.busy
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 8
            }
            height: 28
            radius: 9
            color: Theme.surface
            border.color: Theme.blue
            border.width: 1

            RowLayout {
                anchors.centerIn: parent
                spacing: 6

                Text {
                    text: "󰚩"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: Theme.blue
                }

                Text {
                    text: "Pensando..."
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fg
                }
            }
        }
    }

    // --- 4. QUICK SLASH CHIPS (/model /copy /clear) ---
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Text {
            visible: root.conversationId.length > 0 && root.provider === "agy"
            text: "󰆉 sessão ativa"
            font.family: Theme.fontFamily
            font.pixelSize: 9
            color: Theme.green
        }

        Item { Layout.fillWidth: true }

        Repeater {
            model: ["/model", "/copy", "/clear"]

            delegate: Rectangle {
                id: chip
                required property string modelData

                implicitWidth: chipT.implicitWidth + 14
                implicitHeight: 22
                radius: 7
                color: chipM.containsMouse ? Theme.surfaceHi : Theme.bgAlt
                border.color: Theme.border
                border.width: 1

                Text {
                    id: chipT
                    anchors.centerIn: parent
                    text: chip.modelData
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: Theme.fgMuted
                }

                MouseArea {
                    id: chipM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (chip.modelData === "/clear") root.clearChat();
                        else if (chip.modelData === "/model") root.modelDropdownOpen = !root.modelDropdownOpen;
                        else if (chip.modelData === "/copy") root.copyLastResponse();
                    }
                }
            }
        }
    }

    // --- 5. MESSAGE COMPOSER ---
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 14
        color: Theme.bgAlt
        border.color: chatInput.activeFocus ? Theme.blue : Theme.border
        border.width: 1

        Behavior on border.color { ColorAnimation { duration: 120 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 6
            spacing: 8

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: chatInput.text.length === 0
                    text: root.busy ? "Aguardando resposta..." : "Mensagem para o modelo..."
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.fgDim
                }

                TextInput {
                    id: chatInput
                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.fg
                    selectionColor: Theme.blue
                    selectedTextColor: Theme.bgDark
                    clip: true
                    enabled: !root.busy

                    Keys.onEscapePressed: root.requestClose()
                    Keys.onReturnPressed: {
                        const txt = text;
                        text = "";
                        root.sendPrompt(txt);
                    }
                    Keys.onEnterPressed: {
                        const txt = text;
                        text = "";
                        root.sendPrompt(txt);
                    }
                }
            }

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 9
                color: (!root.busy && chatInput.text.trim().length > 0) ? Theme.blue : Theme.surface

                Text {
                    anchors.centerIn: parent
                    text: "󰁝"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: (!root.busy && chatInput.text.trim().length > 0) ? Theme.bgDark : Theme.fgDim
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const txt = chatInput.text;
                        chatInput.text = "";
                        root.sendPrompt(txt);
                    }
                }
            }
        }
    }
}
