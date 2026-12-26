import QtQuick
import QtQuick.Layouts
import "../theme"

Rectangle {
    id: root
    property string serverName: ""
    property string serverType: "stdio"
    property string commandText: ""
    property bool serverEnabled: false

    signal toggled(string name, bool enable)

    Layout.fillWidth: true
    implicitHeight: 46
    radius: 0
    color: root.serverEnabled ? Theme.jadeWell : Theme.voidBg
    border.width: 1
    border.color: root.serverEnabled ? Theme.jade : Theme.border

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 12

        Rectangle {
            width: 6
            height: 6
            radius: 0
            color: root.serverEnabled ? Theme.jadeGlow : Theme.borderStrong
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                spacing: 8
                Text {
                    text: root.serverName
                    color: Theme.textBright
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    radius: 0
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.borderStrong
                    implicitWidth: typeText.implicitWidth + 10
                    implicitHeight: 15
                    Text {
                        id: typeText
                        anchors.centerIn: parent
                        text: root.serverType.toUpperCase()
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideMiddle
                text: root.commandText
                color: Theme.textDim
                font.family: Theme.fontMono
                font.pixelSize: 9
            }
        }

        ActionButton {
            text: root.serverEnabled ? "ACTIVO" : "OFF"
            tip: root.serverEnabled ? "Desactivar servidor MCP «" + root.serverName + "» en AGY." : "Activar servidor MCP «" + root.serverName + "» en AGY."
            accent: root.serverEnabled ? Theme.jadeGlow : Theme.textDim
            active: root.serverEnabled
            implicitWidth: 82
            implicitHeight: 26
            fontSize: 9
            onClicked: root.toggled(root.serverName, !root.serverEnabled)
        }
    }

    HoverHandler { id: rowHover }
    HudTip {
        visible: rowHover.hovered
        text: "Servidor MCP «" + root.serverName + "» (" + root.serverType.toUpperCase() + "): " + (root.commandText || "sin comando")
    }
}
