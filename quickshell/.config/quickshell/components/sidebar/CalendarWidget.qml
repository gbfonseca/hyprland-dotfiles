import QtQuick
import QtQuick.Layouts
import "../.."

ColumnLayout {
    id: root

    spacing: 8

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth() // 0..11

    readonly property var monthNames: [
        "Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho",
        "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"
    ]
    readonly property var dayHeaders: ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]

    readonly property var today: new Date()
    readonly property bool isCurrentMonth: viewYear === today.getFullYear() && viewMonth === today.getMonth()

    function prevMonth() {
        if (viewMonth === 0) {
            viewMonth = 11;
            viewYear -= 1;
        } else {
            viewMonth -= 1;
        }
    }

    function nextMonth() {
        if (viewMonth === 11) {
            viewMonth = 0;
            viewYear += 1;
        } else {
            viewMonth += 1;
        }
    }

    function goToday() {
        const now = new Date();
        viewYear = now.getFullYear();
        viewMonth = now.getMonth();
    }

    readonly property var calendarCells: {
        const cells = [];
        const firstDay = new Date(viewYear, viewMonth, 1);
        // Convert Sunday=0..Saturday=6 into Monday=0..Sunday=6
        const startOffset = (firstDay.getDay() + 6) % 7;
        const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        const daysInPrev = new Date(viewYear, viewMonth, 0).getDate();

        const nowY = today.getFullYear();
        const nowM = today.getMonth();
        const nowD = today.getDate();

        for (let i = startOffset - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, inMonth: false, isToday: false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({
                day: d,
                inMonth: true,
                isToday: (viewYear === nowY && viewMonth === nowM && d === nowD)
            });
        }
        while (cells.length < 42) {
            cells.push({ day: cells.length - (startOffset + daysInMonth) + 1, inMonth: false, isToday: false });
        }
        return cells;
    }

    // Header: Month Year + < Today >
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Text {
            text: root.monthNames[root.viewMonth] + " " + root.viewYear
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.bold: true
            color: Theme.fg
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            visible: !root.isCurrentMonth
            implicitWidth: todayLbl.implicitWidth + 12
            implicitHeight: 22
            radius: 8
            color: todayMouse.containsMouse ? Theme.surfaceHi : Theme.surface

            Text {
                id: todayLbl
                anchors.centerIn: parent
                text: "Hoje"
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                color: Theme.blue
            }

            MouseArea {
                id: todayMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.goToday()
            }
        }

        Rectangle {
            implicitWidth: 24
            implicitHeight: 24
            radius: 8
            color: prevMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

            Text {
                anchors.centerIn: parent
                text: "󰅁"
                font.family: Theme.fontFamily
                font.pixelSize: 14
                color: Theme.fgMuted
            }

            MouseArea {
                id: prevMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.prevMonth()
            }
        }

        Rectangle {
            implicitWidth: 24
            implicitHeight: 24
            radius: 8
            color: nextMouse.containsMouse ? Theme.surfaceHi : Theme.bgAlt

            Text {
                anchors.centerIn: parent
                text: "󰅂"
                font.family: Theme.fontFamily
                font.pixelSize: 14
                color: Theme.fgMuted
            }

            MouseArea {
                id: nextMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.nextMonth()
            }
        }
    }

    // Weekday headers
    GridLayout {
        Layout.fillWidth: true
        columns: 7
        columnSpacing: 2

        Repeater {
            model: root.dayHeaders

            delegate: Text {
                required property string modelData
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                color: Theme.fgDim
            }
        }
    }

    // Days grid (6 x 7)
    GridLayout {
        Layout.fillWidth: true
        columns: 7
        columnSpacing: 2
        rowSpacing: 3

        Repeater {
            model: root.calendarCells

            delegate: Item {
                id: cell
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 26

                Rectangle {
                    anchors.centerIn: parent
                    width: 26
                    height: 26
                    radius: 9
                    color: cell.modelData.isToday ? Theme.blue : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: cell.modelData.day
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: cell.modelData.isToday
                        color: cell.modelData.isToday
                            ? Theme.bgDark
                            : (cell.modelData.inMonth ? Theme.fg : Theme.fgDim)
                        opacity: cell.modelData.inMonth || cell.modelData.isToday ? 1.0 : 0.45
                    }
                }
            }
        }
    }
}
