pragma Singleton

import QtQuick

QtObject {
    // Tokyo Night Palette
    readonly property color bg:          "#1a1b26"
    readonly property color bgAlpha:     "#ee1a1b26"
    readonly property color bgDrawer:    "#f51a1b26"
    readonly property color bgDark:      "#16161e"
    readonly property color bgAlt:       "#24283b"
    readonly property color surface:     "#292e42"
    readonly property color surfaceHi:   "#343b58"
    readonly property color border:      "#414868"

    readonly property color fg:          "#c0caf5"
    readonly property color fgMuted:     "#a9b1d6"
    readonly property color fgDim:       "#565f89"

    readonly property color blue:        "#7aa2f7"
    readonly property color cyan:        "#7dcfff"
    readonly property color purple:      "#bb9af7"
    readonly property color green:       "#9ece6a"
    readonly property color yellow:      "#e0af68"
    readonly property color red:         "#f7768e"

    // Typography
    readonly property string fontFamily: "MesloLGS Nerd Font"
    readonly property int fontSize:      13
    readonly property int iconSize:      16

    // Vertical Caelestia-style bar geometry
    readonly property int barWidth:      44
    readonly property int barMargin:     8
    readonly property int barRadius:     16
    readonly property int pillRadius:    14
    readonly property int innerWidth:    32
    readonly property int spacing:       8
}
