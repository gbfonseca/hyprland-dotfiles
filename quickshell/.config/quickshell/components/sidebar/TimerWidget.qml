import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../.."

ColumnLayout {
    id: root

    spacing: 10

    property int totalSeconds: 300
    property int remainingSeconds: 300
    property bool running: false

    readonly property var presets: [
        { label: "1m",  secs: 60 },
        { label: "5m",  secs: 300 },
        { label: "15m", secs: 900 },
        { label: "25m", secs: 1500 }
    ]

    function formatTime(secs) {
        const m = Math.floor(secs / 60);
        const s = secs % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    function selectPreset(secs) {
        running = false;
        totalSeconds = secs;
        remainingSeconds = secs;
    }

    Timer {
        interval: 1000
        running: root.running
        repeat: true
        onTriggered: {
            if (root.remainingSeconds > 0) {
                root.remainingSeconds -= 1;
            }
            if (root.remainingSeconds === 0) {
                root.running = false;
                doneNotify.running = false;
                doneNotify.running = true;
            }
        }
    }

    Process {
        id: doneNotify
        running: false
        command: ["notify-send", "-u", "critical", "Timer", "Tempo esgotado!"]
    }

    // Preset pills
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: root.presets

            delegate: Rectangle {
                id: pBtn
                required property var modelData
                readonly property bool isCurrent: root.totalSeconds === modelData.secs

                Layout.fillWidth: true
                implicitHeight: 28
                radius: 9
                color: isCurrent
                    ? Theme.surfaceHi
                    : (pMouse.containsMouse ? Theme.surface : Theme.bgAlt)
                border.color: isCurrent ? Theme.blue : Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: pBtn.modelData.label
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: pBtn.isCurrent
                    color: pBtn.isCurrent ? Theme.blue : Theme.fgMuted
                }

                MouseArea {
                    id: pMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectPreset(pBtn.modelData.secs)
                }
            }
        }
    }

    // Big readout
    Text {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 8
        Layout.bottomMargin: 4
        text: root.formatTime(root.remainingSeconds)
        font.family: Theme.fontFamily
        font.pixelSize: 38
        font.bold: true
        color: root.running ? Theme.blue : Theme.fg
    }

    // Progress bar
    Rectangle {
        Layout.fillWidth: true
        height: 6
        radius: 3
        color: Theme.surface
        clip: true

        Rectangle {
            readonly property real frac: root.totalSeconds > 0 ? (root.remainingSeconds / root.totalSeconds) : 0
            width: parent.width * frac
            height: parent.height
            radius: 3
            color: root.running ? Theme.blue : Theme.purple

            Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        }
    }

    // Controls: Play/Pause + Reset
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 36
            radius: 12
            color: playMouse.containsMouse ? Theme.purple : Theme.blue

            Text {
                anchors.centerIn: parent
                text: root.running ? "󰏤 Pausar" : "󰐊 Iniciar"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: true
                color: Theme.bgDark
            }

            MouseArea {
                id: playMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.remainingSeconds === 0) root.remainingSeconds = root.totalSeconds;
                    root.running = !root.running;
                }
            }
        }

        Rectangle {
            implicitWidth: 88
            implicitHeight: 36
            radius: 12
            color: rstMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt
            border.color: Theme.border
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "󰑐 Reset"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fgMuted
            }

            MouseArea {
                id: rstMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.running = false;
                    root.remainingSeconds = root.totalSeconds;
                }
            }
        }
    }
}
