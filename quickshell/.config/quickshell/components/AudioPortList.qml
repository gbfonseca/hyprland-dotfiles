import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: portList
    required property var node
    required property var settings
    required property color accent
    readonly property var info: node ? portList.settings.audioPorts[node.name] || null : null
    readonly property var ports: info ? info.ports : []

    visible: ports.length > 1
    Layout.fillWidth: true
    spacing: 4

    Repeater {
        model: portList.ports

        delegate: Rectangle {
            id: portRow
            required property var modelData
            readonly property bool active: portList.info !== null && portList.info.active === modelData.name

            Layout.fillWidth: true
            implicitHeight: 30
            radius: 8
            color: active || portM.containsMouse ? Theme.bgAlt : "transparent"
            border.color: active ? portList.accent : "transparent"
            border.width: 1

            Behavior on color { ColorAnimation { duration: 120 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: portList.settings.portIcon(portRow.modelData.name)
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    color: portRow.active ? portList.accent : Theme.fgDim
                }

                Text {
                    Layout.fillWidth: true
                    text: portList.settings.portLabel(portRow.modelData)
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: portRow.active
                    color: portRow.active ? Theme.fg : Theme.fgMuted
                    elide: Text.ElideRight
                }

                Text {
                    visible: portRow.modelData.availability === "available"
                    text: "conectado"
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                    color: Theme.fgDim
                }

                Text {
                    visible: portRow.active
                    text: "󰄬"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: portList.accent
                }
            }

            MouseArea {
                id: portM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: portList.settings.setAudioPort(portList.node, portRow.modelData.name)
            }
        }
    }
}
