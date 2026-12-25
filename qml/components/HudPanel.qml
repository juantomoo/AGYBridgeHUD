import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    property string title: ""
    property string subtitle: ""
    property color accent: "#22D3EE"
    property int pad: 14
    default property alias content: body.data

    color: "#0D1522"
    border.color: "#1B314C"
    border.width: 1
    radius: 8
    clip: true

    implicitWidth: outerCol.implicitWidth + root.pad * 2
    implicitHeight: outerCol.implicitHeight + root.pad * 2

    // Subtle sci-fi corner brackets
    Canvas {
        anchors.fill: parent
        z: 2
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = root.accent
            ctx.globalAlpha = 0.65
            ctx.lineWidth = 1.5
            var s = 10
            var w = width
            var h = height
            // Top-left
            ctx.beginPath()
            ctx.moveTo(1, s)
            ctx.lineTo(1, 1)
            ctx.lineTo(s, 1)
            ctx.stroke()
            // Top-right
            ctx.beginPath()
            ctx.moveTo(w - s, 1)
            ctx.lineTo(w - 1, 1)
            ctx.lineTo(w - 1, s)
            ctx.stroke()
            // Bottom-right
            ctx.beginPath()
            ctx.moveTo(w - s, h - 1)
            ctx.lineTo(w - 1, h - 1)
            ctx.lineTo(w - 1, h - s)
            ctx.stroke()
            // Bottom-left
            ctx.beginPath()
            ctx.moveTo(1, h - s)
            ctx.lineTo(1, h - 1)
            ctx.lineTo(s, h - 1)
            ctx.stroke()
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
    }

    ColumnLayout {
        id: outerCol
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            visible: root.title.length > 0
            spacing: 8

            Rectangle {
                width: 4
                height: 14
                radius: 2
                color: root.accent
            }

            Text {
                text: root.title.toUpperCase()
                color: "#CBE4F9"
                font.family: "Exo 2"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.letterSpacing: 1.4
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: root.subtitle.length > 0
                text: root.subtitle
                color: "#6E8EAD"
                font.family: "JetBrains Mono"
                font.pixelSize: 10
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8
        }
    }
}
