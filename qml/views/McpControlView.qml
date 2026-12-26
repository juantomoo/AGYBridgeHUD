import QtQuick
import QtQuick.Layouts
import "../theme"
import "../components"

RowLayout {
    id: root
    spacing: 10
    property int subTab: 0  // 0: MCP, 1: Plugins, 2: Conversaciones
    signal openConsoleRequested()

    // Left: MCP / Plugins / Conversations switcher
    HudPanel {
        Layout.fillWidth: true
        Layout.minimumWidth: 520
        Layout.fillHeight: true
        code: "03-A"
        title: root.subTab === 0 ? "Servidores MCP" : (root.subTab === 1 ? "Plugins AGY" : "Conversaciones Guardadas")
        subtitle: root.subTab === 0
                  ? (agyBridge.mcpEnabledCount + " activos de " + agyBridge.mcpServers.length)
                  : (root.subTab === 1
                     ? (agyBridge.pluginsEnabledCount + " activos de " + agyBridge.plugins.length)
                     : agyBridge.conversationsSummary)
        accent: root.subTab === 0 ? Theme.jadeGlow : (root.subTab === 1 ? Theme.sageMuted : Theme.jadeSoft)
        pad: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            ActionButton {
                text: "MCP (" + agyBridge.mcpEnabledCount + ")"
                accent: Theme.jadeGlow
                active: root.subTab === 0
                invertedActive: root.subTab === 0
                implicitWidth: 90
                implicitHeight: 26
                fontSize: 9
                onClicked: root.subTab = 0
            }
            ActionButton {
                text: "PLUGINS (" + agyBridge.pluginsEnabledCount + ")"
                accent: Theme.sageMuted
                active: root.subTab === 1
                invertedActive: root.subTab === 1
                implicitWidth: 106
                implicitHeight: 26
                fontSize: 9
                onClicked: root.subTab = 1
            }
            ActionButton {
                text: "CONVS (" + agyBridge.conversations.length + ")"
                accent: Theme.jadeSoft
                active: root.subTab === 2
                invertedActive: root.subTab === 2
                implicitWidth: 98
                implicitHeight: 26
                fontSize: 9
                onClicked: root.subTab = 2
            }

            Item { Layout.fillWidth: true }

            ActionButton {
                visible: root.subTab === 2
                text: "Compactar"
                accent: Theme.warn
                implicitWidth: 88
                implicitHeight: 26
                fontSize: 9
                onClicked: agyBridge.compactConversations()
            }

            ActionButton {
                text: "Actualizar"
                badge: "↻"
                implicitWidth: 96
                implicitHeight: 26
                fontSize: 9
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
                spacing: 5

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
                spacing: 5

                Repeater {
                    model: agyBridge.plugins
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 46
                        radius: 0
                        color: modelData.enabled ? Theme.jadeWell : Theme.voidBg
                        border.width: 1
                        border.color: modelData.enabled ? Theme.jade : Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Rectangle {
                                width: 6; height: 6; radius: 0
                                color: modelData.enabled ? Theme.sageMuted : Theme.borderStrong
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                RowLayout {
                                    spacing: 8
                                    Text {
                                        text: modelData.name
                                        color: Theme.textBright
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: "v" + modelData.version + " · " + modelData.skillsCount + " skills"
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.source
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }
                            }

                            ActionButton {
                                text: modelData.enabled ? "ACTIVO" : "OFF"
                                accent: modelData.enabled ? Theme.sageMuted : Theme.textDim
                                active: modelData.enabled
                                implicitWidth: 82
                                implicitHeight: 26
                                fontSize: 9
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
                spacing: 5

                Repeater {
                    model: agyBridge.conversations
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 48
                        radius: 0
                        color: agyBridge.lastConversationId === modelData.id ? Theme.jadeWell : Theme.voidBg
                        border.width: 1
                        border.color: agyBridge.lastConversationId === modelData.id ? Theme.jadeGlow : Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.title
                                    color: Theme.textBright
                                    font.family: Theme.fontBody
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    text: modelData.id.slice(0, 12) + "  ·  " + modelData.size + "  ·  " + modelData.modified + "  ·  " + modelData.status
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                }
                            }

                            ActionButton {
                                text: "Retomar"
                                accent: Theme.jadeGlow
                                implicitWidth: 70
                                implicitHeight: 24
                                fontSize: 9
                                onClicked: {
                                    agyBridge.openConversation(modelData.id)
                                    root.openConsoleRequested()
                                }
                            }
                            ActionButton {
                                text: "×"
                                danger: true
                                implicitWidth: 26
                                implicitHeight: 24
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
        Layout.preferredWidth: 336
        Layout.minimumWidth: 300
        Layout.fillHeight: true
        spacing: 10

        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 152
            Layout.minimumHeight: 146
            code: "03-B"
            title: "Servidor AGY"
            subtitle: agyBridge.serverStatus.toUpperCase()
            accent: agyBridge.serverStatus === "active" ? Theme.ok : Theme.jadeGlow
            pad: 10

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: agyBridge.serverDetail
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 9
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5
                ActionButton {
                    Layout.fillWidth: true
                    text: "Iniciar"
                    accent: Theme.ok
                    active: agyBridge.serverStatus === "active"
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: agyBridge.serverAction("start")
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Reiniciar"
                    accent: Theme.warn
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: agyBridge.serverAction("restart")
                }
                ActionButton {
                    text: "Stop"
                    danger: true
                    implicitWidth: 50
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: agyBridge.serverAction("stop")
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5
                ActionButton {
                    Layout.fillWidth: true
                    text: "AGY Hub :4400"
                    accent: Theme.jadeSoft
                    implicitHeight: 24
                    fontSize: 9
                    onClicked: agyBridge.openAgyHub()
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Agent View"
                    accent: Theme.sageMuted
                    implicitHeight: 24
                    fontSize: 9
                    onClicked: agyBridge.openAgentView()
                }
            }
        }

        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 126
            Layout.minimumHeight: 120
            code: "03-C"
            title: "Control Remoto"
            subtitle: agyBridge.remoteStatus.toUpperCase()
            accent: agyBridge.remoteStatus === "active" ? Theme.ok : Theme.warn
            pad: 10

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: agyBridge.remoteDetail
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 9
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 5
                ActionButton {
                    Layout.fillWidth: true
                    text: "Iniciar"
                    accent: Theme.ok
                    active: agyBridge.remoteStatus === "active"
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: agyBridge.remoteControlAction("start")
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Detener"
                    danger: true
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: agyBridge.remoteControlAction("stop")
                }
                ActionButton {
                    text: "↻"
                    implicitWidth: 30
                    implicitHeight: 26
                    onClicked: agyBridge.refreshRemoteStatus()
                }
            }
        }

        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            code: "03-D"
            title: "Agentes Registrados"
            subtitle: agyBridge.agents.length + " disp."
            accent: Theme.sageMuted
            pad: 10

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: agentCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: agentCol
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: agyBridge.agents
                        delegate: Rectangle {
                            required property string modelData
                            Layout.fillWidth: true
                            implicitHeight: 26
                            radius: 0
                            color: agyBridge.activeAgent === modelData ? Theme.jadeWell : Theme.voidBg
                            border.width: 1
                            border.color: agyBridge.activeAgent === modelData ? Theme.jadeGlow : Theme.border

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData
                                    color: agyBridge.activeAgent === modelData ? Theme.textBright : Theme.textSoft
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }
                                Text {
                                    visible: agyBridge.activeAgent === modelData
                                    text: "ACTIVO"
                                    color: Theme.jadeGlow
                                    font.family: Theme.fontMono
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
