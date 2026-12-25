import QtQuick

Item {
    id: root
    property var values: []
    property real maxValue: 100
    property bool autoScale: false
    property color lineColor: "#22D3EE"
    property string label: ""
    property string rightText: ""

    implicitHeight: 54
    implicitWidth: 200

    onValuesChanged: canvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        color: "#09111B"
        border.color: "#15283E"
        border.width: 1
        radius: 5

        Canvas {
            id: canvas
            anchors.fill: parent
            anchors.margins: 6
            anchors.topMargin: root.label.length > 0 ? 18 : 6

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var vals = root.values || []
                if (vals.length < 2) return

                var topVal = root.maxValue
                if (root.autoScale) {
                    topVal = 10
                    for (var k = 0; k < vals.length; k++) {
                        if (vals[k] > topVal) topVal = vals[k]
                    }
                    topVal = topVal * 1.15
                }

                // Grid line
                ctx.strokeStyle = "#16293F"
                ctx.lineWidth = 1
                ctx.beginPath()
                ctx.moveTo(0, height * 0.5)
                ctx.lineTo(width, height * 0.5)
                ctx.stroke()

                var step = width / (vals.length - 1)
                ctx.beginPath()
                for (var i = 0; i < vals.length; i++) {
                    var x = i * step
                    var norm = Math.max(0, Math.min(1, vals[i] / topVal))
                    var y = height - norm * height
                    if (i === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.strokeStyle = root.lineColor
                ctx.lineWidth = 1.6
                ctx.stroke()

                // Soft fill
                ctx.lineTo(width, height)
                ctx.lineTo(0, height)
                ctx.closePath()
                ctx.fillStyle = root.lineColor
                ctx.globalAlpha = 0.14
                ctx.fill()
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
        }

        Text {
            visible: root.label.length > 0
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 8
            anchors.topMargin: 4
            text: root.label.toUpperCase()
            color: "#6E8EAD"
            font.family: "Exo 2"
            font.pixelSize: 9
            font.letterSpacing: 1.0
        }

        Text {
            visible: root.rightText.length > 0
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 8
            anchors.topMargin: 4
            text: root.rightText
            color: root.lineColor
            font.family: "JetBrains Mono"
            font.pixelSize: 9
            font.weight: Font.Medium
        }
    }
}
