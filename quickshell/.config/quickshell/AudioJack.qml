import QtQuick
import Quickshell
import Quickshell.Io

// Plugar/desplugar o fone troca saída e microfone (ver scripts/jack-watch.py).
Scope {
    id: root

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/jack-watch.py"

    Process {
        id: proc
        running: true
        command: ["python3", root.script]
        stdout: SplitParser { onRead: (line) => console.log("[jack] " + line) }
        // Saída 0 = nenhuma placa com jack analógico; não vale reiniciar.
        onExited: (code) => { if (code !== 0) restartTimer.start(); }
    }

    Timer {
        id: restartTimer
        interval: 5000
        onTriggered: proc.running = true
    }
}
