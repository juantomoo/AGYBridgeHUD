import QtQuick
import QtQuick.Layouts
import "../theme"

// Architectural laboratory panel combining 3BP BASEMENT LAB header strip + Silo hairline frame.
Rectangle {
    id: root
    property string title: ""
    property string subtitle: ""
    property string code: ""
    property color accent: Theme.jadeGlow
    property int pad: 12
    property string tip: ""
    default property alias content: body.data

    readonly property color effAccent: Theme.calmAccent(accent)

    color: Theme.panelBg
    border.color: Theme.border
    border.width: 1
    radius: 0
    clip: true

    implicitWidth: outerCol.implicitWidth + root.pad * 2
    implicitHeight: outerCol.implicitHeight + root.pad * 2 + (root.title.length > 0 ? 24 : 0)

    // Minimalist Silo corner registration ticks
    Canvas {
        anchors.fill: parent
        z: 3
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = root.effAccent
            ctx.globalAlpha = 0.72
            ctx.lineWidth = 1.2
            var s = 8
            var w = width
            var h = height
            ctx.beginPath()
            // Top-left
            ctx.moveTo(0.5, s); ctx.lineTo(0.5, 0.5); ctx.lineTo(s, 0.5)
            // Top-right
            ctx.moveTo(w - s, 0.5); ctx.lineTo(w - 0.5, 0.5); ctx.lineTo(w - 0.5, s)
            // Bottom-right
            ctx.moveTo(w - s, h - 0.5); ctx.lineTo(w - 0.5, h - 0.5); ctx.lineTo(w - 0.5, h - s)
            // Bottom-left
            ctx.moveTo(0.5, h - s); ctx.lineTo(0.5, h - 0.5); ctx.lineTo(s, h - 0.5)
            ctx.stroke()
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
    }

    ColumnLayout {
        id: outerCol
        anchors.fill: parent
        spacing: 0

        // 3BP BASEMENT LAB two-part technical strip header
        Rectangle {
            id: headerBar
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            visible: root.title.length > 0
            color: Theme.surface

            HoverHandler { id: headerHover }

            HudTip {
                visible: headerHover.hovered && (root.tip.length > 0 || root.title.length > 0)
                text: root.tip.length > 0 ? root.tip : (root.code ? root.code + " · " + root.title : root.title)
            }

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.borderStrong
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // Solid inverted left index badge (029-A / CR-01 style)
                Rectangle {
                    Layout.preferredHeight: 23
                    Layout.preferredWidth: root.code.length > 0 ? Math.max(46, codeLabel.implicitWidth + 14) : 4
                    color: root.code.length > 0 ? Theme.text : root.effAccent

                    Text {
                        id: codeLabel
                        visible: root.code.length > 0
                        anchors.centerIn: parent
                        text: root.code
                        color: Theme.textInvert
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        font.letterSpacing: 0.6
                    }
                }

                // Accent micro bar when code badge is shown
                Rectangle {
                    visible: root.code.length > 0
                    Layout.preferredWidth: 3
                    Layout.preferredHeight: 23
                    color: root.effAccent
                }

                Text {
                    Layout.leftMargin: 10
                    text: root.title.toUpperCase()
                    color: Theme.textBright
                    font.family: Theme.fontDisplay
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.6
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.subtitle.length > 0
                    Layout.rightMargin: 10
                    elide: Text.ElideLeft
                    Layout.maximumWidth: 480
                    text: root.subtitle
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                }
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: root.pad
            spacing: 8
        }
    }
}
