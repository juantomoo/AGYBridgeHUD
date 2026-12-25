import QtQuick
import QtQuick.Layouts
import "../components"

RowLayout {
    id: root
    spacing: 12
    property int subTab: 0  // 0: MCP, 1: Plugins, 2: Conversaciones
    signal openConsoleRequested()

    // Left: MCP / Plugins / Conversations switcher
    HudPanel {
        Layout.fillWidth: true
        Layout.minimumWidth: 620
        Layout.fillHeight: true
        title: root.subTab === 0 ? "Servidores MCP" : (root.subTab === 1 ? "Plugins AGY" : "Conversaciones Guardadas")
        subtitle: root.subTab === 0
                  ? (agyBridge.mcpEnabledCount + " activos de " + agyBridge.mcpServers.length)
                  : (root.subTab === 1
                     ? (agyBridge.pluginsEnabledCount + " activos de " + agyBridge.plugins.length)
                     : agyBridge.conversationsSummary)
        accent: root.subTab === 0 ? "#10B981" : (root.subTab === 1 ? "#818CF8" : "#38BDF8")

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ActionButton {
                text: "MCP (" + agyBridge.mcpEnabledCount + ")"
                accent: "#10B981"
                active: root.subTab === 0
                implicitWidth: 96
                implicitHeight: 28
                fontSize: 10
                onClicked: root.subTab = 0
            }
            ActionButton {
                text: "PLUGINS (" + agyBridge.pluginsEnabledCount + ")"
                accent: "#818CF8"
                active: root.subTab === 1
                implicitWidth: 112
                implicitHeight: 28
                fontSize: 10
                onClicked: root.subTab = 1
            }
            ActionButton {
                text: "CONVS (" + agyBridge.conversations.length + ")"
                accent: "#38BDF8"
                active: root.subTab === 2
                implicitWidth: 108
                implicitHeight: 28
                fontSize: 10
                onClicked: root.subTab = 2
            }

            Item { Layout.fillWidth: true }

            ActionButton {
                visible: root.subTab === 2
                text: "Compactar"
                accent: "#F59E0B"
                implicitWidth: 92
                implicitHeight: 28
                fontSize: 10
                onClicked: agyBridge.compactConversations()
            }

            ActionButton {
                text: "Actualizar"
                badge: "↻"
                implicitWidth: 102
                implicitHeight: 28
                fontSize: 10
                onClicked: {
                    if (root.subTab === 0) agyBridge.refreshMcp()
                    else if (root.subTab === 1) agyBridge.refreshPlugins()
                    else agyBridge.refreshConversations()
                }
            }
        }

        // Sub-view 0: MCP Servers
        Flickable {
            visible: root.subTab === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: mcpList.implicitHeight
            clip: true

            ColumnLayout {
                id: mcpList
                width: parent.width
                spacing: 6

                Repeater {
                    model: agyBridge.mcpServers
                    delegate: McpRow {
                        required property var modelData
                        serverName: modelData.name
                        serverType: modelData.type
                        commandText: modelData.command
                        serverEnabled: modelData.enabled
                        onToggled: (name, enable) => agyBridge.toggleMcp(name, enable)
                    }
                }
            }
        }

        // Sub-view 1: Plugins
        Flickable {
            visible: root.subTab === 1
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: pluginList.implicitHeight
            clip: true

            ColumnLayout {
                id: pluginList
                width: parent.width
                spacing: 6

                Repeater {
                    model: agyBridge.plugins
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 46
                        radius: 6
                        color: "#0A1320"
                        border.width: 1
                        border.color: modelData.enabled ? "#312E81" : "#182A3F"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Rectangle {
                                width: 8; height: 8; radius: 4
                                color: modelData.enabled ? "#818CF8" : "#475569"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                RowLayout {
                                    spacing: 8
                                    Text {
                                        text: modelData.name
                                        color: "#EAF4FF"
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: "v" + modelData.version + " · " + modelData.skillsCount + " skills"
                                        color: "#7BA2C4"
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 9
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.source
                                    color: "#5E7B98"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 9
                                }
                            }

                            ActionButton {
                                text: modelData.enabled ? "ACTIVO" : "APAGADO"
                                accent: modelData.enabled ? "#818CF8" : "#64748B"
                                active: modelData.enabled
                                implicitWidth: 88
                                implicitHeight: 28
                                fontSize: 10
                                onClicked: agyBridge.togglePlugin(modelData.name, !modelData.enabled)
                            }
                        }
                    }
                }
            }
        }

        // Sub-view 2: Saved Conversations
        Flickable {
            visible: root.subTab === 2
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: convList.implicitHeight
            clip: true

            ColumnLayout {
                id: convList
                width: parent.width
                spacing: 6

                Repeater {
                    model: agyBridge.conversations
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 50
                        radius: 6
                        color: "#0A1320"
                        border.width: 1
                        border.color: agyBridge.lastConversationId === modelData.id ? "#38BDF8" : "#182A3F"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.title
                                    color: "#EAF4FF"
                                    font.family: "Noto Sans"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    text: modelData.id.slice(0, 12) + "  ·  " + modelData.size + "  ·  " + modelData.modified + "  ·  " + modelData.status
                                    color: "#6E8EAD"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 9
                                }
                            }

                            ActionButton {
                                text: "Retomar"
                                accent: "#22D3EE"
                                implicitWidth: 74
                                implicitHeight: 26
                                fontSize: 9
                                onClicked: {
                                    agyBridge.openConversation(modelData.id)
                                    root.openConsoleRequested()
                                }
                            }
                            ActionButton {
                                text: "×"
                                danger: true
                                implicitWidth: 28
                                implicitHeight: 26
                                fontSize: 10
                                onClicked: agyBridge.cleanConversation(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

    // Right: Shared Server, Remote Control & Agents
    ColumnLayout {
        Layout.fillWidth: false
        Layout.preferredWidth: 370
        Layout.minimumWidth: 330
        Layout.fillHeight: true
        spacing: 12

        // Shared Local CLI Server
        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 162
            Layout.minimumHeight: 156
            title: "Servidor AGY Compartido"
            subtitle: agyBridge.serverStatus.toUpperCase()
            accent: agyBridge.serverStatus === "active" ? "#10B981" : "#22D3EE"

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: agyBridge.serverDetail
                color: "#7BA2C4"
                font.family: "JetBrains Mono"
                font.pixelSize: 10
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    Layout.fillWidth: true
                    text: "Iniciar"
                    accent: "#10B981"
                    active: agyBridge.serverStatus === "active"
                    implicitHeight: 28
                    fontSize: 10
                    onClicked: agyBridge.serverAction("start")
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Reiniciar"
                    accent: "#F59E0B"
                    implicitHeight: 28
                    fontSize: 10
                    onClicked: agyBridge.serverAction("restart")
                }
                ActionButton {
                    text: "Stop"
                    danger: true
                    implicitWidth: 54
                    implicitHeight: 28
                    fontSize: 10
                    onClicked: agyBridge.serverAction("stop")
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    Layout.fillWidth: true
                    text: "AGY Hub :4400"
                    accent: "#38BDF8"
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: agyBridge.openAgyHub()
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Agent View"
                    accent: "#818CF8"
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: agyBridge.openAgentView()
                }
            }
        }

        // Remote Control
        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 138
            Layout.minimumHeight: 132
            title: "Control Remoto AGY"
            subtitle: agyBridge.remoteStatus.toUpperCase()
            accent: agyBridge.remoteStatus === "active" ? "#10B981" : "#F59E0B"

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: agyBridge.remoteDetail
                color: "#7BA2C4"
                font.family: "JetBrains Mono"
                font.pixelSize: 10
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    Layout.fillWidth: true
                    text: "Iniciar"
                    accent: "#10B981"
                    active: agyBridge.remoteStatus === "active"
                    implicitHeight: 28
                    fontSize: 10
                    onClicked: agyBridge.remoteControlAction("start")
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Detener"
                    danger: true
                    implicitHeight: 28
                    fontSize: 10
                    onClicked: agyBridge.remoteControlAction("stop")
                }
                ActionButton {
                    text: "↻"
                    implicitWidth: 34
                    implicitHeight: 28
                    onClicked: agyBridge.refreshRemoteStatus()
                }
            }
        }

        // Registered Agents
        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            title: "Agentes Registrados"
            subtitle: agyBridge.agents.length + " disponibles"
            accent: "#818CF8"

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: agentCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: agentCol
                    width: parent.width
                    spacing: 5

                    Repeater {
                        model: agyBridge.agents
                        delegate: Rectangle {
                            required property string modelData
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: 5
                            color: "#09111B"
                            border.width: 1
                            border.color: agyBridge.activeAgent === modelData ? "#818CF8" : "#1B2E46"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData
                                    color: "#CBE4F9"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 10
                                }
                                Text {
                                    visible: agyBridge.activeAgent === modelData
                                    text: "ACTIVO"
                                    color: "#818CF8"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 8
                                    font.weight: Font.Bold
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    agyBridge.setAgent(agyBridge.activeAgent === modelData ? "" : modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
