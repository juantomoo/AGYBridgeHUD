import QtQuick
import "../theme"

// Segmented radial cryo dial inspired by 3BP BASEMENT LAB master temperature gauges.
Item {
    id: root
    property real value: 0
    property real maxValue: 100
    property string label: ""
    property string valueText: Math.round(value) + "%"
    property string subText: ""
    property color accent: Theme.jadeGlow
    property color warnColor: Theme.warn
    property color dangerColor: Theme.err
    property bool invertWarning: false

    implicitWidth: 112
    implicitHeight: 114

    readonly property color effAccent: Theme.calmAccent(accent)
    readonly property real norm: Math.max(0, Math.min(1, maxValue > 0 ? value / maxValue : 0))
    readonly property color activeColor: {
        if (invertWarning) {
            if (norm <= 0.15) return dangerColor
            if (norm <= 0.30) return warnColor
            return effAccent
        } else {
            if (norm >= 0.90) return dangerColor
            if (norm >= 0.75) return warnColor
            return effAccent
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
            var outerR = Math.min(cx, cy) - 4
            var segOuter = outerR - 6
            var segInner = segOuter - 8
            var innerRing = segInner - 5

            var start = Math.PI * 0.75
            var sweep = Math.PI * 1.5
            var segments = 32
            var filled = Math.round(root.norm * segments)

            // Outer hairline calibration arc
            ctx.beginPath()
            ctx.arc(cx, cy, outerR, start, start + sweep, false)
            ctx.strokeStyle = Theme.borderStrong
            ctx.lineWidth = 1
            ctx.stroke()

            // Degree calibration ticks (9 major dots)
            for (var t = 0; t <= 8; t++) {
                var ta = start + sweep * (t / 8)
                var tx = cx + (outerR + 0.5) * Math.cos(ta)
                var ty = cy + (outerR + 0.5) * Math.sin(ta)
                ctx.fillStyle = (t / 8 <= root.norm + 0.02) ? root.activeColor : Theme.hairline
                ctx.fillRect(tx - 1, ty - 1, 2, 2)
            }

            // Segmented radial bars (iconic 3BP cryo gauge)
            for (var i = 0; i < segments; i++) {
                var frac = i / Math.max(1, segments - 1)
                var ang = start + frac * sweep
                var cosA = Math.cos(ang)
                var sinA = Math.sin(ang)
                ctx.beginPath()
                ctx.moveTo(cx + segInner * cosA, cy + segInner * sinA)
                ctx.lineTo(cx + segOuter * cosA, cy + segOuter * sinA)
                ctx.lineWidth = 2.4
                ctx.strokeStyle = i < filled ? root.activeColor : Theme.surfaceAlt
                ctx.stroke()
            }

            // Recessed inner disc
            ctx.beginPath()
            ctx.arc(cx, cy, innerRing, 0, Math.PI * 2, false)
            ctx.fillStyle = Theme.voidBg
            ctx.fill()
            ctx.strokeStyle = Theme.borderStrong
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
            color: Theme.textBright
            font.family: Theme.fontMono
            font.pixelSize: 15
            font.weight: Font.Bold
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.label.toUpperCase()
            color: root.activeColor
            font.family: Theme.fontDisplay
            font.pixelSize: 8
            font.weight: Font.DemiBold
            font.letterSpacing: 1.3
        }

        Text {
            visible: root.subText.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.subText
            color: Theme.textDim
            font.family: Theme.fontMono
            font.pixelSize: 8
        }
    }
}
