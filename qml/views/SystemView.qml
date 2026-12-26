import QtQuick
import QtQuick.Layouts
import "../theme"
import "../components"

ColumnLayout {
    id: root
    spacing: 10

    // Row 1: Oscilloscope traces & 3BP vertical thermal columns
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 196
        Layout.minimumHeight: 186
        Layout.maximumHeight: 210
        spacing: 10

        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            code: "04-A"
            title: "Histórico en Tiempo Real"
            subtitle: "LOAD " + sysMon.loadAvg
            accent: Theme.jadeGlow
            pad: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 120
                    values: sysMon.cpuHistory
                    label: "CPU %"
                    rightText: Math.round(sysMon.cpuPercent) + "%"
                    lineColor: Theme.jadeGlow
                }

                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 120
                    values: sysMon.ramHistory
                    label: "RAM %"
                    rightText: sysMon.ramUsedGb.toFixed(1) + "/" + Math.round(sysMon.ramTotalGb) + "G"
                    lineColor: Theme.sageMuted
                }

                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 120
                    values: sysMon.netHistory
                    autoScale: true
                    label: "RED K/S"
                    rightText: "↓" + sysMon.netDownKbps.toFixed(0) + " ↑" + sysMon.netUpKbps.toFixed(0)
                    lineColor: Theme.ok
                }
            }
        }

        // 3BP BASEMENT LAB master temperature vertical bars
        HudPanel {
            Layout.fillWidth: false
            Layout.preferredWidth: 310
            Layout.minimumWidth: 280
            Layout.fillHeight: true
            code: "04-B"
            title: "Sensores Térmicos"
            subtitle: "HWMON"
            accent: Theme.warn
            pad: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                ThermalBar {
                    Layout.fillWidth: true
                    label: "CPU"
                    value: sysMon.cpuTemp
                    warnAt: 70
                    dangerAt: 82
                }
                ThermalBar {
                    Layout.fillWidth: true
                    label: "GPU"
                    value: sysMon.gpuTemp
                    warnAt: 70
                    dangerAt: 80
                }
                ThermalBar {
                    Layout.fillWidth: true
                    label: "NVME"
                    value: sysMon.nvmeTemp
                    warnAt: 60
                    dangerAt: 70
                }

                Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Theme.border }

                ColumnLayout {
                    Layout.preferredWidth: 68
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 8
                    Column {
                        spacing: 1
                        Text { text: "SWAP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                        Text { text: sysMon.swapPercent.toFixed(0) + "%"; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Bold }
                    }
                    Column {
                        spacing: 1
                        Text { text: "DISCO"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                        Text { text: sysMon.diskPercent.toFixed(0) + "%"; color: sysMon.diskPercent >= 90 ? Theme.err : Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Bold }
                    }
                }
            }
        }
    }

    // Row 2: Per-core bars & top processes
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        HudPanel {
            Layout.fillWidth: false
            Layout.preferredWidth: 340
            Layout.minimumWidth: 300
            Layout.fillHeight: true
            code: "04-C"
            title: "Núcleos CPU"
            subtitle: sysMon.cpuCount + " hilos"
            accent: Theme.jadeSoft
            pad: 10

            GridLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                columns: 2
                rowSpacing: 12
                columnSpacing: 14

                Repeater {
                    model: sysMon.cpuCores
                    delegate: ColumnLayout {
                        required property int index
                        required property real modelData
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "H" + (index < 10 ? "0" + index : index)
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: Math.round(modelData) + "%"
                                color: modelData >= 85 ? Theme.err : (modelData >= 65 ? Theme.warn : Theme.text)
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Medium
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 8
                            radius: 0
                            color: Theme.voidBg
                            border.width: 1
                            border.color: Theme.border
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.margins: 1
                                width: Math.max(0, (parent.width - 2) * Math.max(0, Math.min(1, modelData / 100)))
                                color: modelData >= 85 ? Theme.err : (modelData >= 65 ? Theme.warn : Theme.jadeGlow)
                                Behavior on width { NumberAnimation { duration: 240 } }
                            }
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                color: Theme.voidBg
                border.width: 1
                border.color: Theme.border
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10
                    Text { text: "HOST"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                    Text { text: sysMon.hostname; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                    Item { Layout.fillWidth: true }
                    Text { text: "UPTIME"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                    Text { text: sysMon.uptimeText; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                }
            }

            ActionButton {
                Layout.fillWidth: true
                text: "Abrir Monitor KDE"
                accent: Theme.jadeGlow
                implicitHeight: 28
                fontSize: 9
                onClicked: appLauncher.systemAction("sys_monitor")
            }
        }

        HudPanel {
            id: procPanel
            Layout.fillWidth: true
            Layout.fillHeight: true
            code: "04-D"
            title: "Procesos Principales (RAM)"
            subtitle: "SIGTERM · guardia crítica"
            accent: Theme.jadeGlow
            pad: 10
            property int pendingPid: -1
            property string pendingName: ""

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 32
                visible: procPanel.pendingPid > 0
                radius: 0
                color: Theme.warnWell
                border.width: 1
                border.color: Theme.warn

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "PROCESO CRÍTICO: " + procPanel.pendingName + " (PID " + procPanel.pendingPid + ")"
                        color: Theme.warnBright
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                    ActionButton {
                        text: "Confirmar cierre"
                        accent: Theme.warn
                        active: true
                        invertedActive: true
                        implicitWidth: 112
                        implicitHeight: 22
                        fontSize: 8
                        onClicked: {
                            sysMon.terminateProcess(procPanel.pendingPid, true)
                            procPanel.pendingPid = -1
                            procPanel.pendingName = ""
                        }
                    }
                    ActionButton {
                        text: "Cancelar"
                        implicitWidth: 66
                        implicitHeight: 22
                        fontSize: 8
                        onClicked: {
                            procPanel.pendingPid = -1
                            procPanel.pendingName = ""
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text { Layout.preferredWidth: 64; text: "PID"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                Text { Layout.fillWidth: true; text: "PROCESO"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                Text { Layout.preferredWidth: 66; horizontalAlignment: Text.AlignRight; text: "CPU"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                Text { Layout.preferredWidth: 80; horizontalAlignment: Text.AlignRight; text: "RAM"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                Item { Layout.preferredWidth: 70 }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: procCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: procCol
                    width: parent.width
                    spacing: 3

                    Repeater {
                        model: sysMon.topProcesses
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: 0
                            color: Theme.voidBg
                            border.width: 1
                            border.color: Theme.border

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                spacing: 8

                                Text {
                                    Layout.preferredWidth: 64
                                    text: modelData.pid
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.name
                                    color: Theme.textBright
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                }
                                Text {
                                    Layout.preferredWidth: 66
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.cpu.toFixed(1) + "%"
                                    color: modelData.cpu >= 50 ? Theme.warn : Theme.textSoft
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }
                                Text {
                                    Layout.preferredWidth: 80
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.memMb.toFixed(0) + " MB"
                                    color: Theme.jadeGlow
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }
                                ActionButton {
                                    text: modelData.critical ? "Crítico" : "Cerrar"
                                    danger: true
                                    accent: modelData.critical ? Theme.warn : Theme.err
                                    implicitWidth: 64
                                    implicitHeight: 20
                                    fontSize: 8
                                    onClicked: {
                                        if (modelData.critical) {
                                            procPanel.pendingPid = modelData.pid
                                            procPanel.pendingName = modelData.name
                                        } else {
                                            sysMon.terminateProcess(modelData.pid, false)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
