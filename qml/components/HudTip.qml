import QtQuick
import QtQuick.Controls
import "../theme"

// Sharp GothZen tooltip styled for Silo S3 / 3BP BASEMENT LAB.
ToolTip {
    id: tip
    delay: 380
    timeout: 7000
    margins: 8
    leftPadding: 11
    rightPadding: 10
    topPadding: 6
    bottomPadding: 6

    TextMetrics {
        id: tm
        font.family: Theme.fontMono
        font.pixelSize: 10
        text: tip.text
    }

    contentItem: Item {
        readonly property real maxW: 340
        implicitWidth: Math.min(maxW, Math.ceil(tm.advanceWidth) + 4)
        implicitHeight: tipLabel.contentHeight

        Text {
            id: tipLabel
            width: parent.implicitWidth
            text: tip.text
            color: Theme.textBright
            font.family: Theme.fontMono
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
    }

    background: Rectangle {
        color: Theme.deepBg
        border.width: 1
        border.color: Theme.jadeGlow
        radius: 0

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 3
            color: Theme.jadeGlow
        }
    }
}
