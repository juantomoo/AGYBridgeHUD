import QtQuick
import "../theme"

// Segmented radial cryo dial inspired by 3BP BASEMENT LAB master temperature gauges.
// Scales typography, tick ring, and bar thickness dynamically to showcase large focused stages.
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
    property string tip: ""

    implicitWidth: 140
    implicitHeight: 140

    readonly property real dialSize: Math.max(64, Math.min(width, height))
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
        width: root.dialSize
        height: root.dialSize
        anchors.centerIn: parent

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var d = Math.min(width, height)
            var cx = width / 2
            var cy = height / 2
            var outerR = d * 0.46
            var segLen = Math.max(7, d * 0.088)
            var segOuter = outerR - Math.max(5, d * 0.045)
            var segInner = segOuter - segLen
            var innerRing = segInner - Math.max(5, d * 0.04)

            var start = Math.PI * 0.75
            var sweep = Math.PI * 1.5
            var segments = d >= 180 ? 44 : 32
            var filled = Math.round(root.norm * segments)

            // Outer calibration hairline
            ctx.beginPath()
            ctx.arc(cx, cy, outerR, start, start + sweep, false)
            ctx.strokeStyle = Theme.borderStrong
            ctx.lineWidth = 1.2
            ctx.stroke()

            // Major calibration marks
            for (var t = 0; t <= 8; t++) {
                var ta = start + sweep * (t / 8)
                var r0 = outerR - (t % 2 === 0 ? 3 : 1.5)
                var r1 = outerR + (t % 2 === 0 ? 3 : 1.5)
                ctx.beginPath()
                ctx.moveTo(cx + r0 * Math.cos(ta), cy + r0 * Math.sin(ta))
                ctx.lineTo(cx + r1 * Math.cos(ta), cy + r1 * Math.sin(ta))
                ctx.lineWidth = t % 2 === 0 ? 1.8 : 1.0
                ctx.strokeStyle = (t / 8 <= root.norm + 0.02) ? root.activeColor : Theme.hairline
                ctx.stroke()
            }

            // Segmented radial cryo bars
            var barW = Math.max(2.2, d * 0.021)
            for (var i = 0; i < segments; i++) {
                var frac = i / Math.max(1, segments - 1)
                var ang = start + frac * sweep
                var cosA = Math.cos(ang)
                var sinA = Math.sin(ang)
                ctx.beginPath()
                ctx.moveTo(cx + segInner * cosA, cy + segInner * sinA)
                ctx.lineTo(cx + segOuter * cosA, cy + segOuter * sinA)
                ctx.lineWidth = barW
                ctx.strokeStyle = i < filled ? root.activeColor : Theme.surfaceAlt
                ctx.stroke()
            }

            // Recessed inner disc with subtle rim
            ctx.beginPath()
            ctx.arc(cx, cy, innerRing, 0, Math.PI * 2, false)
            ctx.fillStyle = Theme.voidBg
            ctx.fill()
            ctx.strokeStyle = Theme.borderStrong
            ctx.lineWidth = 1.2
            ctx.stroke()

            // Subtle inner dashed tick ring on large dials
            if (d >= 165) {
                ctx.beginPath()
                ctx.setLineDash([2, 6])
                ctx.arc(cx, cy, innerRing - 7, start, start + sweep, false)
                ctx.strokeStyle = Theme.borderStrong
                ctx.lineWidth = 1
                ctx.stroke()
                ctx.setLineDash([])
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 2
        spacing: root.dialSize >= 180 ? 4 : 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.valueText
            color: Theme.textBright
            font.family: Theme.fontMono
            font.pixelSize: Math.round(Math.max(14, Math.min(34, root.dialSize * 0.16)))
            font.weight: Font.Bold
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.label.toUpperCase()
            color: root.activeColor
            font.family: Theme.fontDisplay
            font.pixelSize: Math.round(Math.max(8, Math.min(13, root.dialSize * 0.062)))
            font.weight: Font.DemiBold
            font.letterSpacing: 1.5
        }

        Text {
            visible: root.subText.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.subText
            color: Theme.textMuted
            font.family: Theme.fontMono
            font.pixelSize: Math.round(Math.max(8, Math.min(12, root.dialSize * 0.055)))
        }
    }

    HoverHandler { id: hover }
    HudTip {
        visible: hover.hovered && root.tip.length > 0
        text: root.tip
    }
}
