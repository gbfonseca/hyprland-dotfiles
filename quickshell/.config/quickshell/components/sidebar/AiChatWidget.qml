import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../.."
import "MarkdownRender.js" as Md

ColumnLayout {
    id: root

    spacing: 10
    signal requestClose()

    readonly property string chatScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/ai-chat.py"

    // Providers are auto-detected by ai-chat.py: only installed CLIs show up.
    property var providers: []               // [{ id, name, icon, color, subtitle, sessions, models[] }]
    property bool providersLoaded: false
    property string provider: ""             // active provider id
    property var selectedModels: ({ agy: "gemini-4-neon-medium" })  // provider id -> model id
    property bool modelDropdownOpen: false

    // Per-provider CLI session: { id, synced } where `synced` is how many chat
    // messages that session has already seen.
    property var sessions: ({})
    property string streamProvider: ""       // provider of the in-flight request
    property string streamModelLabel: ""
    property bool busy: false
    property bool streamHandledEnd: false
    property string streamingText: ""
    property string streamingStatus: "Pensando..."
    property var messages: []                // [{ role: "user"|"assistant"|"error", text, meta }]

    readonly property var activeProvider: providers.find(p => p.id === provider) || null
    readonly property var activeModels: activeProvider ? activeProvider.models : []
    readonly property string activeModelId: selectedModels[provider] !== undefined ? selectedModels[provider] : ""
    readonly property string activeSessionId: (sessions[provider] && sessions[provider].id) || ""
    readonly property string activeModelLabel: {
        for (let i = 0; i < activeModels.length; i++) {
            if (activeModels[i].id === activeModelId) return activeModels[i].name;
        }
        if (!activeProvider) return "Nenhuma IA detectada";
        if (provider === "ollama") return activeModelId || "Nenhum modelo instalado";
        return activeModelId || ("Padrão (" + activeProvider.name + ")");
    }

    function providerColor(p) {
        const c = p ? Theme[p.color] : undefined;
        return c !== undefined ? c : Theme.blue;
    }

    function selectProvider(id) {
        provider = id;
        modelDropdownOpen = false;
    }

    function selectModel(id) {
        const next = Object.assign({}, selectedModels);
        next[provider] = id;
        selectedModels = next;
    }

    function providerHasSessions(id) {
        const p = providers.find(x => x.id === id);
        return !!(p && p.sessions);
    }

    // synced < 0 keeps the current synced count (only the id changes)
    function setSession(id, sessionId, synced) {
        const prev = sessions[id] || { id: "", synced: 0 };
        const next = Object.assign({}, sessions);
        next[id] = {
            id: sessionId || prev.id,
            synced: synced < 0 ? prev.synced : synced
        };
        sessions = next;
    }

    function applyProviders(list) {
        providers = list;
        providersLoaded = true;
        const next = Object.assign({}, selectedModels);
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            const cur = next[p.id];
            if (p.models.length > 0 && (cur === undefined || !p.models.some(m => m.id === cur))) {
                next[p.id] = p.models[0].id;
            }
        }
        selectedModels = next;
        // Keep the current provider if still installed, else pick the first one
        if (!list.some(p => p.id === provider)) provider = list.length > 0 ? list[0].id : "";
    }

    function focusInput() {
        chatInput.forceActiveFocus();
    }

    function refreshModels() {
        if (!modelsProc.running) modelsProc.running = true;
    }

    function clearChat() {
        if (busy) stopGeneration();
        messages = [];
        sessions = {};
        streamingText = "";
        modelDropdownOpen = false;
    }

    function stopGeneration() {
        if (!busy) return;
        streamHandledEnd = true;
        sendProc.running = false;
        const partial = streamingText.trim();
        if (partial.length > 0) {
            messages = messages.concat([{
                role: "assistant",
                text: partial,
                meta: streamModelLabel + " · interrompido"
            }]);
        }
        streamingText = "";
        streamingStatus = "Pensando...";
        busy = false;
        scrollToBottomTimer.restart();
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

    readonly property var themeColors: ({
        bg: Theme.bg.toString(),
        bgDark: Theme.bgDark.toString(),
        surface: Theme.surface.toString(),
        border: Theme.border.toString(),
        fg: Theme.fg.toString(),
        fgMuted: Theme.fgMuted.toString(),
        fgDim: Theme.fgDim.toString(),
        blue: Theme.blue.toString(),
        cyan: Theme.cyan.toString(),
        purple: Theme.purple.toString(),
        green: Theme.green.toString(),
        yellow: Theme.yellow.toString(),
        red: Theme.red.toString()
    })

    function parseSegments(raw) {
        return Md.parseSegments(raw);
    }

    function handleStreamLine(rawLine) {
        const line = (rawLine || "").trim();
        if (!line || !line.startsWith("{")) return;

        let ev;
        try {
            ev = JSON.parse(line);
        } catch (e) {
            return;
        }

        if (ev.type === "init") {
            if (ev.conversation_id) setSession(streamProvider, ev.conversation_id, -1);
        } else if (ev.type === "status") {
            streamingStatus = ev.text || "Pensando...";
        } else if (ev.type === "delta") {
            streamingStatus = "Escrevendo...";
            streamingText += (ev.text || "");
            scrollToBottomTimer.restart();
        } else if (ev.type === "done") {
            streamHandledEnd = true;
            const finalBody = (streamingText.length > 0 ? streamingText : (ev.final_text || "")).trim();
            const meta = streamModelLabel + (ev.duration ? (" · " + ev.duration + "s") : "");
            if (finalBody.length > 0) {
                messages = messages.concat([{
                    role: "assistant",
                    text: finalBody,
                    meta: meta
                }]);
            }
            if (providerHasSessions(streamProvider)) {
                setSession(streamProvider, ev.conversation_id || "", messages.length);
            }
            streamingText = "";
            streamingStatus = "Pensando...";
            busy = false;
            scrollToBottomTimer.restart();
        } else if (ev.type === "error") {
            streamHandledEnd = true;
            messages = messages.concat([{
                role: "error",
                text: ev.error || "Erro desconhecido ao chamar o modelo.",
                meta: "Erro"
            }]);
            streamingText = "";
            streamingStatus = "Pensando...";
            busy = false;
            scrollToBottomTimer.restart();
        }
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

        if (!activeProvider) return;
        modelDropdownOpen = false;
        // Session CLIs only need the turns their session has not seen yet
        // (e.g. answered by another provider); stateless ones get it all.
        const sess = sessions[provider];
        const fromIdx = (activeProvider.sessions && sess && sess.id) ? sess.synced : 0;
        const historyToSend = messages.slice(fromIdx).filter(m => m.role === "user" || m.role === "assistant");
        const historySnapshot = JSON.stringify(historyToSend);
        streamProvider = provider;
        streamModelLabel = activeModelLabel;
        messages = messages.concat([{ role: "user", text: p, meta: "" }]);
        streamingText = "";
        streamingStatus = "Conectando...";
        streamHandledEnd = false;
        busy = true;
        scrollToBottomTimer.restart();

        sendProc.command = [
            "python3",
            "-u",
            chatScript,
            "send",
            provider,
            activeModelId,
            activeSessionId,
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
                    if (Array.isArray(data.providers)) root.applyProviders(data.providers);
                } catch (e) {
                    // ignore
                }
            }
        }
    }

    Process {
        id: sendProc
        running: false

        stdout: SplitParser {
            onRead: data => root.handleStreamLine(data)
        }

        onExited: {
            if (!root.streamHandledEnd && root.busy) {
                const leftover = root.streamingText.trim();
                if (leftover.length > 0) {
                    root.messages = root.messages.concat([{
                        role: "assistant",
                        text: leftover,
                        meta: root.streamModelLabel
                    }]);
                }
                root.streamingText = "";
                root.streamingStatus = "Pensando...";
                root.busy = false;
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
        interval: 25
        repeat: false
        onTriggered: msgList.positionViewAtEnd()
    }

    Component.onCompleted: refreshModels()

    // --- 1. PROVIDER SWITCHER (auto-detected: only installed AIs) ---
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: root.providers

            delegate: Rectangle {
                id: provBtn
                required property var modelData
                readonly property bool isSel: modelData.id === root.provider
                readonly property color accent: root.providerColor(modelData)
                // With many providers only the active one shows its name
                readonly property bool showLabel: root.providers.length <= 3 || isSel

                Layout.fillWidth: showLabel
                Layout.preferredWidth: showLabel ? -1 : 36
                implicitWidth: provRow.implicitWidth + 20
                implicitHeight: 32
                radius: 10
                color: isSel ? accent : (provM.containsMouse ? Theme.surfaceHi : Theme.bgAlt)

                Behavior on color { ColorAnimation { duration: 120 } }

                RowLayout {
                    id: provRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: provBtn.modelData.icon
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: provBtn.isSel ? Theme.bgDark : provBtn.accent
                    }

                    Text {
                        visible: provBtn.showLabel
                        text: provBtn.modelData.name
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        color: provBtn.isSel ? Theme.bgDark : Theme.fgMuted
                    }
                }

                MouseArea {
                    id: provM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectProvider(provBtn.modelData.id)
                }
            }
        }

        // Placeholder while detecting / when nothing is installed
        Rectangle {
            visible: root.providers.length === 0
            Layout.fillWidth: true
            implicitHeight: 32
            radius: 10
            color: Theme.bgAlt

            Text {
                anchors.centerIn: parent
                text: root.providersLoaded ? "Nenhuma IA detectada" : "Detectando IAs..."
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fgDim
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
                color: modelsProc.running ? Theme.blue : Theme.fgMuted
                RotationAnimation on rotation {
                    running: modelsProc.running
                    from: 0; to: 360; duration: 900
                    loops: Animation.Infinite
                    onStopped: parent.rotation = 0
                }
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
                text: root.activeProvider ? root.activeProvider.icon : "󰘦"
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
                        root.selectModel(mOpt.modelData.id);
                        root.modelDropdownOpen = false;
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.activeModels.length === 0
                text: root.provider === "ollama"
                    ? "Rode: ollama pull gpt-oss"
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
                                text: bubble.isUser || bubble.isError
                                    ? segItem.modelData.text
                                    : Md.renderMarkdown(segItem.modelData.text, root.themeColors)
                                textFormat: (bubble.isUser || bubble.isError) ? Text.PlainText : Text.RichText
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                lineHeight: 1.28
                                color: bubble.isError ? Theme.red : Theme.fg
                                wrapMode: Text.Wrap
                            }

                            Rectangle {
                                id: codeCard
                                visible: segItem.modelData.isCode
                                width: parent.width
                                implicitHeight: codeCol.implicitHeight + 14
                                radius: 10
                                color: Theme.bgDark
                                border.color: Theme.border
                                border.width: 1
                                clip: true

                                ColumnLayout {
                                    id: codeCol
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        top: parent.top
                                        margins: 7
                                    }
                                    spacing: 5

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

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 1
                                        color: Theme.border
                                        opacity: 0.5
                                    }

                                    Flickable {
                                        Layout.fillWidth: true
                                        implicitHeight: Math.min(260, codeRow.implicitHeight + 4)
                                        contentWidth: Math.max(width, codeRow.implicitWidth)
                                        contentHeight: codeRow.implicitHeight
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        Row {
                                            id: codeRow
                                            spacing: 10

                                            // Line numbers gutter
                                            Text {
                                                text: Md.lineNumbersFor(segItem.modelData.text)
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                lineHeight: 1.32
                                                color: Theme.fgDim
                                                horizontalAlignment: Text.AlignRight
                                            }

                                            // Syntax-highlighted code
                                            Text {
                                                text: Md.highlightCode(segItem.modelData.text, segItem.modelData.lang, root.themeColors)
                                                textFormat: Text.RichText
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                lineHeight: 1.32
                                                color: Theme.fg
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Live streaming assistant bubble (zero delegate churn!)
            footer: Item {
                width: msgList.width
                height: root.busy ? (streamBubble.implicitHeight + 10) : 0
                visible: root.busy

                Rectangle {
                    id: streamBubble
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        topMargin: 10
                    }
                    implicitHeight: streamCol.implicitHeight + 18
                    radius: 12
                    color: Theme.bgAlt
                    border.color: Theme.blue
                    border.width: 1

                    ColumnLayout {
                        id: streamCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 9
                        }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                implicitWidth: stBadge.implicitWidth + 12
                                implicitHeight: 18
                                radius: 6
                                color: Theme.blue

                                Text {
                                    id: stBadge
                                    anchors.centerIn: parent
                                    text: root.activeModelLabel + " · " + root.streamingStatus
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.bgDark
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        // Live Markdown + syntax-highlighted streaming segments!
                        Repeater {
                            model: root.streamingText.length > 0
                                ? Md.parseSegments(root.streamingText)
                                : []

                            delegate: Item {
                                id: sSeg
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: modelData.isCode ? sCodeCard.implicitHeight : sPlainTxt.implicitHeight

                                Text {
                                    id: sPlainTxt
                                    visible: !sSeg.modelData.isCode
                                    width: parent.width
                                    text: Md.renderMarkdown(sSeg.modelData.text, root.themeColors)
                                    textFormat: Text.RichText
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    lineHeight: 1.28
                                    color: Theme.fg
                                    wrapMode: Text.Wrap
                                }

                                Rectangle {
                                    id: sCodeCard
                                    visible: sSeg.modelData.isCode
                                    width: parent.width
                                    implicitHeight: sCodeCol.implicitHeight + 14
                                    radius: 10
                                    color: Theme.bgDark
                                    border.color: Theme.border
                                    border.width: 1
                                    clip: true

                                    ColumnLayout {
                                        id: sCodeCol
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            top: parent.top
                                            margins: 7
                                        }
                                        spacing: 4

                                        Text {
                                            text: sSeg.modelData.lang
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: Theme.cyan
                                        }

                                        Row {
                                            spacing: 10

                                            Text {
                                                text: Md.lineNumbersFor(sSeg.modelData.text)
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                lineHeight: 1.32
                                                color: Theme.fgDim
                                                horizontalAlignment: Text.AlignRight
                                            }

                                            Text {
                                                text: Md.highlightCode(sSeg.modelData.text, sSeg.modelData.lang, root.themeColors)
                                                textFormat: Text.RichText
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                lineHeight: 1.32
                                                color: Theme.fg
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: root.streamingText.length === 0
                            text: root.streamingStatus + "..."
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.fgDim
                        }
                    }
                }
            }

            // Empty welcome state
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
                        text: root.activeProvider ? root.activeProvider.icon : "󰚩"
                        font.family: Theme.fontFamily
                        font.pixelSize: 26
                        color: root.providerColor(root.activeProvider)
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.activeProvider
                        ? root.activeProvider.name
                        : (root.providersLoaded ? "Nenhuma IA detectada" : "Detectando IAs...")
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.activeProvider
                        ? root.activeProvider.subtitle
                        : (root.providersLoaded ? "Instale claude, codex, gemini, opencode, agy ou ollama e clique em 󰑐" : "")
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    Layout.maximumWidth: msgList.width - 20
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.fgDim
                }
            }
        }
    }

    // --- 4. QUICK SLASH CHIPS (/model /copy /clear) ---
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Text {
            visible: root.activeSessionId.length > 0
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
                    text: root.busy ? (root.streamingStatus + "...") : "Mensagem para o modelo..."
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

            // Send / Stop button
            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 9
                color: root.busy
                    ? Theme.red
                    : (chatInput.text.trim().length > 0 ? Theme.blue : Theme.surface)

                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    text: root.busy ? "󰓛" : "󰁝"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: (root.busy || chatInput.text.trim().length > 0) ? Theme.bgDark : Theme.fgDim
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.busy) {
                            root.stopGeneration();
                        } else {
                            const txt = chatInput.text;
                            chatInput.text = "";
                            root.sendPrompt(txt);
                        }
                    }
                }
            }
        }
    }
}
