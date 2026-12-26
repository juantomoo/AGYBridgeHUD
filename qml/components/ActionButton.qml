import QtQuick
import "../theme"

// Sharp brutalist Silo/3BP tactile button with optional vector icon & inverted active state.
Rectangle {
    id: root
    property string text: ""
    property string badge: ""
    property string iconName: ""
    property int iconSize: 14
    property bool iconOnly: false
    property color accent: Theme.jadeGlow
    property bool active: false
    property bool danger: false
    property bool muted: false
    property bool invertedActive: false
    property int fontSize: 11
    property string tip: ""

    signal clicked()

    implicitHeight: 32
    implicitWidth: iconOnly ? 32 : Math.max(64, labelRow.implicitWidth + 22)
    radius: 1
    opacity: muted ? 0.40 : 1.0

    readonly property color effectiveAccent: danger ? Theme.err : Theme.calmAccent(accent)
    readonly property color contentColor: {
        if (invertedActive && active) return Theme.textInvert
        if (danger) return Theme.errBright
        if (active) return Theme.textBright
        return Theme.textSoft
    }

    color: {
        if (invertedActive && active) return Theme.text
        if (mouse.pressed) return Qt.rgba(effectiveAccent.r, effectiveAccent.g, effectiveAccent.b, 0.30)
        if (active) return Qt.rgba(effectiveAccent.r, effectiveAccent.g, effectiveAccent.b, 0.18)
        if (mouse.containsMouse) return Theme.surfaceAlt
        return Theme.surface
    }
    border.width: 1
    border.color: {
        if (invertedActive && active) return Theme.text
        if (active || mouse.containsMouse) return effectiveAccent
        if (danger) return Qt.rgba(Theme.err.r, Theme.err.g, Theme.err.b, 0.58)
        return Theme.borderStrong
    }

    Behavior on color { ColorAnimation { duration: 110 } }
    Behavior on border.color { ColorAnimation { duration: 110 } }

    Rectangle {
        visible: root.active && !root.invertedActive
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 2
        color: root.effectiveAccent
    }

    Row {
        id: labelRow
        anchors.centerIn: parent
        spacing: root.iconOnly ? 0 : 6

        HudIcon {
            visible: root.iconName.length > 0
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            width: root.iconSize
            height: root.iconSize
            color: (root.invertedActive && root.active)
                   ? Theme.textInvert
                   : ((root.active || root.danger) ? root.effectiveAccent : (mouse.containsMouse ? Theme.textBright : Theme.textMuted))
        }

        Text {
            visible: !root.iconOnly && root.badge.length > 0 && root.iconName.length === 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.badge
            color: (root.invertedActive && root.active) ? Theme.textInvert : root.effectiveAccent
            font.family: Theme.fontMono
            font.pixelSize: Math.max(8, root.fontSize - 1)
            font.weight: Font.Bold
        }

        Text {
            visible: !root.iconOnly && root.text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.contentColor
            font.family: Theme.fontDisplay
            font.pixelSize: root.fontSize
            font.weight: (root.active || root.danger) ? Font.DemiBold : Font.Medium
            font.letterSpacing: 0.6
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.muted ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: if (!root.muted) root.clicked()
    }

    HudTip {
        visible: root.tip.length > 0 && mouse.containsMouse
        text: root.tip
    }
}
