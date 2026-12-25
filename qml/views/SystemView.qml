import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 12

    // Row 1: Sparklines & thermal sensors
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 184
        Layout.minimumHeight: 175
        Layout.maximumHeight: 200
        spacing: 12

        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            title: "Histórico en Tiempo Real"
            subtitle: "Carga: " + sysMon.loadAvg

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    values: sysMon.cpuHistory
                    label: "CPU %"
                    rightText: Math.round(sysMon.cpuPercent) + "%"
                    lineColor: "#22D3EE"
                }

                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    values: sysMon.ramHistory
                    label: "RAM %"
                    rightText: sysMon.ramUsedGb.toFixed(1) + " / " + Math.round(sysMon.ramTotalGb) + " GB"
                    lineColor: "#818CF8"
                }

                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    values: sysMon.netHistory
                    autoScale: true
                    label: "RED K/s"
                    rightText: "↓" + sysMon.netDownKbps.toFixed(0) + " ↑" + sysMon.netUpKbps.toFixed(0)
                    lineColor: "#10B981"
                }
            }
        }

        HudPanel {
            Layout.fillWidth: false
            Layout.preferredWidth: 360
            Layout.minimumWidth: 320
            Layout.fillHeight: true
            title: "Sensores Térmicos"
            subtitle: "hwmon"
            accent: "#F59E0B"

            GridLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                columns: 2
                rowSpacing: 10
                columnSpacing: 16

                Text { text: "CPU (k10temp)"; color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Text {
                    text: sysMon.cpuTemp > 0 ? sysMon.cpuTemp.toFixed(1) + " °C" : "N/D"
                    color: sysMon.cpuTemp >= 82 ? "#F43F5E" : (sysMon.cpuTemp >= 70 ? "#F59E0B" : "#22D3EE")
                    font.family: "JetBrains Mono"; font.pixelSize: 13; font.weight: Font.Bold
                }

                Text { text: "GPU (amdgpu)"; color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Text {
                    text: sysMon.gpuTemp > 0 ? sysMon.gpuTemp.toFixed(1) + " °C" : "N/D"
                    color: sysMon.gpuTemp >= 80 ? "#F43F5E" : "#38BDF8"
                    font.family: "JetBrains Mono"; font.pixelSize: 13; font.weight: Font.Bold
                }

                Text { text: "NVMe SSD"; color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Text {
                    text: sysMon.nvmeTemp > 0 ? sysMon.nvmeTemp.toFixed(1) + " °C" : "N/D"
                    color: sysMon.nvmeTemp >= 70 ? "#F59E0B" : "#10B981"
                    font.family: "JetBrains Mono"; font.pixelSize: 13; font.weight: Font.Bold
                }

                Text { text: "Swap / Disco"; color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                Text {
                    text: sysMon.swapPercent.toFixed(0) + "% / " + sysMon.diskPercent.toFixed(0) + "%"
                    color: "#CBE4F9"
                    font.family: "JetBrains Mono"; font.pixelSize: 12; font.weight: Font.Medium
                }
            }
        }
    }

    // Row 2: Per-core bars & top processes
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 12

        HudPanel {
            Layout.fillWidth: false
            Layout.preferredWidth: 390
            Layout.minimumWidth: 340
            Layout.fillHeight: true
            title: "Núcleos CPU"
            subtitle: sysMon.cpuCount + " hilos"
            accent: "#38BDF8"

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 2
                rowSpacing: 8
                columnSpacing: 12

                Repeater {
                    model: sysMon.cpuCores
                    delegate: ColumnLayout {
                        required property int index
                        required property real modelData
                        Layout.fillWidth: true
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "H" + index
                                color: "#6E8EAD"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 10
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: Math.round(modelData) + "%"
                                color: modelData >= 85 ? "#F43F5E" : (modelData >= 65 ? "#F59E0B" : "#CBE4F9")
                                font.family: "JetBrains Mono"
                                font.pixelSize: 10
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 6
                            radius: 3
                            color: "#142437"
                            Rectangle {
                                height: parent.height
                                radius: 3
                                width: parent.width * Math.max(0, Math.min(1, modelData / 100))
                                color: modelData >= 85 ? "#F43F5E" : (modelData >= 65 ? "#F59E0B" : "#22D3EE")
                                Behavior on width { NumberAnimation { duration: 240 } }
                            }
                        }
                    }
                }
            }

            ActionButton {
                Layout.fillWidth: true
                text: "Abrir Monitor KDE"
                accent: "#38BDF8"
                onClicked: appLauncher.systemAction("sys_monitor")
            }
        }

        HudPanel {
            id: procPanel
            Layout.fillWidth: true
            Layout.fillHeight: true
            title: "Procesos Principales (RAM)"
            subtitle: "SIGTERM seguro · guardia crítica"
            accent: "#22D3EE"
            property int pendingPid: -1
            property string pendingName: ""

            // Critical process kill confirmation strip
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 34
                visible: procPanel.pendingPid > 0
                radius: 5
                color: "#22180A"
                border.width: 1
                border.color: "#F59E0B"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "⚠ Proceso crítico: " + procPanel.pendingName + " (PID " + procPanel.pendingPid + ")"
                        color: "#FEF3C7"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                    }
                    ActionButton {
                        text: "Confirmar cierre"
                        accent: "#F59E0B"
                        active: true
                        implicitWidth: 118
                        implicitHeight: 24
                        fontSize: 9
                        onClicked: {
                            sysMon.terminateProcess(procPanel.pendingPid, true)
                            procPanel.pendingPid = -1
                            procPanel.pendingName = ""
                        }
                    }
                    ActionButton {
                        text: "Cancelar"
                        implicitWidth: 70
                        implicitHeight: 24
                        fontSize: 9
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
                Text { Layout.preferredWidth: 66; text: "PID"; color: "#5E7B98"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                Text { Layout.fillWidth: true; text: "PROCESO"; color: "#5E7B98"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                Text { Layout.preferredWidth: 72; horizontalAlignment: Text.AlignRight; text: "CPU"; color: "#5E7B98"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                Text { Layout.preferredWidth: 86; horizontalAlignment: Text.AlignRight; text: "RAM"; color: "#5E7B98"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                Item { Layout.preferredWidth: 74 }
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
                    spacing: 4

                    Repeater {
                        model: sysMon.topProcesses
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: 5
                            color: "#09111B"
                            border.width: 1
                            border.color: "#15263B"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                spacing: 8

                                Text {
                                    Layout.preferredWidth: 66
                                    text: modelData.pid
                                    color: "#6E8EAD"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 10
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.name
                                    color: "#EAF4FF"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 11
                                }
                                Text {
                                    Layout.preferredWidth: 72
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.cpu.toFixed(1) + "%"
                                    color: modelData.cpu >= 50 ? "#F59E0B" : "#9EC0DF"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 10
                                }
                                Text {
                                    Layout.preferredWidth: 86
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.memMb.toFixed(0) + " MB"
                                    color: "#22D3EE"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 10
                                }
                                ActionButton {
                                    text: modelData.critical ? "Crítico" : "Cerrar"
                                    danger: true
                                    accent: modelData.critical ? "#F59E0B" : "#F43F5E"
                                    implicitWidth: 68
                                    implicitHeight: 22
                                    fontSize: 9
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
