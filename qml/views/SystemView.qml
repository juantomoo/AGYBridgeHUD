import QtQuick
import QtQuick.Layouts
import "../theme"
import "../components"

// SY-03 SISTEMA: Históricos, sensores térmicos hwmon, núcleos y procesos.
FocusStage {
    id: root
    property int activeModule: 0
    property int pendingPid: -1
    property string pendingName: ""

    currentIndex: root.activeModule
    onModuleChanged: (idx) => { root.activeModule = idx }
    modules: [
        { code: "03-A", title: "Histórico",         icon: "pulse", metric: Math.round(sysMon.cpuPercent) + "%", accent: Theme.jadeGlow, comp: compHistory, tip: "03-A Histórico: curvas en vivo de uso de CPU, memoria RAM y tráfico de red." },
        { code: "03-B", title: "Térmico & Núcleos", icon: "temp",  metric: sysMon.cpuTemp > 0 ? Math.round(sysMon.cpuTemp) + "°" : "--", accent: Theme.warn, comp: compThermal, tip: "03-B Térmico & Núcleos: temperaturas hwmon (CPU/GPU/NVMe) y carga por hilo lógico." },
        { code: "03-C", title: "Procesos",          icon: "list",  metric: String(sysMon.topProcesses.length), accent: Theme.jadeSoft, comp: compProcesses, tip: "03-C Procesos: principales procesos por RAM con cierre seguro (SIGTERM) y guardia crítica." }
    ]

    Component {
        id: compHistory
        HudPanel {
            code: "03-A"
            title: "Histórico en Tiempo Real"
            subtitle: sysMon.hostname + " · LOAD " + sysMon.loadAvg + " · UPTIME " + sysMon.uptimeText
            tip: "03-A Histórico: evolución temporal de CPU, RAM y red en los últimos segundos."
            accent: Theme.jadeGlow
            pad: 14

            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 12

                Sparkline {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    values: sysMon.cpuHistory; label: "CPU %"
                    rightText: Math.round(sysMon.cpuPercent) + "%"
                    tip: "Historial de porcentaje total de CPU."
                    lineColor: Theme.jadeGlow
                }
                Sparkline {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    values: sysMon.ramHistory; label: "RAM %"
                    rightText: sysMon.ramUsedGb.toFixed(1) + " / " + Math.round(sysMon.ramTotalGb) + " GB"
                    tip: "Historial de porcentaje de memoria RAM ocupada."
                    lineColor: Theme.sageMuted
                }
                Sparkline {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    values: sysMon.netHistory; autoScale: true; label: "RED K/S"
                    rightText: "↓" + sysMon.netDownKbps.toFixed(0) + " ↑" + sysMon.netUpKbps.toFixed(0) + " K/s"
                    tip: "Historial de ancho de banda combinado (subida y descarga en KB/s)."
                    lineColor: Theme.ok
                }
            }
        }
    }

    Component {
        id: compThermal
        RowLayout {
            spacing: 12

            HudPanel {
                Layout.fillWidth: true; Layout.preferredWidth: 44; Layout.fillHeight: true
                code: "03-B1"; title: "Sensores Térmicos"; subtitle: "HWMON"
                tip: "03-B1 Sensores Térmicos: columnas graduadas leídas directamente desde Linux hwmon."
                accent: Theme.warn; pad: 16

                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 16
                    ThermalBar { Layout.fillWidth: true; label: "CPU"; value: sysMon.cpuTemp; warnAt: 70; dangerAt: 82; tip: "Temperatura del procesador (k10temp). Alerta ≥ 82 °C." }
                    ThermalBar { Layout.fillWidth: true; label: "GPU"; value: sysMon.gpuTemp; warnAt: 70; dangerAt: 80; tip: "Temperatura de la gráfica integrada/dedicada (amdgpu)." }
                    ThermalBar { Layout.fillWidth: true; label: "NVME"; value: sysMon.nvmeTemp; warnAt: 60; dangerAt: 70; tip: "Temperatura del disco NVMe SSD." }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 54
                    color: Theme.voidBg; border.width: 1; border.color: Theme.border
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 24
                        Column {
                            Text { text: "SWAP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                            Text { text: sysMon.swapPercent.toFixed(0) + "%"; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 16; font.weight: Font.Bold }
                        }
                        Column {
                            Text { text: "DISCO /"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                            Text { text: sysMon.diskPercent.toFixed(0) + "%"; color: sysMon.diskPercent >= 90 ? Theme.err : Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 16; font.weight: Font.Bold }
                        }
                        Item { Layout.fillWidth: true }
                        ActionButton {
                            iconName: "cpu"; text: "Monitor KDE"
                            tip: "Abrir plasma-systemmonitor nativo de KDE."
                            accent: Theme.jadeGlow; implicitHeight: 32; fontSize: 10
                            onClicked: appLauncher.systemAction("sys_monitor")
                        }
                    }
                }
            }

            HudPanel {
                Layout.fillWidth: true; Layout.preferredWidth: 56; Layout.fillHeight: true
                code: "03-B2"; title: "Núcleos CPU"; subtitle: sysMon.cpuCount + " hilos lógicos"
                tip: "03-B2 Núcleos CPU: porcentaje individual de carga por cada hilo lógico."
                accent: Theme.jadeSoft; pad: 16

                GridLayout {
                    Layout.fillWidth: true; Layout.alignment: Qt.AlignTop
                    columns: 2; rowSpacing: 16; columnSpacing: 18

                    Repeater {
                        model: sysMon.cpuCores
                        delegate: ColumnLayout {
                            required property int index; required property real modelData
                            Layout.fillWidth: true; spacing: 5
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "H" + (index < 10 ? "0" + index : index); color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 11; font.weight: Font.Bold }
                                Item { Layout.fillWidth: true }
                                Text { text: Math.round(modelData) + "%"; color: modelData >= 85 ? Theme.err : (modelData >= 65 ? Theme.warn : Theme.textBright); font.family: Theme.fontMono; font.pixelSize: 11; font.weight: Font.Bold }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 12; color: Theme.voidBg; border.width: 1; border.color: Theme.border
                                Rectangle {
                                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 1
                                    width: Math.max(0, (parent.width - 2) * Math.max(0, Math.min(1, modelData / 100)))
                                    color: modelData >= 85 ? Theme.err : (modelData >= 65 ? Theme.warn : Theme.jadeGlow)
                                    Behavior on width { NumberAnimation { duration: 220 } }
                                }
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }

    Component {
        id: compProcesses
        HudPanel {
            code: "03-C"; title: "Procesos Principales (RAM)"; subtitle: "SIGTERM seguro · guardia crítica"
            tip: "03-C Procesos: lista de procesos que más RAM usan. Permite cerrar apps seguras o confirmar cierre de procesos críticos."
            accent: Theme.jadeGlow; pad: 12

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 36; visible: root.pendingPid > 0
                color: Theme.warnWell; border.width: 1; border.color: Theme.warn
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                    HudIcon { name: "warn"; width: 14; height: 14; color: Theme.warn }
                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "PROCESO CRÍTICO: " + root.pendingName + " (PID " + root.pendingPid + ")"; color: Theme.warnBright; font.family: Theme.fontMono; font.pixelSize: 10 }
                    ActionButton { text: "Confirmar"; iconName: "check"; tip: "Enviar SIGTERM al proceso crítico seleccionado."; accent: Theme.warn; active: true; invertedActive: true; implicitHeight: 24; fontSize: 9; onClicked: { sysMon.terminateProcess(root.pendingPid, true); root.pendingPid = -1; root.pendingName = "" } }
                    ActionButton { text: "Cancelar"; iconName: "close"; tip: "Cancelar cierre."; implicitHeight: 24; fontSize: 9; onClicked: { root.pendingPid = -1; root.pendingName = "" } }
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 10
                Text { Layout.preferredWidth: 74; text: "PID"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                Text { Layout.fillWidth: true; text: "PROCESO"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                Text { Layout.preferredWidth: 80; horizontalAlignment: Text.AlignRight; text: "CPU"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                Text { Layout.preferredWidth: 96; horizontalAlignment: Text.AlignRight; text: "RAM"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                Item { Layout.preferredWidth: 84 }
            }

            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                model: sysMon.topProcesses
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; implicitHeight: 36
                    color: Theme.voidBg; border.width: 1; border.color: Theme.border
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 10
                        Text { Layout.preferredWidth: 74; text: modelData.pid; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12 }
                        Text { Layout.preferredWidth: 80; horizontalAlignment: Text.AlignRight; text: modelData.cpu.toFixed(1) + "%"; color: modelData.cpu >= 50 ? Theme.warn : Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 11 }
                        Text { Layout.preferredWidth: 96; horizontalAlignment: Text.AlignRight; text: modelData.memMb.toFixed(0) + " MB"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 11; font.weight: Font.Bold }
                        ActionButton {
                            text: modelData.critical ? "Crítico" : "Cerrar"
                            tip: modelData.critical ? "Proceso protegido: pedirá confirmación antes de cerrarse." : "Enviar señal SIGTERM segura a «" + modelData.name + "»."
                            danger: true; accent: modelData.critical ? Theme.warn : Theme.err
                            implicitWidth: 76; implicitHeight: 24; fontSize: 9
                            onClicked: {
                                if (modelData.critical) { root.pendingPid = modelData.pid; root.pendingName = modelData.name }
                                else { sysMon.terminateProcess(modelData.pid, false) }
                            }
                        }
                    }
                }
            }
        }
    }
}
