import QtQuick

Rectangle {
    id: root
    property string text: ""
    property string badge: ""
    property color accent: "#22D3EE"
    property bool active: false
    property bool danger: false
    property bool muted: false
    property int fontSize: 11

    signal clicked()

    implicitHeight: 34
    implicitWidth: Math.max(88, labelRow.implicitWidth + 24)
    radius: 6
    opacity: muted ? 0.45 : 1.0

    readonly property color effectiveAccent: danger ? "#F43F5E" : accent

    color: {
        if (mouse.pressed) return Qt.rgba(effectiveAccent.r, effectiveAccent.g, effectiveAccent.b, 0.28)
        if (active) return Qt.rgba(effectiveAccent.r, effectiveAccent.g, effectiveAccent.b, 0.20)
        if (mouse.containsMouse) return Qt.rgba(effectiveAccent.r, effectiveAccent.g, effectiveAccent.b, 0.12)
        return "#101B2C"
    }
    border.width: 1
    border.color: (active || mouse.containsMouse || danger) ? effectiveAccent : "#1E3550"

    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on border.color { ColorAnimation { duration: 120 } }

    Row {
        id: labelRow
        anchors.centerIn: parent
        spacing: 7

        Text {
            visible: root.badge.length > 0
            text: root.badge
            color: root.effectiveAccent
            font.family: "JetBrains Mono"
            font.pixelSize: root.fontSize - 1
            font.weight: Font.Bold
        }

        Text {
            text: root.text
            color: root.danger ? "#FFE4E8" : (root.active ? "#F0F9FF" : "#CBE0F5")
            font.family: "Noto Sans"
            font.pixelSize: root.fontSize
            font.weight: (root.active || root.danger) ? Font.DemiBold : Font.Normal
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
