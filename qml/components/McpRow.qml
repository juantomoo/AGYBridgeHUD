import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    property string serverName: ""
    property string serverType: "stdio"
    property string commandText: ""
    property bool serverEnabled: false

    signal toggled(string name, bool enable)

    Layout.fillWidth: true
    implicitHeight: 48
    radius: 6
    color: "#0A1320"
    border.width: 1
    border.color: root.serverEnabled ? "#1D4E5E" : "#182A3F"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 12

        Rectangle {
            width: 8
            height: 8
            radius: 4
            color: root.serverEnabled ? "#10B981" : "#475569"
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                spacing: 8
                Text {
                    text: root.serverName
                    color: "#EAF4FF"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    radius: 3
                    color: "#15263B"
                    implicitWidth: typeText.implicitWidth + 10
                    implicitHeight: 16
                    Text {
                        id: typeText
                        anchors.centerIn: parent
                        text: root.serverType.toUpperCase()
                        color: "#7BA2C4"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 9
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideMiddle
                text: root.commandText
                color: "#5E7B98"
                font.family: "JetBrains Mono"
                font.pixelSize: 10
            }
        }

        ActionButton {
            text: root.serverEnabled ? "ACTIVO" : "APAGADO"
            accent: root.serverEnabled ? "#10B981" : "#64748B"
            active: root.serverEnabled
            implicitWidth: 88
            implicitHeight: 28
            fontSize: 10
            onClicked: root.toggled(root.serverName, !root.serverEnabled)
        }
    }
}
