import QtQuick
import QtQuick.Layouts
import "../theme"

// Vertical thermometer/meter bar inspired by 3BP BASEMENT LAB master temperature columns.
ColumnLayout {
    id: root
    property real value: 0
    property real minValue: 20
    property real maxValue: 95
    property string label: "CPU"
    property string unit: "°C"
    property real warnAt: 70
    property real dangerAt: 82
    property string tip: ""

    spacing: 4
    Layout.fillHeight: true
    implicitWidth: 68

    readonly property real norm: Math.max(0, Math.min(1, (value - minValue) / Math.max(1, maxValue - minValue)))
    readonly property color fillCol: value >= dangerAt ? Theme.err : (value >= warnAt ? Theme.warn : Theme.jadeGlow)

    Text {
        Layout.alignment: Qt.AlignHCenter
        text: root.label
        color: Theme.textMuted
        font.family: Theme.fontDisplay
        font.pixelSize: 9
        font.weight: Font.DemiBold
        font.letterSpacing: 1.1
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 68

        // Ruler ticks flanking the bar
        Canvas {
            id: ticks
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var steps = 8
                ctx.strokeStyle = Theme.hairline
                ctx.lineWidth = 1
                var bx = width / 2
                for (var i = 0; i <= steps; i++) {
                    var y = 4 + (height - 8) * (i / steps)
                    var major = (i % 2 === 0)
                    ctx.beginPath()
                    ctx.moveTo(bx - 16, y)
                    ctx.lineTo(bx - (major ? 9 : 12), y)
                    ctx.moveTo(bx + (major ? 9 : 12), y)
                    ctx.lineTo(bx + 16, y)
                    ctx.stroke()
                }
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
        }

        // Bar well
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            width: 12
            color: Theme.voidBg
            border.width: 1
            border.color: Theme.borderStrong

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 1
                height: Math.max(0, (parent.height - 2) * root.norm)
                color: root.fillCol
                Behavior on height { NumberAnimation { duration: 260 } }
            }
        }
    }

    Text {
        Layout.alignment: Qt.AlignHCenter
        text: root.value > 0 ? root.value.toFixed(0) + root.unit : "N/D"
        color: root.value > 0 ? root.fillCol : Theme.textDim
        font.family: Theme.fontMono
        font.pixelSize: 12
        font.weight: Font.Bold
    }

    HoverHandler { id: hover }
    HudTip {
        visible: hover.hovered && root.tip.length > 0
        text: root.tip
    }
}
