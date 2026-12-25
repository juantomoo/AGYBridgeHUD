import QtQuick

Item {
    id: root
    property real value: 0
    property real maxValue: 100
    property string label: ""
    property string valueText: Math.round(value) + "%"
    property string subText: ""
    property color accent: "#22D3EE"
    property color warnColor: "#F59E0B"
    property color dangerColor: "#F43F5E"
    property bool invertWarning: false

    implicitWidth: 108
    implicitHeight: 112

    readonly property real norm: Math.max(0, Math.min(1, maxValue > 0 ? value / maxValue : 0))
    readonly property color activeColor: {
        if (invertWarning) {
            if (norm <= 0.15) return dangerColor
            if (norm <= 0.30) return warnColor
            return accent
        } else {
            if (norm >= 0.90) return dangerColor
            if (norm >= 0.75) return warnColor
            return accent
        }
    }

    onNormChanged: canvas.requestPaint()
    onActiveColorChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        width: Math.min(root.width, root.height)
        height: width
        anchors.centerIn: parent

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2
            var cy = height / 2
            var r = Math.min(cx, cy) - 9
            var start = Math.PI * 0.75
            var sweep = Math.PI * 1.5

            // Background track
            ctx.beginPath()
            ctx.arc(cx, cy, r, start, start + sweep, false)
            ctx.strokeStyle = "#172A40"
            ctx.lineWidth = 7
            ctx.lineCap = "round"
            ctx.stroke()

            // Active arc
            if (root.norm > 0.005) {
                ctx.beginPath()
                ctx.arc(cx, cy, r, start, start + sweep * root.norm, false)
                ctx.strokeStyle = root.activeColor
                ctx.lineWidth = 7
                ctx.lineCap = "round"
                ctx.stroke()
            }

            // Inner hairline ring
            ctx.beginPath()
            ctx.arc(cx, cy, r - 9, start, start + sweep, false)
            ctx.strokeStyle = "#122337"
            ctx.lineWidth = 1
            ctx.stroke()
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 2
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.valueText
            color: "#EAF4FF"
            font.family: "JetBrains Mono"
            font.pixelSize: 16
            font.weight: Font.Bold
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.label.toUpperCase()
            color: root.activeColor
            font.family: "Exo 2"
            font.pixelSize: 9
            font.weight: Font.DemiBold
            font.letterSpacing: 1.1
        }

        Text {
            visible: root.subText.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.subText
            color: "#6E8EAD"
            font.family: "JetBrains Mono"
            font.pixelSize: 9
        }
    }
}
