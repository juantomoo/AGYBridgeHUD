import QtQuick
import QtQuick.Layouts
import "../theme"
import "../components"

FocusStage {
    id: root
    property int activeModule: 0
    signal openConsoleRequested()

    currentIndex: root.activeModule
    onModuleChanged: (idx) => { root.activeModule = idx }
    modules: [
        { code: "03-A", title: "Servidores MCP",   icon: "mcp",    metric: agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length, accent: Theme.jadeGlow, comp: compMcp },
        { code: "03-B", title: "Plugins",          icon: "apps",   metric: agyBridge.pluginsEnabledCount + "/" + agyBridge.plugins.length, accent: Theme.sageMuted, comp: compPlugins },
        { code: "03-C", title: "Conversaciones",   icon: "list",   metric: String(agyBridge.conversations.length), accent: Theme.jadeSoft, comp: compConvs },
        { code: "03-D", title: "Servidor & Remoto",icon: "server", metric: agyBridge.serverStatus === "active" ? "ON" : "OFF", accent: agyBridge.serverStatus === "active" ? Theme.ok : Theme.warn, comp: compInfra }
    ]

    Component {
        id: compMcp
        HudPanel {
            code: "03-A"
            title: "Servidores MCP"
            subtitle: agyBridge.mcpEnabledCount + " activos de " + agyBridge.mcpServers.length
            accent: Theme.jadeGlow
            pad: 12

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { iconName: "sync"; text: "Actualizar"; implicitHeight: 28; fontSize: 10; onClicked: agyBridge.refreshMcp() }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: agyBridge.mcpServers
                delegate: McpRow {
                    required property var modelData
                    width: ListView.view.width
                    serverName: modelData.name
                    serverType: modelData.type
                    commandText: modelData.command
                    serverEnabled: modelData.enabled
                    onToggled: (name, enable) => agyBridge.toggleMcp(name, enable)
                }
            }
        }
    }

    Component {
        id: compPlugins
        HudPanel {
            code: "03-B"
            title: "Plugins AGY"
            subtitle: agyBridge.pluginsEnabledCount + " activos de " + agyBridge.plugins.length
            accent: Theme.sageMuted
            pad: 12

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { iconName: "sync"; text: "Actualizar"; implicitHeight: 28; fontSize: 10; onClicked: agyBridge.refreshPlugins() }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: agyBridge.plugins
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    implicitHeight: 54
                    color: modelData.enabled ? Theme.jadeWell : Theme.voidBg
                    border.width: 1
                    border.color: modelData.enabled ? Theme.jade : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12
                        Rectangle { width: 7; height: 7; color: modelData.enabled ? Theme.sageMuted : Theme.borderStrong }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                spacing: 10
                                Text { text: modelData.name; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.DemiBold }
                                Text { text: "v" + modelData.version + " · " + modelData.skillsCount + " skills"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10 }
                            }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.source; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                        }
                        ActionButton {
                            text: modelData.enabled ? "ACTIVO" : "OFF"
                            accent: modelData.enabled ? Theme.sageMuted : Theme.textDim
                            active: modelData.enabled
                            implicitWidth: 88; implicitHeight: 28; fontSize: 10
                            onClicked: agyBridge.togglePlugin(modelData.name, !modelData.enabled)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: compConvs
        HudPanel {
            code: "03-C"
            title: "Conversaciones Guardadas"
            subtitle: agyBridge.conversationsSummary
            accent: Theme.jadeSoft
            pad: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item { Layout.fillWidth: true }
                ActionButton { text: "Compactar"; accent: Theme.warn; implicitHeight: 28; fontSize: 10; onClicked: agyBridge.compactConversations() }
                ActionButton { iconName: "sync"; text: "Actualizar"; implicitHeight: 28; fontSize: 10; onClicked: agyBridge.refreshConversations() }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: agyBridge.conversations
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    implicitHeight: 56
                    color: agyBridge.lastConversationId === modelData.id ? Theme.jadeWell : Theme.voidBg
                    border.width: 1
                    border.color: agyBridge.lastConversationId === modelData.id ? Theme.jadeGlow : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.title; color: Theme.textBright; font.family: Theme.fontBody; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { text: modelData.id.slice(0, 12) + "  ·  " + modelData.size + "  ·  " + modelData.modified + "  ·  " + modelData.status; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                        }
                        ActionButton {
                            text: "Retomar"
                            accent: Theme.jadeGlow
                            implicitWidth: 82; implicitHeight: 28; fontSize: 10
                            onClicked: {
                                agyBridge.openConversation(modelData.id)
                                root.openConsoleRequested()
                            }
                        }
                        ActionButton {
                            iconName: "trash"
                            iconOnly: true
                            danger: true
                            implicitWidth: 30; implicitHeight: 28
                            onClicked: agyBridge.cleanConversation(modelData.id)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: compInfra
        RowLayout {
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 50
                Layout.fillHeight: true
                spacing: 12

                HudPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 196
                    code: "03-D1"
                    title: "Servidor AGY Compartido"
                    subtitle: agyBridge.serverStatus.toUpperCase()
                    accent: agyBridge.serverStatus === "active" ? Theme.ok : Theme.jadeGlow
                    pad: 14

                    Text { Layout.fillWidth: true; wrapMode: Text.Wrap; text: agyBridge.serverDetail; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 11 }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ActionButton { Layout.fillWidth: true; iconName: "play"; text: "Iniciar"; accent: Theme.ok; active: agyBridge.serverStatus === "active"; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.serverAction("start") }
                        ActionButton { Layout.fillWidth: true; iconName: "sync"; text: "Reiniciar"; accent: Theme.warn; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.serverAction("restart") }
                        ActionButton { iconName: "stop"; iconOnly: true; danger: true; implicitWidth: 38; implicitHeight: 34; onClicked: agyBridge.serverAction("stop") }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ActionButton { Layout.fillWidth: true; iconName: "globe"; text: "AGY Hub :4400"; accent: Theme.jadeSoft; implicitHeight: 32; fontSize: 10; onClicked: agyBridge.openAgyHub() }
                        ActionButton { Layout.fillWidth: true; iconName: "users"; text: "Agent View"; accent: Theme.sageMuted; implicitHeight: 32; fontSize: 10; onClicked: agyBridge.openAgentView() }
                    }
                }

                HudPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    code: "03-D2"
                    title: "Control Remoto AGY"
                    subtitle: agyBridge.remoteStatus.toUpperCase()
                    accent: agyBridge.remoteStatus === "active" ? Theme.ok : Theme.warn
                    pad: 14

                    Text { Layout.fillWidth: true; wrapMode: Text.Wrap; text: agyBridge.remoteDetail; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 11 }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ActionButton { Layout.fillWidth: true; iconName: "play"; text: "Iniciar"; accent: Theme.ok; active: agyBridge.remoteStatus === "active"; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.remoteControlAction("start") }
                        ActionButton { Layout.fillWidth: true; iconName: "stop"; text: "Detener"; danger: true; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.remoteControlAction("stop") }
                        ActionButton { iconName: "sync"; iconOnly: true; implicitWidth: 38; implicitHeight: 34; onClicked: agyBridge.refreshRemoteStatus() }
                    }
                }
            }

            HudPanel {
                Layout.fillWidth: true
                Layout.preferredWidth: 50
                Layout.fillHeight: true
                code: "03-D3"
                title: "Agentes Registrados"
                subtitle: agyBridge.agents.length + " disponibles"
                accent: Theme.sageMuted
                pad: 14

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: agyBridge.agents
                    delegate: Rectangle {
                        required property string modelData
                        width: ListView.view.width
                        implicitHeight: 38
                        color: agyBridge.activeAgent === modelData ? Theme.jadeWell : Theme.voidBg
                        border.width: 1
                        border.color: agyBridge.activeAgent === modelData ? Theme.jadeGlow : Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10
                            HudIcon { name: "ai"; width: 14; height: 14; color: agyBridge.activeAgent === modelData ? Theme.jadeGlow : Theme.textDim }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData; color: agyBridge.activeAgent === modelData ? Theme.textBright : Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 11 }
                            Text { visible: agyBridge.activeAgent === modelData; text: "ACTIVO"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: agyBridge.setAgent(agyBridge.activeAgent === modelData ? "" : modelData)
                        }
                    }
                }
            }
        }
    }
}
