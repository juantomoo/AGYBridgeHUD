import QtQuick
import "../theme"

// Crisp monochrome geometric vector icons (24x24 grid) styled for Silo S3 / 3BP GothZen.
Canvas {
    id: root
    property string name: ""
    property color color: Theme.textSoft
    property real strokeWidth: 1.7

    implicitWidth: 16
    implicitHeight: 16
    width: implicitWidth
    height: implicitHeight
    antialiasing: true

    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Component.onCompleted: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        if (!root.name) return
        var sx = width / 24.0
        var sy = height / 24.0
        ctx.save()
        ctx.scale(sx, sy)
        ctx.strokeStyle = root.color
        ctx.fillStyle = root.color
        ctx.lineWidth = root.strokeWidth
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        var n = root.name
        if (n === "wifi" || n === "wifi-off") {
            ctx.beginPath()
            ctx.arc(12, 19, 1.3, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath()
            ctx.arc(12, 19, 6, -Math.PI * 0.78, -Math.PI * 0.22); ctx.stroke()
            ctx.beginPath()
            ctx.arc(12, 19, 10.5, -Math.PI * 0.78, -Math.PI * 0.22); ctx.stroke()
            ctx.beginPath()
            ctx.arc(12, 19, 15, -Math.PI * 0.75, -Math.PI * 0.25); ctx.stroke()
            if (n === "wifi-off") {
                ctx.beginPath(); ctx.moveTo(4, 4); ctx.lineTo(20, 20); ctx.stroke()
            }
        } else if (n === "bt" || n === "bt-off") {
            ctx.beginPath()
            ctx.moveTo(7, 7.5); ctx.lineTo(17, 16.5); ctx.lineTo(12, 21)
            ctx.lineTo(12, 3); ctx.lineTo(17, 7.5); ctx.lineTo(7, 16.5)
            ctx.stroke()
            if (n === "bt-off") {
                ctx.beginPath(); ctx.moveTo(4, 4); ctx.lineTo(20, 20); ctx.stroke()
            }
        } else if (n === "sun") {
            ctx.beginPath(); ctx.arc(12, 12, 4.2, 0, Math.PI * 2); ctx.stroke()
            for (var i = 0; i < 8; i++) {
                var a = i * Math.PI / 4
                ctx.beginPath()
                ctx.moveTo(12 + Math.cos(a) * 7, 12 + Math.sin(a) * 7)
                ctx.lineTo(12 + Math.cos(a) * 9.8, 12 + Math.sin(a) * 9.8)
                ctx.stroke()
            }
        } else if (n === "vol" || n === "vol-low" || n === "vol-mute") {
            ctx.beginPath()
            ctx.moveTo(4, 9); ctx.lineTo(8, 9); ctx.lineTo(13, 4.5)
            ctx.lineTo(13, 19.5); ctx.lineTo(8, 15); ctx.lineTo(4, 15); ctx.closePath()
            ctx.stroke()
            if (n === "vol-mute") {
                ctx.beginPath()
                ctx.moveTo(16.5, 9); ctx.lineTo(21.5, 15)
                ctx.moveTo(21.5, 9); ctx.lineTo(16.5, 15)
                ctx.stroke()
            } else {
                ctx.beginPath(); ctx.arc(13, 12, 4.2, -0.7, 0.7); ctx.stroke()
                if (n === "vol") {
                    ctx.beginPath(); ctx.arc(13, 12, 7.6, -0.75, 0.75); ctx.stroke()
                }
            }
        } else if (n === "mic" || n === "mic-off") {
            ctx.beginPath()
            ctx.moveTo(9, 6); ctx.lineTo(9, 12); ctx.arc(12, 12, 3, Math.PI, 0, true)
            ctx.lineTo(15, 6); ctx.arc(12, 6, 3, 0, Math.PI, true); ctx.stroke()
            ctx.beginPath(); ctx.arc(12, 12, 6.2, 0.15, Math.PI - 0.15); ctx.stroke()
            ctx.beginPath(); ctx.moveTo(12, 18.2); ctx.lineTo(12, 21.5); ctx.moveTo(8.5, 21.5); ctx.lineTo(15.5, 21.5); ctx.stroke()
            if (n === "mic-off") {
                ctx.beginPath(); ctx.moveTo(4, 4); ctx.lineTo(20, 20); ctx.stroke()
            }
        } else if (n === "play") {
            ctx.beginPath(); ctx.moveTo(7, 4.5); ctx.lineTo(19, 12); ctx.lineTo(7, 19.5); ctx.closePath(); ctx.fill()
        } else if (n === "pause") {
            ctx.fillRect(6.5, 5, 3.8, 14); ctx.fillRect(13.7, 5, 3.8, 14)
        } else if (n === "prev") {
            ctx.fillRect(5, 5.5, 2.5, 13)
            ctx.beginPath(); ctx.moveTo(19, 5.5); ctx.lineTo(9, 12); ctx.lineTo(19, 18.5); ctx.closePath(); ctx.fill()
        } else if (n === "next") {
            ctx.fillRect(16.5, 5.5, 2.5, 13)
            ctx.beginPath(); ctx.moveTo(5, 5.5); ctx.lineTo(15, 12); ctx.lineTo(5, 18.5); ctx.closePath(); ctx.fill()
        } else if (n === "stop") {
            ctx.fillRect(6, 6, 12, 12)
        } else if (n === "swap") {
            ctx.beginPath()
            ctx.moveTo(4, 8.5); ctx.lineTo(19, 8.5); ctx.moveTo(15.5, 5); ctx.lineTo(19.5, 8.5); ctx.lineTo(15.5, 12)
            ctx.moveTo(20, 15.5); ctx.lineTo(5, 15.5); ctx.moveTo(8.5, 12); ctx.lineTo(4.5, 15.5); ctx.lineTo(8.5, 19)
            ctx.stroke()
        } else if (n === "eco") {
            ctx.beginPath()
            ctx.moveTo(5, 19); ctx.quadraticCurveTo(5, 5, 19, 5); ctx.quadraticCurveTo(19, 19, 5, 19); ctx.stroke()
            ctx.beginPath(); ctx.moveTo(5, 19); ctx.lineTo(14.5, 9.5); ctx.stroke()
        } else if (n === "bal") {
            ctx.beginPath()
            ctx.moveTo(4, 7); ctx.lineTo(20, 7)
            ctx.moveTo(4, 12); ctx.lineTo(20, 12)
            ctx.moveTo(4, 17); ctx.lineTo(20, 17)
            ctx.stroke()
            ctx.fillRect(7, 5, 3, 4); ctx.fillRect(14, 10, 3, 4); ctx.fillRect(9, 15, 3, 4)
        } else if (n === "max" || n === "bolt") {
            ctx.beginPath()
            ctx.moveTo(13.5, 2.5); ctx.lineTo(5, 13.5); ctx.lineTo(11.5, 13.5)
            ctx.lineTo(10.5, 21.5); ctx.lineTo(19, 10.5); ctx.lineTo(12.5, 10.5); ctx.closePath()
            ctx.stroke()
        } else if (n === "lock") {
            ctx.strokeRect(5.5, 11, 13, 9.5)
            ctx.beginPath(); ctx.arc(12, 10.5, 4, Math.PI, 0); ctx.stroke()
            ctx.beginPath(); ctx.arc(12, 15.6, 1.3, 0, Math.PI * 2); ctx.fill()
        } else if (n === "camera") {
            ctx.beginPath()
            ctx.moveTo(3, 8); ctx.lineTo(7, 8); ctx.lineTo(9, 5); ctx.lineTo(15, 5)
            ctx.lineTo(17, 8); ctx.lineTo(21, 8); ctx.lineTo(21, 19); ctx.lineTo(3, 19); ctx.closePath()
            ctx.stroke()
            ctx.beginPath(); ctx.arc(12, 13.2, 3.5, 0, Math.PI * 2); ctx.stroke()
        } else if (n === "sync") {
            ctx.beginPath(); ctx.arc(12, 12, 7.5, -Math.PI * 0.85, Math.PI * 0.05); ctx.stroke()
            ctx.beginPath(); ctx.moveTo(17.5, 8.2); ctx.lineTo(19.6, 12.6); ctx.lineTo(15.2, 11.4); ctx.stroke()
            ctx.beginPath(); ctx.arc(12, 12, 7.5, Math.PI * 0.15, Math.PI * 1.05); ctx.stroke()
            ctx.beginPath(); ctx.moveTo(6.5, 15.8); ctx.lineTo(4.4, 11.4); ctx.lineTo(8.8, 12.6); ctx.stroke()
        } else if (n === "search") {
            ctx.beginPath(); ctx.arc(10.5, 10.5, 6.2, 0, Math.PI * 2); ctx.stroke()
            ctx.beginPath(); ctx.moveTo(15.2, 15.2); ctx.lineTo(20.5, 20.5); ctx.stroke()
        } else if (n === "star" || n === "star-fill") {
            ctx.beginPath()
            for (var s = 0; s < 10; s++) {
                var rr = (s % 2 === 0) ? 9.2 : 4.2
                var sa = (s * Math.PI / 5) - Math.PI / 2
                var sxp = 12 + rr * Math.cos(sa)
                var syp = 12.5 + rr * Math.sin(sa)
                if (s === 0) ctx.moveTo(sxp, syp)
                else ctx.lineTo(sxp, syp)
            }
            ctx.closePath()
            if (n === "star-fill") ctx.fill()
            else ctx.stroke()
        } else if (n === "apps" || n === "grid") {
            var boxes = [[4,4],[13.5,4],[4,13.5],[13.5,13.5]]
            for (var b = 0; b < boxes.length; b++) {
                ctx.strokeRect(boxes[b][0], boxes[b][1], 6.5, 6.5)
            }
        } else if (n === "terminal") {
            ctx.strokeRect(3, 5, 18, 14)
            ctx.beginPath()
            ctx.moveTo(7, 9.5); ctx.lineTo(10.5, 12.5); ctx.lineTo(7, 15.5)
            ctx.moveTo(12.5, 15.5); ctx.lineTo(17, 15.5)
            ctx.stroke()
        } else if (n === "code") {
            ctx.beginPath()
            ctx.moveTo(8, 7); ctx.lineTo(3, 12); ctx.lineTo(8, 17)
            ctx.moveTo(16, 7); ctx.lineTo(21, 12); ctx.lineTo(16, 17)
            ctx.moveTo(13.5, 5); ctx.lineTo(10.5, 19)
            ctx.stroke()
        } else if (n === "folder") {
            ctx.beginPath()
            ctx.moveTo(3, 6.5); ctx.lineTo(9.5, 6.5); ctx.lineTo(11.5, 9); ctx.lineTo(21, 9)
            ctx.lineTo(21, 19); ctx.lineTo(3, 19); ctx.closePath()
            ctx.stroke()
        } else if (n === "globe" || n === "net") {
            ctx.beginPath(); ctx.arc(12, 12, 8.5, 0, Math.PI * 2); ctx.stroke()
            ctx.beginPath(); ctx.moveTo(3.5, 12); ctx.lineTo(20.5, 12); ctx.stroke()
            ctx.beginPath(); ctx.ellipse(12, 12, 4, 8.5, 0, 0, Math.PI * 2); ctx.stroke()
        } else if (n === "cpu") {
            ctx.strokeRect(7, 7, 10, 10)
            ctx.strokeRect(10, 10, 4, 4)
            ctx.beginPath()
            for (var p = 9; p <= 15; p += 3) {
                ctx.moveTo(p, 3.5); ctx.lineTo(p, 7)
                ctx.moveTo(p, 17); ctx.lineTo(p, 20.5)
                ctx.moveTo(3.5, p); ctx.lineTo(7, p)
                ctx.moveTo(17, p); ctx.lineTo(20.5, p)
            }
            ctx.stroke()
        } else if (n === "temp") {
            ctx.beginPath()
            ctx.moveTo(10, 5); ctx.arc(12, 5, 2, Math.PI, 0)
            ctx.lineTo(14, 13.5); ctx.arc(12, 16.5, 3.8, -0.9, Math.PI + 0.9)
            ctx.closePath(); ctx.stroke()
            ctx.beginPath(); ctx.arc(12, 16.5, 1.5, 0, Math.PI * 2); ctx.fill()
        } else if (n === "ai" || n === "hex") {
            ctx.beginPath()
            for (var h = 0; h < 6; h++) {
                var ha = (Math.PI / 3) * h - Math.PI / 2
                var hx = 12 + 8.5 * Math.cos(ha)
                var hy = 12 + 8.5 * Math.sin(ha)
                if (h === 0) ctx.moveTo(hx, hy)
                else ctx.lineTo(hx, hy)
            }
            ctx.closePath(); ctx.stroke()
            ctx.beginPath(); ctx.arc(12, 12, 2.2, 0, Math.PI * 2); ctx.fill()
        } else if (n === "voice") {
            var bars = [[4,9,15],[8,5,19],[12,7,17],[16,4,20],[20,10,14]]
            ctx.beginPath()
            for (var v = 0; v < bars.length; v++) {
                ctx.moveTo(bars[v][0], bars[v][1]); ctx.lineTo(bars[v][0], bars[v][2])
            }
            ctx.stroke()
        } else if (n === "pulse" || n === "debug") {
            ctx.beginPath()
            ctx.moveTo(2.5, 12); ctx.lineTo(7, 12); ctx.lineTo(9.5, 6); ctx.lineTo(13, 18)
            ctx.lineTo(15.5, 10); ctx.lineTo(17.5, 12); ctx.lineTo(21.5, 12)
            ctx.stroke()
        } else if (n === "mcp" || n === "nodes") {
            ctx.beginPath()
            ctx.moveTo(6, 7); ctx.lineTo(18, 7); ctx.lineTo(12, 18); ctx.closePath()
            ctx.stroke()
            ctx.fillRect(4, 5, 4, 4); ctx.fillRect(16, 5, 4, 4); ctx.fillRect(10, 16, 4, 4)
        } else if (n === "pin") {
            ctx.beginPath()
            ctx.moveTo(8, 4); ctx.lineTo(16, 4); ctx.lineTo(14.5, 11); ctx.lineTo(18, 14)
            ctx.lineTo(6, 14); ctx.lineTo(9.5, 11); ctx.closePath()
            ctx.stroke()
            ctx.beginPath(); ctx.moveTo(12, 14); ctx.lineTo(12, 21); ctx.stroke()
        } else if (n === "min") {
            ctx.beginPath(); ctx.moveTo(5, 12); ctx.lineTo(19, 12); ctx.stroke()
        } else if (n === "win-max") {
            ctx.strokeRect(5.5, 5.5, 13, 13)
        } else if (n === "close") {
            ctx.beginPath(); ctx.moveTo(6, 6); ctx.lineTo(18, 18); ctx.moveTo(18, 6); ctx.lineTo(6, 18); ctx.stroke()
        } else if (n === "send") {
            ctx.beginPath()
            ctx.moveTo(4, 12); ctx.lineTo(20, 4); ctx.lineTo(14.5, 20); ctx.lineTo(11, 13); ctx.closePath()
            ctx.stroke()
        } else if (n === "warn") {
            ctx.beginPath()
            ctx.moveTo(12, 3.5); ctx.lineTo(21, 19.5); ctx.lineTo(3, 19.5); ctx.closePath()
            ctx.stroke()
            ctx.beginPath(); ctx.moveTo(12, 9.5); ctx.lineTo(12, 14); ctx.stroke()
            ctx.fillRect(11.2, 16, 1.6, 1.6)
        } else if (n === "settings" || n === "sliders") {
            ctx.beginPath()
            ctx.moveTo(4, 6); ctx.lineTo(20, 6); ctx.moveTo(4, 12); ctx.lineTo(20, 12); ctx.moveTo(4, 18); ctx.lineTo(20, 18)
            ctx.stroke()
            ctx.beginPath(); ctx.arc(9, 6, 2, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(15.5, 12, 2, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(10.5, 18, 2, 0, Math.PI * 2); ctx.fill()
        } else if (n === "clipboard") {
            ctx.strokeRect(6, 5.5, 12, 15)
            ctx.strokeRect(9.5, 3.5, 5, 3)
            ctx.beginPath(); ctx.moveTo(9, 11); ctx.lineTo(15, 11); ctx.moveTo(9, 15); ctx.lineTo(13.5, 15); ctx.stroke()
        } else if (n === "trash") {
            ctx.beginPath()
            ctx.moveTo(4, 7); ctx.lineTo(20, 7); ctx.moveTo(9, 7); ctx.lineTo(9, 4.5); ctx.lineTo(15, 4.5); ctx.lineTo(15, 7)
            ctx.stroke()
            ctx.strokeRect(6.5, 7, 11, 13)
        } else if (n === "server") {
            ctx.strokeRect(4, 4.5, 16, 6); ctx.strokeRect(4, 13.5, 16, 6)
            ctx.fillRect(7, 6.7, 1.6, 1.6); ctx.fillRect(7, 15.7, 1.6, 1.6)
        } else if (n === "music") {
            ctx.beginPath()
            ctx.moveTo(9, 17); ctx.lineTo(9, 6); ctx.lineTo(19, 4); ctx.lineTo(19, 15)
            ctx.stroke()
            ctx.beginPath(); ctx.arc(7, 17.5, 2.3, 0, Math.PI * 2); ctx.fill()
            ctx.beginPath(); ctx.arc(17, 15.5, 2.3, 0, Math.PI * 2); ctx.fill()
        } else if (n === "list") {
            ctx.beginPath()
            ctx.moveTo(8, 7); ctx.lineTo(20, 7)
            ctx.moveTo(8, 12); ctx.lineTo(20, 12)
            ctx.moveTo(8, 17); ctx.lineTo(20, 17)
            ctx.stroke()
            ctx.fillRect(4, 6, 2, 2); ctx.fillRect(4, 11, 2, 2); ctx.fillRect(4, 16, 2, 2)
        } else if (n === "check") {
            ctx.beginPath(); ctx.moveTo(4.5, 12.5); ctx.lineTo(9.5, 17.5); ctx.lineTo(19.5, 6.5); ctx.stroke()
        } else if (n === "users") {
            ctx.beginPath(); ctx.arc(9, 8.5, 3, 0, Math.PI * 2); ctx.stroke()
            ctx.beginPath(); ctx.arc(9, 19.5, 5.5, Math.PI, 0); ctx.stroke()
            ctx.beginPath(); ctx.arc(16.5, 9.5, 2.3, 0, Math.PI * 2); ctx.stroke()
        } else if (n === "focus") {
            ctx.beginPath()
            ctx.moveTo(4, 9); ctx.lineTo(4, 4); ctx.lineTo(9, 4)
            ctx.moveTo(15, 4); ctx.lineTo(20, 4); ctx.lineTo(20, 9)
            ctx.moveTo(20, 15); ctx.lineTo(20, 20); ctx.lineTo(15, 20)
            ctx.moveTo(9, 20); ctx.lineTo(4, 20); ctx.lineTo(4, 15)
            ctx.stroke()
            ctx.fillRect(10.5, 10.5, 3, 3)
        } else if (n === "edit") {
            ctx.beginPath()
            ctx.moveTo(5, 19); ctx.lineTo(6.5, 14); ctx.lineTo(16.5, 4); ctx.lineTo(20, 7.5); ctx.lineTo(10, 17.5); ctx.closePath()
            ctx.stroke()
        } else if (n === "moon") {
            ctx.beginPath()
            ctx.arc(13, 12, 7, 0.35 * Math.PI, 1.65 * Math.PI)
            ctx.quadraticCurveTo(10, 12, 13 + 7 * Math.cos(0.35 * Math.PI), 12 + 7 * Math.sin(0.35 * Math.PI))
            ctx.stroke()
        } else if (n === "plus") {
            ctx.beginPath()
            ctx.moveTo(12, 5); ctx.lineTo(12, 19)
            ctx.moveTo(5, 12); ctx.lineTo(19, 12)
            ctx.stroke()
        } else if (n === "power") {
            ctx.beginPath()
            ctx.arc(12, 13, 7.2, -Math.PI * 0.3, Math.PI * 1.3)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(12, 3.5); ctx.lineTo(12, 11.5)
            ctx.stroke()
        } else {
            ctx.strokeRect(6, 6, 12, 12)
        }
        ctx.restore()
    }
}
