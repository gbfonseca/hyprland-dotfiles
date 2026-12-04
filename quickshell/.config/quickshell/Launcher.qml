import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Scope {
    id: root

    property bool isOpen: false
    property real openProgress: 0.0
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property string query: ""

    signal opened()

    function resolveFocusedScreen() {
        const focused = Hyprland.focusedMonitor;
        if (focused) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === focused.name) {
                    return Quickshell.screens[i];
                }
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    function open() {
        targetScreen = resolveFocusedScreen();
        query = "";
        searchInput.text = "";
        appList.currentIndex = 0;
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
        if (isOpen) {
            close();
        } else {
            open();
        }
    }

    function launchSelected() {
        if (filteredApps.length === 0) return;
        const idx = Math.max(0, Math.min(appList.currentIndex, filteredApps.length - 1));
        const app = filteredApps[idx];
        if (app) {
            app.execute();
            close();
        }
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "openProgress"
        to: 1.0
        duration: 300
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "openProgress"
        to: 0.0
        duration: 180
        easing.type: Easing.InCubic
    }

    readonly property var filteredApps: {
        const q = root.query.toLowerCase().trim();
        const all = DesktopEntries.applications.values;
        const results = [];

        for (let i = 0; i < all.length; i++) {
            const app = all[i];
            if (!app || app.noDisplay) continue;

            const name = (app.name || "").toLowerCase();
            const generic = (app.genericName || "").toLowerCase();
            const comment = (app.comment || "").toLowerCase();
            const id = (app.id || "").toLowerCase();

            if (q.length === 0) {
                results.push({ app: app, score: 1 });
                continue;
            }

            if (name.startsWith(q)) {
                results.push({ app: app, score: 0 });
            } else if (name.includes(q)) {
                results.push({ app: app, score: 1 });
            } else if (generic.includes(q) || id.includes(q)) {
                results.push({ app: app, score: 2 });
            } else if (comment.includes(q)) {
                results.push({ app: app, score: 3 });
            }
        }

        results.sort((a, b) => {
            if (a.score !== b.score) return a.score - b.score;
            return (a.app.name || "").localeCompare(b.app.name || "");
        });

        return results.map(r => r.app);
    }

    Timer {
        id: focusTimer
        interval: 25
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    PanelWindow {
        id: overlay
        screen: root.targetScreen
        visible: root.isOpen || root.openProgress > 0.001

        WlrLayershell.namespace: "quickshell:launcher"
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

        // Dim backdrop — fades cleanly with openProgress
        Rectangle {
            anchors.fill: parent
            color: "#6616161e"
            opacity: root.openProgress

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        // Caelestia-style bottom-centered morphing drawer
        Rectangle {
            id: drawer
            readonly property int rowHeight: Config.launcherShowDescriptions ? 52 : 42
            readonly property int visibleRows: Math.min(Config.launcherMaxRows, Math.max(1, root.filteredApps.length))

            width: Config.launcherWidth
            height: visibleRows * (rowHeight + 4) + 78

            anchors {
                bottom: parent.bottom
                bottomMargin: 12
                horizontalCenter: parent.horizontalCenter
            }

            radius: 22
            color: Theme.bgDrawer
            border.color: Theme.border
            border.width: 1
            clip: true

            opacity: Math.min(1.0, root.openProgress * 1.45)
            scale: 0.93 + 0.07 * root.openProgress
            transformOrigin: Item.Bottom

            transform: Translate {
                y: (1.0 - root.openProgress) * 90
            }

            Behavior on height {
                NumberAnimation { duration: 240; easing.type: Easing.OutExpo }
            }

            Behavior on width {
                NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
            }

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on border.color { ColorAnimation { duration: 160 } }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Application results list with Caelestia sliding highlight
                ListView {
                    id: appList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    currentIndex: 0
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.filteredApps

                    highlightFollowsCurrentItem: true
                    highlightMoveDuration: 190
                    highlightMoveVelocity: -1

                    highlight: Rectangle {
                        visible: root.filteredApps.length > 0
                        radius: 12
                        color: Theme.surface

                        Rectangle {
                            anchors {
                                left: parent.left
                                leftMargin: 4
                                verticalCenter: parent.verticalCenter
                            }
                            width: 3
                            height: parent.height * 0.48
                            radius: 2
                            color: Theme.blue
                        }
                    }

                    onModelChanged: {
                        currentIndex = 0;
                    }

                    delegate: Item {
                        id: rowItem
                        required property var modelData
                        required property int index

                        readonly property bool isCurrent: index === appList.currentIndex
                        readonly property bool isHovered: rowMouse.containsMouse
                        readonly property string iconSource: modelData && modelData.icon
                            ? Quickshell.iconPath(modelData.icon, true)
                            : ""

                        width: appList.width
                        height: drawer.rowHeight

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: (!rowItem.isCurrent && rowItem.isHovered) ? Theme.bgAlt : "transparent"

                            Behavior on color { ColorAnimation { duration: 100 } }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 12

                            Item {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28

                                IconImage {
                                    anchors.centerIn: parent
                                    width: 26
                                    height: 26
                                    visible: rowItem.iconSource.length > 0
                                    source: rowItem.iconSource
                                    scale: rowItem.isCurrent ? 1.08 : 1.0

                                    Behavior on scale {
                                        NumberAnimation { duration: 160; easing.type: Easing.OutBack }
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: rowItem.iconSource.length === 0
                                    text: "󰣆"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 20
                                    color: Theme.blue
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.modelData ? rowItem.modelData.name : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    font.bold: rowItem.isCurrent
                                    color: rowItem.isCurrent ? Theme.fg : Theme.fgMuted
                                    elide: Text.ElideRight

                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: Config.launcherShowDescriptions && text.length > 0
                                    text: rowItem.modelData
                                        ? (rowItem.modelData.comment || rowItem.modelData.genericName || "")
                                        : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.fgDim
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: appList.currentIndex = rowItem.index
                            onClicked: {
                                appList.currentIndex = rowItem.index;
                                root.launchSelected();
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.filteredApps.length === 0
                        text: "Nenhum aplicativo encontrado"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: Theme.fgDim
                    }
                }

                // Bottom Search Pill (Caelestia signature layout)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 22
                    color: Theme.bgAlt
                    border.color: searchInput.activeFocus ? Theme.blue : Theme.border
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            text: "󰍉"
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            color: Theme.blue
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: searchInput.text.length === 0
                                text: "Pesquisar aplicativos..."
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: Theme.fgDim
                            }

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: Theme.fg
                                selectionColor: Theme.blue
                                selectedTextColor: Theme.bgDark
                                clip: true

                                onTextChanged: {
                                    root.query = text;
                                    appList.currentIndex = 0;
                                }

                                Keys.onEscapePressed: root.close()
                                Keys.onReturnPressed: root.launchSelected()
                                Keys.onEnterPressed: root.launchSelected()

                                Keys.onDownPressed: {
                                    if (root.filteredApps.length === 0) return;
                                    appList.currentIndex = (appList.currentIndex + 1) % root.filteredApps.length;
                                    appList.positionViewAtIndex(appList.currentIndex, ListView.Contain);
                                }

                                Keys.onUpPressed: {
                                    if (root.filteredApps.length === 0) return;
                                    appList.currentIndex = (appList.currentIndex - 1 + root.filteredApps.length) % root.filteredApps.length;
                                    appList.positionViewAtIndex(appList.currentIndex, ListView.Contain);
                                }

                                Keys.onTabPressed: {
                                    if (root.filteredApps.length === 0) return;
                                    appList.currentIndex = (appList.currentIndex + 1) % root.filteredApps.length;
                                    appList.positionViewAtIndex(appList.currentIndex, ListView.Contain);
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: countText.implicitWidth + 12
                            implicitHeight: 22
                            radius: 11
                            color: Theme.surface

                            Text {
                                id: countText
                                anchors.centerIn: parent
                                text: root.filteredApps.length
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fgMuted
                            }
                        }
                    }
                }
            }
        }
    }
}
