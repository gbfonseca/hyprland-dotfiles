import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../.."

ColumnLayout {
    id: root

    spacing: 8

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/dotfiles-theme"
    readonly property string todoPath: stateDir + "/todos.json"
    property var items: []

    function loadTodos() {
        try {
            const raw = todoFile.text();
            if (!raw || raw.trim().length === 0) return;
            const parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) items = parsed;
        } catch (e) {
            // ignore missing file
        }
    }

    function saveTodos() {
        const jsonStr = JSON.stringify(items, null, 2) + "\n";
        saveProc.command = [
            "sh", "-c",
            "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/todos.json\"",
            "sh", stateDir, jsonStr
        ];
        saveProc.running = false;
        saveProc.running = true;
    }

    function addTodo(text) {
        const t = text.trim();
        if (t.length === 0) return;
        items = [{ id: Date.now(), text: t, done: false }].concat(items);
        saveTodos();
    }

    function toggleTodo(idx) {
        const copy = items.slice();
        if (!copy[idx]) return;
        copy[idx] = { id: copy[idx].id, text: copy[idx].text, done: !copy[idx].done };
        items = copy;
        saveTodos();
    }

    function removeTodo(idx) {
        const copy = items.slice();
        copy.splice(idx, 1);
        items = copy;
        saveTodos();
    }

    function clearDone() {
        items = items.filter(it => !it.done);
        saveTodos();
    }

    FileView {
        id: todoFile
        path: root.todoPath
        blockLoading: true
        onLoaded: root.loadTodos()
    }

    Process {
        id: saveProc
        running: false
    }

    Component.onCompleted: loadTodos()

    // Add task input row
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 32
            radius: 10
            color: Theme.bgAlt
            border.color: todoInput.activeFocus ? Theme.blue : Theme.border
            border.width: 1

            Text {
                anchors {
                    left: parent.left
                    leftMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                visible: todoInput.text.length === 0
                text: "Nova tarefa..."
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fgDim
            }

            TextInput {
                id: todoInput
                anchors {
                    fill: parent
                    leftMargin: 10
                    rightMargin: 10
                }
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.fg
                clip: true

                Keys.onReturnPressed: {
                    root.addTodo(text);
                    text = "";
                }
                Keys.onEnterPressed: {
                    root.addTodo(text);
                    text = "";
                }
            }
        }

        Rectangle {
            implicitWidth: 32
            implicitHeight: 32
            radius: 10
            color: addMouse.containsMouse ? Theme.purple : Theme.blue

            Text {
                anchors.centerIn: parent
                text: "󰐕"
                font.family: Theme.fontFamily
                font.pixelSize: 16
                color: Theme.bgDark
            }

            MouseArea {
                id: addMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.addTodo(todoInput.text);
                    todoInput.text = "";
                }
            }
        }
    }

    // Tasks list
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: 168
        clip: true
        spacing: 5
        boundsBehavior: Flickable.StopAtBounds
        model: root.items

        delegate: Rectangle {
            id: taskRow
            required property var modelData
            required property int index

            width: ListView.view.width
            height: 32
            radius: 9
            color: Theme.bgAlt

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    text: taskRow.modelData.done ? "󰄲" : "󰄱"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: taskRow.modelData.done ? Theme.green : Theme.fgDim

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleTodo(taskRow.index)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: taskRow.modelData.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.strikeout: taskRow.modelData.done
                    color: taskRow.modelData.done ? Theme.fgDim : Theme.fg
                    elide: Text.ElideRight

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleTodo(taskRow.index)
                    }
                }

                Text {
                    text: "󰅖"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: delMouse.containsMouse ? Theme.red : Theme.fgDim

                    MouseArea {
                        id: delMouse
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.removeTodo(taskRow.index)
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: root.items.length === 0
            text: "Nenhuma tarefa pendente"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: Theme.fgDim
        }
    }

    // Clear completed row
    RowLayout {
        Layout.fillWidth: true
        visible: root.items.some(it => it.done)

        Item { Layout.fillWidth: true }

        Text {
            text: "Limpar concluídas"
            font.family: Theme.fontFamily
            font.pixelSize: 10
            font.bold: true
            color: Theme.red

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.clearDone()
            }
        }
    }
}
