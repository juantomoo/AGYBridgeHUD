import QtQuick
import "../theme"

// Precision oscilloscope trace inspired by 3BP BASEMENT LAB waveform monitors.
Item {
    id: root
    property var values: []
    property real maxValue: 100
    property bool autoScale: false
    property color lineColor: Theme.jadeGlow
    property string label: ""
    property string rightText: ""
    property string tip: ""

    readonly property color effColor: Theme.calmAccent(lineColor)

    implicitHeight: 56
    implicitWidth: 200

    onValuesChanged: canvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        color: Theme.voidBg
        border.color: Theme.border
        border.width: 1
        radius: 0

        Canvas {
            id: canvas
            anchors.fill: parent
            anchors.margins: 6
            anchors.topMargin: root.label.length > 0 ? 18 : 6

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var vals = root.values || []

                // Hairline calibration grid (always visible even before data arrives)
                ctx.strokeStyle = Theme.surface
                ctx.lineWidth = 1
                ctx.beginPath()
                ctx.moveTo(0, height * 0.25); ctx.lineTo(width, height * 0.25)
                ctx.moveTo(0, height * 0.50); ctx.lineTo(width, height * 0.50)
                ctx.moveTo(0, height * 0.75); ctx.lineTo(width, height * 0.75)
                for (var vx = 1; vx < 6; vx++) {
                    var gx = width * (vx / 6)
                    ctx.moveTo(gx, 0); ctx.lineTo(gx, height)
                }
                ctx.stroke()

                if (vals.length < 2) return

                var topVal = root.maxValue
                if (root.autoScale) {
                    topVal = 10
                    for (var k = 0; k < vals.length; k++) {
                        if (vals[k] > topVal) topVal = vals[k]
                    }
                    topVal = topVal * 1.15
                }

                var step = width / (vals.length - 1)
                ctx.beginPath()
                for (var i = 0; i < vals.length; i++) {
                    var x = i * step
                    var norm = Math.max(0, Math.min(1, vals[i] / topVal))
                    var y = height - norm * height
                    if (i === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.strokeStyle = root.effColor
                ctx.lineWidth = 1.4
                ctx.stroke()

                // Soft under-trace wash
                ctx.lineTo(width, height)
                ctx.lineTo(0, height)
                ctx.closePath()
                ctx.fillStyle = root.effColor
                ctx.globalAlpha = 0.12
                ctx.fill()
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
        }

        // Top-left header label
        Text {
            visible: root.label.length > 0
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 7
            anchors.topMargin: 4
            text: root.label.toUpperCase()
            color: Theme.textMuted
            font.family: Theme.fontDisplay
            font.pixelSize: 8
            font.weight: Font.DemiBold
            font.letterSpacing: 1.2
        }

        // Top-right numeric readout
        Text {
            visible: root.rightText.length > 0
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 7
            anchors.topMargin: 4
            text: root.rightText
            color: root.effColor
            font.family: Theme.fontMono
            font.pixelSize: 9
            font.weight: Font.Medium
        }
    }

    HoverHandler { id: hover }
    HudTip {
        visible: hover.hovered && root.tip.length > 0
        text: root.tip
    }
}
