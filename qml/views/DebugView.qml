import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

ColumnLayout {
    id: root
    spacing: 10

    function levelColor(lvl) {
        if (lvl === "ERROR") return Theme.err
        if (lvl === "WARN") return Theme.warn
        if (lvl === "OK") return Theme.ok
        if (lvl === "TOOL") return Theme.sageMuted
        if (lvl === "IPC") return Theme.jadeGlow
        if (lvl === "QML") return Theme.warnBright
        return Theme.textMuted
    }

    // Top control bar
    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 82
        Layout.minimumHeight: 78
        code: "05-A"
        title: "Diagnóstico en Vivo & Recarga QML"
        subtitle: debugBus.entryCount + " eventos · " + debugBus.errorCount + " errores"
        accent: debugBus.errorCount > 0 ? Theme.err : Theme.jadeGlow
        pad: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Repeater {
                model: ["ALL", "INFO", "OK", "WARN", "ERROR", "TOOL", "IPC", "QML"]
                delegate: ActionButton {
                    required property string modelData
                    text: modelData === "ALL" ? "TODOS" : modelData
                    accent: modelData === "ALL" ? Theme.jadeGlow : root.levelColor(modelData)
                    active: debugBus.filterLevel === modelData
                    invertedActive: debugBus.filterLevel === modelData
                    implicitWidth: 54
                    implicitHeight: 26
                    fontSize: 8
                    onClicked: debugBus.setFilterLevel(modelData)
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.minimumWidth: 110
                implicitHeight: 26
                radius: 0
                color: Theme.voidBg
                border.width: 1
                border.color: searchInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong

                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    color: Theme.textBright
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    onTextChanged: debugBus.setFilterText(text)
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !searchInput.text && !searchInput.activeFocus
                        text: "Filtrar origen o mensaje..."
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }
            }

            ActionButton {
                text: bridgeHost.autoReload ? "AUTO-RELOAD: ON" : "AUTO-RELOAD: OFF"
                accent: bridgeHost.autoReload ? Theme.ok : Theme.textDim
                active: bridgeHost.autoReload
                implicitWidth: 122
                implicitHeight: 26
                fontSize: 8
                onClicked: bridgeHost.setAutoReload(!bridgeHost.autoReload)
            }

            ActionButton {
                text: "Recargar QML"
                badge: "↻"
                accent: Theme.jadeGlow
                implicitWidth: 106
                implicitHeight: 26
                fontSize: 8
                onClicked: bridgeHost.reloadQml()
            }
        }
    }

    // Live event stream
    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: true
        code: "05-B"
        title: "Flujo de Eventos en Tiempo Real"
        subtitle: "CLI: ./run.sh ctl logs -f"
        accent: Theme.jadeGlow
        pad: 10

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Theme.voidBg
            border.color: Theme.border
            border.width: 1
            radius: 0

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
                    implicitHeight: Math.max(23, msgText.implicitHeight + 7)
                    radius: 0
                    color: modelData.level === "ERROR" ? Theme.errWell : (modelData.level === "WARN" ? Theme.warnWell : Theme.panelBg)
                    border.width: 1
                    border.color: modelData.level === "ERROR" ? Theme.err : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            Layout.preferredWidth: 54
                            text: modelData.ts
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                        }

                        Rectangle {
                            Layout.preferredWidth: 46
                            implicitHeight: 15
                            radius: 0
                            color: Qt.rgba(root.levelColor(modelData.level).r, root.levelColor(modelData.level).g, root.levelColor(modelData.level).b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(root.levelColor(modelData.level).r, root.levelColor(modelData.level).g, root.levelColor(modelData.level).b, 0.45)
                            Text {
                                anchors.centerIn: parent
                                text: modelData.level
                                color: root.levelColor(modelData.level)
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            Layout.preferredWidth: 72
                            elide: Text.ElideRight
                            text: modelData.source
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                        }

                        Text {
                            id: msgText
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: modelData.message
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ActionButton {
                text: "Auto-Test"
                accent: Theme.ok
                implicitWidth: 88
                implicitHeight: 26
                fontSize: 9
                onClicked: bridgeHost.runSelfTest()
            }
            ActionButton {
                text: "Snapshot PNG"
                accent: Theme.jadeSoft
                implicitWidth: 108
                implicitHeight: 26
                fontSize: 9
                onClicked: bridgeHost.takeSnapshot()
            }
            ActionButton {
                text: "Copiar log"
                implicitWidth: 90
                implicitHeight: 26
                fontSize: 9
                onClicked: appLauncher.copyText(debugBus.dumpText())
            }
            ActionButton {
                text: "Limpiar"
                danger: true
                implicitWidth: 76
                implicitHeight: 26
                fontSize: 9
                onClicked: debugBus.clear()
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                id: autoScrollBtn
                property bool scrollLocked: true
                text: scrollLocked ? "AUTO-SCROLL: ON" : "AUTO-SCROLL: OFF"
                active: scrollLocked
                accent: Theme.jadeGlow
                implicitWidth: 126
                implicitHeight: 26
                fontSize: 8
                onClicked: scrollLocked = !scrollLocked
            }
        }
    }
}
