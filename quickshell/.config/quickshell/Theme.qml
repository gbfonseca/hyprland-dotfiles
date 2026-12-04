pragma Singleton

import QtQuick

QtObject {
    // Tokyo Night Palette
    readonly property color bg:        "#1a1b26"
    readonly property color bgAlpha:   "#e61a1b26"
    readonly property color bgDark:    "#16161e"
    readonly property color bgAlt:     "#24283b"
    readonly property color surface:   "#292e42"
    readonly property color border:    "#414868"

    readonly property color fg:        "#c0caf5"
    readonly property color fgMuted:   "#a9b1d6"
    readonly property color fgDim:     "#565f89"

    readonly property color blue:      "#7aa2f7"
    readonly property color cyan:      "#7dcfff"
    readonly property color purple:    "#bb9af7"
    readonly property color green:     "#9ece6a"
    readonly property color yellow:    "#e0af68"
    readonly property color red:       "#f7768e"

    // Typography
    readonly property string fontFamily: "MesloLGS Nerd Font"
    readonly property int fontSize:      13
    readonly property int iconSize:      15

    // Bar geometry
    readonly property int barHeight:    34
    readonly property int barMarginTop: 6
    readonly property int barMarginX:   8
    readonly property int barRadius:    10
    readonly property int pillRadius:   7
    readonly property int spacing:      8
}
