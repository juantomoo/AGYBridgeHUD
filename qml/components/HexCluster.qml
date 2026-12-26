import QtQuick
import "../theme"

// Inspired by Silo S3 LOOKDEV "Level Monitor" + 3BP BASEMENT LAB hexagonal node cluster.
Item {
    id: root
    property real cpuPct: 0
    property real ramPct: 0
    property real diskPct: 0
    property real cpuTemp: 0
    property bool agyActive: false
    property bool voiceActive: false
    property bool quotaAlert: false
    property string tip: "NODE MONITOR: resumen rápido de CPU, RAM, disco, temperatura, estado de AGY y voz Xisqua."

    implicitWidth: 162
    implicitHeight: 112

    readonly property var nodes: [
        { code: "CPU", val: Math.round(cpuPct) + "%", color: cpuPct >= 88 ? Theme.err : (cpuPct >= 72 ? Theme.warn : Theme.jadeGlow), lit: true, row: 0, col: 0 },
        { code: "RAM", val: Math.round(ramPct) + "%", color: ramPct >= 90 ? Theme.err : (ramPct >= 78 ? Theme.warn : Theme.jadeLink), lit: true, row: 0, col: 1 },
        { code: "DSK", val: Math.round(diskPct) + "%", color: diskPct >= 92 ? Theme.err : (diskPct >= 82 ? Theme.warn : Theme.sageMuted), lit: true, row: 0, col: 2 },
        { code: "TMP", val: cpuTemp > 0 ? Math.round(cpuTemp) + "°" : "--", color: cpuTemp >= 82 ? Theme.err : (cpuTemp >= 70 ? Theme.warn : Theme.jadeSoft), lit: cpuTemp > 0, row: 1, col: 0 },
        { code: "AGY", val: quotaAlert ? "0%" : (agyActive ? "RUN" : "RDY"), color: quotaAlert ? Theme.err : (agyActive ? Theme.warn : Theme.ok), lit: true, row: 1, col: 1 },
        { code: "VOZ", val: voiceActive ? "ON" : "OFF", color: voiceActive ? Theme.jadeGlow : Theme.borderStrong, lit: voiceActive, row: 1, col: 2 }
    ]

    onNodesChanged: hexCanvas.requestPaint()

    Canvas {
        id: hexCanvas
        anchors.fill: parent

        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var r = 22.5
            var dx = r * 1.84
            var dy = r * 1.62
            var startX = 27
            var startY = 28

            for (var i = 0; i < root.nodes.length; i++) {
                var n = root.nodes[i]
                var cx = startX + n.col * dx + (n.row === 1 ? dx * 0.48 : 0)
                var cy = startY + n.row * dy

                // Draw hexagon path
                ctx.beginPath()
                for (var s = 0; s < 6; s++) {
                    var ang = (Math.PI / 3) * s - Math.PI / 6
                    var px = cx + r * Math.cos(ang)
                    var py = cy + r * Math.sin(ang)
                    if (s === 0) ctx.moveTo(px, py)
                    else ctx.lineTo(px, py)
                }
                ctx.closePath()

                ctx.fillStyle = n.lit ? Qt.rgba(n.color.r, n.color.g, n.color.b, 0.14) : Theme.voidBg
                ctx.fill()
                ctx.lineWidth = n.lit ? 1.2 : 1.0
                ctx.strokeStyle = n.lit ? n.color : Theme.border
                ctx.stroke()

                // Code text
                ctx.font = "600 8px 'Exo 2'"
                ctx.textAlign = "center"
                ctx.textBaseline = "middle"
                ctx.fillStyle = n.lit ? Theme.textMuted : Theme.textDim
                ctx.fillText(n.code, cx, cy - 6)

                // Value text
                ctx.font = "bold 9px 'JetBrains Mono'"
                ctx.fillStyle = n.lit ? n.color : Theme.textDim
                ctx.fillText(n.val, cx, cy + 6)
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
    }

    HoverHandler { id: hover }
    HudTip {
        visible: hover.hovered && root.tip.length > 0
        text: root.tip
    }
}
