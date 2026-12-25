import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 12

    function levelColor(lvl) {
        if (lvl === "ERROR") return "#F43F5E"
        if (lvl === "WARN") return "#F59E0B"
        if (lvl === "OK") return "#10B981"
        if (lvl === "TOOL") return "#818CF8"
        if (lvl === "IPC") return "#38BDF8"
        if (lvl === "QML") return "#F472B6"
        return "#6E8EAD"
    }

    // Top control bar
    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 96
        Layout.minimumHeight: 90
        title: "Diagnóstico en Vivo & Recarga QML"
        subtitle: debugBus.entryCount + " eventos · " + debugBus.errorCount + " errores · " + debugBus.logPath
        accent: debugBus.errorCount > 0 ? "#F43F5E" : "#38BDF8"

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            // Level filter buttons
            Repeater {
                model: ["ALL", "INFO", "OK", "WARN", "ERROR", "TOOL", "IPC", "QML"]
                delegate: ActionButton {
                    required property string modelData
                    text: modelData === "ALL" ? "TODOS" : modelData
                    accent: modelData === "ALL" ? "#22D3EE" : root.levelColor(modelData)
                    active: debugBus.filterLevel === modelData
                    implicitWidth: 58
                    implicitHeight: 28
                    fontSize: 9
                    onClicked: debugBus.setFilterLevel(modelData)
                }
            }

            // Search box
            Rectangle {
                Layout.fillWidth: true
                Layout.minimumWidth: 120
                implicitHeight: 28
                radius: 5
                color: "#09111B"
                border.width: 1
                border.color: searchInput.activeFocus ? "#22D3EE" : "#1E3550"

                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    color: "#EAF4FF"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    onTextChanged: debugBus.setFilterText(text)
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !searchInput.text && !searchInput.activeFocus
                        text: "Filtrar origen o mensaje..."
                        color: "#4F6B88"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                    }
                }
            }

            ActionButton {
                text: bridgeHost.autoReload ? "AUTO-RELOAD: ON" : "AUTO-RELOAD: OFF"
                accent: bridgeHost.autoReload ? "#10B981" : "#64748B"
                active: bridgeHost.autoReload
                implicitWidth: 132
                implicitHeight: 28
                fontSize: 9
                onClicked: bridgeHost.setAutoReload(!bridgeHost.autoReload)
            }

            ActionButton {
                text: "Recargar QML"
                badge: "↻"
                accent: "#22D3EE"
                implicitWidth: 112
                implicitHeight: 28
                fontSize: 9
                onClicked: bridgeHost.reloadQml()
            }
        }
    }

    // Live event stream
    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: true
        title: "Flujo de Eventos en Tiempo Real"
        subtitle: "CLI: ./run.sh ctl logs -f"
        accent: "#22D3EE"

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#05090F"
            border.color: "#162A40"
            border.width: 1
            radius: 6

            ListView {
                id: logList
                anchors.fill: parent
                anchors.margins: 8
                clip: true
                spacing: 3
                model: debugBus.entries
                onCountChanged: {
                    if (autoScrollBtn.active) {
                        Qt.callLater(function() { logList.positionViewAtEnd() })
                    }
                }

                delegate: Rectangle {
                    required property var modelData
                    width: logList.width
                    implicitHeight: Math.max(24, msgText.implicitHeight + 8)
                    radius: 4
                    color: modelData.level === "ERROR" ? "#210E17" : (modelData.level === "WARN" ? "#1E180B" : "#0A121E")
                    border.width: 1
                    border.color: modelData.level === "ERROR" ? "#4F1D2C" : "#122133"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            Layout.preferredWidth: 56
                            text: modelData.ts
                            color: "#5E7B98"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                        }

                        Rectangle {
                            Layout.preferredWidth: 48
                            implicitHeight: 16
                            radius: 3
                            color: Qt.rgba(root.levelColor(modelData.level).r, root.levelColor(modelData.level).g, root.levelColor(modelData.level).b, 0.16)
                            Text {
                                anchors.centerIn: parent
                                text: modelData.level
                                color: root.levelColor(modelData.level)
                                font.family: "JetBrains Mono"
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            Layout.preferredWidth: 74
                            elide: Text.ElideRight
                            text: modelData.source
                            color: "#7BA2C4"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                        }

                        Text {
                            id: msgText
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: modelData.message
                            color: "#DCEBFF"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ActionButton {
                text: "Auto-Test"
                accent: "#10B981"
                implicitWidth: 94
                implicitHeight: 28
                fontSize: 10
                onClicked: bridgeHost.runSelfTest()
            }
            ActionButton {
                text: "Snapshot PNG"
                accent: "#38BDF8"
                implicitWidth: 112
                implicitHeight: 28
                fontSize: 10
                onClicked: bridgeHost.takeSnapshot()
            }
            ActionButton {
                text: "Copiar log"
                implicitWidth: 96
                implicitHeight: 28
                fontSize: 10
                onClicked: appLauncher.copyText(debugBus.dumpText())
            }
            ActionButton {
                text: "Limpiar"
                danger: true
                implicitWidth: 82
                implicitHeight: 28
                fontSize: 10
                onClicked: debugBus.clear()
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                id: autoScrollBtn
                property bool scrollLocked: true
                text: scrollLocked ? "AUTO-SCROLL: ON" : "AUTO-SCROLL: OFF"
                active: scrollLocked
                accent: "#22D3EE"
                implicitWidth: 132
                implicitHeight: 28
                fontSize: 9
                onClicked: scrollLocked = !scrollLocked
            }
        }
    }
}
