import QtQuick
import "../theme"

// Sharp brutalist Silo/3BP tactile button with optional inverted active state.
Rectangle {
    id: root
    property string text: ""
    property string badge: ""
    property color accent: Theme.jadeGlow
    property bool active: false
    property bool danger: false
    property bool muted: false
    property bool invertedActive: false
    property int fontSize: 11

    signal clicked()

    implicitHeight: 32
    implicitWidth: Math.max(76, labelRow.implicitWidth + 22)
    radius: 1
    opacity: muted ? 0.40 : 1.0

    readonly property color effectiveAccent: danger ? Theme.err : Theme.calmAccent(accent)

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

    // Left edge precision stripe on active non-inverted buttons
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
        spacing: 6

        Text {
            visible: root.badge.length > 0
            text: root.badge
            color: (root.invertedActive && root.active) ? Theme.textInvert : root.effectiveAccent
            font.family: Theme.fontMono
            font.pixelSize: Math.max(8, root.fontSize - 1)
            font.weight: Font.Bold
        }

        Text {
            text: root.text
            color: {
                if (root.invertedActive && root.active) return Theme.textInvert
                if (root.danger) return Theme.errBright
                if (root.active) return Theme.textBright
                return Theme.textSoft
            }
            font.family: Theme.fontDisplay
            font.pixelSize: root.fontSize
            font.weight: (root.active || root.danger) ? Font.DemiBold : Font.Medium
            font.letterSpacing: 0.5
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.muted ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: if (!root.muted) root.clicked()
    }
}
