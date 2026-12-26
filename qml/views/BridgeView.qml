import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

ColumnLayout {
    id: root
    spacing: 10
    signal openConsoleRequested()
    signal openMcpRequested()

    // ---------- Proactive Alert Banner (only visible when triggered) ----------
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 28
        visible: deviceCtrl.alerts.length > 0
        radius: 0
        color: Theme.warnWell
        border.width: 1
        border.color: Theme.warn

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8
            Rectangle { width: 6; height: 6; color: Theme.warn }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: {
                    var msgs = []
                    for (var i = 0; i < deviceCtrl.alerts.length; i++) msgs.push(deviceCtrl.alerts[i].text)
                    return msgs.join("  ·  ")
                }
                color: Theme.warnBright
                font.family: Theme.fontMono
                font.pixelSize: 10
            }
        }
    }

    // ---------- Row 1: Telemetry & AGY Core Status ----------
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 162
        Layout.minimumHeight: 156
        Layout.maximumHeight: 170
        spacing: 10

        // PC Segmented Cryo Gauges
        HudPanel {
            Layout.fillWidth: true
            Layout.preferredWidth: 58
            Layout.fillHeight: true
            code: "01-A"
            title: "Telemetría del Equipo"
            subtitle: sysMon.hostname + " · " + sysMon.uptimeText
            accent: Theme.jadeGlow
            pad: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    value: sysMon.cpuPercent
                    label: "CPU"
                    subText: sysMon.cpuTemp > 0 ? Math.round(sysMon.cpuTemp) + "°C" : sysMon.cpuCount + "T"
                    accent: Theme.jadeGlow
                }

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    value: sysMon.ramPercent
                    label: "RAM"
                    subText: sysMon.ramUsedGb.toFixed(1) + "/" + Math.round(sysMon.ramTotalGb) + "G"
                    accent: Theme.jadeSoft
                }

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    value: sysMon.diskPercent
                    label: "DISCO"
                    subText: Math.round(sysMon.diskUsedGb) + "/" + Math.round(sysMon.diskTotalGb) + "G"
                    accent: Theme.sageMuted
                }

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    value: sysMon.batteryPercent >= 0 ? sysMon.batteryPercent : 100
                    valueText: sysMon.batteryPercent >= 0 ? Math.round(sysMon.batteryPercent) + "%" : "AC"
                    label: sysMon.batteryPlugged ? "AC+" : "BAT"
                    subText: sysMon.gpuTemp > 0 ? "GPU " + Math.round(sysMon.gpuTemp) + "°" : ""
                    accent: Theme.ok
                    invertWarning: true
                }
            }
        }

        // AGY & Antigravity Core Status
        HudPanel {
            Layout.fillWidth: true
            Layout.preferredWidth: 42
            Layout.fillHeight: true
            code: "01-B"
            title: "Núcleo IA · AGY"
            subtitle: "v" + agyBridge.agyVersion
            accent: agyBridge.quotaExhausted ? Theme.err : Theme.ok
            pad: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 12

                ArcGauge {
                    Layout.preferredWidth: 110
                    Layout.preferredHeight: 110
                    Layout.alignment: Qt.AlignVCenter
                    value: agyBridge.quotaExhausted ? 0 : (agyBridge.usagePercent >= 0 ? agyBridge.usagePercent : 0)
                    valueText: agyBridge.quotaExhausted ? "0%" : (agyBridge.usagePercent >= 0 ? agyBridge.usagePercent + "%" : "...")
                    label: agyBridge.quotaExhausted ? "AGOTADA" : "CUOTA"
                    subText: agyBridge.usageReset !== "--" ? "↻ " + agyBridge.usageReset.slice(0, 10) : ""
                    accent: Theme.ok
                    invertWarning: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 7
                        Rectangle {
                            width: 7; height: 7; radius: 0
                            color: agyBridge.antigravityRunning ? Theme.okBright : Theme.borderStrong
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: agyBridge.antigravityRunning ? "Antigravity 2.0 ACTIVO" : "Antigravity 2.0 en espera"
                            color: Theme.textBright
                            font.family: Theme.fontDisplay
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        text: "MCP " + agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length
                              + "  ·  SESIONES " + agyBridge.localConvCount
                        color: Theme.textSoft
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: agyBridge.accountEmail + " · SRV:" + agyBridge.serverStatus.toUpperCase() + " · REM:" + agyBridge.remoteStatus.toUpperCase()
                        color: agyBridge.quotaExhausted ? Theme.errBright : (agyBridge.signedIn ? Theme.textMuted : Theme.warn)
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        ActionButton {
                            text: "Antigravity"
                            badge: "AG"
                            accent: Theme.jadeGlow
                            active: agyBridge.antigravityRunning
                            Layout.fillWidth: true
                            implicitHeight: 26
                            fontSize: 9
                            onClicked: agyBridge.launchAntigravity()
                        }
                        ActionButton {
                            text: agyBridge.signedIn ? (agyBridge.quotaExhausted ? "Respaldo" : "Cuenta") : "Entrar"
                            accent: agyBridge.quotaExhausted ? Theme.err : (agyBridge.signedIn ? Theme.warn : Theme.ok)
                            active: agyBridge.quotaExhausted || !agyBridge.signedIn
                            muted: agyBridge.authBusy
                            implicitWidth: 68
                            implicitHeight: 26
                            fontSize: 9
                            onClicked: agyBridge.signedIn ? agyBridge.switchAccount() : agyBridge.loginAccount()
                        }
                        ActionButton {
                            text: "MCP " + agyBridge.mcpEnabledCount
                            accent: Theme.sageMuted
                            implicitWidth: 64
                            implicitHeight: 26
                            fontSize: 9
                            onClicked: root.openMcpRequested()
                        }
                    }
                }
            }
        }
    }

    // ---------- Row 2: Quick Actions & Frequent Apps ----------
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        // Quick Actions Column
        HudPanel {
            Layout.fillWidth: false
            Layout.preferredWidth: 360
            Layout.minimumWidth: 330
            Layout.fillHeight: true
            code: "02-A"
            title: "Acciones Rápidas"
            subtitle: "IA · CTRL"
            accent: Theme.warn
            pad: 10

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 6
                columnSpacing: 6

                ActionButton {
                    Layout.fillWidth: true
                    text: "AGY Terminal"
                    badge: "CLI"
                    accent: Theme.jadeGlow
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: agyBridge.openAgyTerminal()
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "OpenCode Hub"
                    badge: "OC"
                    accent: Theme.sageMuted
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: appLauncher.launchApp("opencode")
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Estado Repo"
                    badge: "IA"
                    accent: Theme.ok
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: {
                        agyBridge.runQuickAction("repo_status")
                        root.openConsoleRequested()
                    }
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Salud PC"
                    badge: "DX"
                    accent: Theme.ok
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: {
                        agyBridge.runQuickAction("system_health")
                        root.openConsoleRequested()
                    }
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Plan 3 Pasos"
                    badge: "PL"
                    accent: Theme.jadeGlow
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: {
                        agyBridge.runQuickAction("plan_next")
                        root.openConsoleRequested()
                    }
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "AGY Hub :4400"
                    badge: "WB"
                    accent: Theme.jadeSoft
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: agyBridge.openAgyHub()
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Sincronizar"
                    badge: "↻"
                    accent: Theme.jadeGlow
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: agyBridge.refreshAll()
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Captura"
                    badge: "SC"
                    accent: Theme.sageMuted
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: appLauncher.systemAction("screenshot")
                }
            }

            // Live oscilloscope sparklines
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 112
                spacing: 6
                Sparkline {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 112
                    values: sysMon.cpuHistory
                    label: "CPU %"
                    rightText: Math.round(sysMon.cpuPercent) + "%"
                    lineColor: Theme.jadeGlow
                }
                Sparkline {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 112
                    values: sysMon.netHistory
                    autoScale: true
                    label: "RED"
                    rightText: "↓" + sysMon.netDownKbps.toFixed(0) + " ↑" + sysMon.netUpKbps.toFixed(0)
                    lineColor: Theme.ok
                }
            }

            // Compact 3BP thermal/load readout strip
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
                    spacing: 12
                    Column {
                        spacing: 0
                        Text { text: "CPU TMP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 7 }
                        Text { text: sysMon.cpuTemp > 0 ? sysMon.cpuTemp.toFixed(0) + "°C" : "N/D"; color: sysMon.cpuTemp >= 82 ? Theme.err : (sysMon.cpuTemp >= 70 ? Theme.warn : Theme.jadeGlow); font.family: Theme.fontMono; font.pixelSize: 10; font.weight: Font.Bold }
                    }
                    Rectangle { width: 1; height: 20; color: Theme.border }
                    Column {
                        spacing: 0
                        Text { text: "GPU TMP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 7 }
                        Text { text: sysMon.gpuTemp > 0 ? sysMon.gpuTemp.toFixed(0) + "°C" : "N/D"; color: sysMon.gpuTemp >= 80 ? Theme.err : Theme.jadeSoft; font.family: Theme.fontMono; font.pixelSize: 10; font.weight: Font.Bold }
                    }
                    Rectangle { width: 1; height: 20; color: Theme.border }
                    Column {
                        spacing: 0
                        Text { text: "NVME"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 7 }
                        Text { text: sysMon.nvmeTemp > 0 ? sysMon.nvmeTemp.toFixed(0) + "°C" : "N/D"; color: sysMon.nvmeTemp >= 70 ? Theme.warn : Theme.ok; font.family: Theme.fontMono; font.pixelSize: 10; font.weight: Font.Bold }
                    }
                    Rectangle { width: 1; height: 20; color: Theme.border }
                    Column {
                        Layout.fillWidth: true
                        spacing: 0
                        Text { text: "SWAP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 7 }
                        Text { text: sysMon.swapPercent.toFixed(0) + "%"; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: 10; font.weight: Font.Bold }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Emergency Kill Switch + Lock
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    Layout.fillWidth: true
                    text: agyBridge.busy ? "PARADA (AGY ACTIVO)" : "KILL SWITCH AGY"
                    badge: "■"
                    danger: true
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: agyBridge.killActiveTask()
                }
                ActionButton {
                    text: "Bloquear"
                    accent: Theme.warn
                    implicitWidth: 82
                    implicitHeight: 30
                    fontSize: 10
                    onClicked: appLauncher.systemAction("lock")
                }
            }
        }

        // Frequent Applications Launcher Grid
        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            code: "02-B"
            title: "Lanzador de Aplicaciones"
            subtitle: "config/apps.json"
            accent: Theme.jadeGlow
            pad: 10

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: appGrid.implicitHeight
                clip: true

                GridLayout {
                    id: appGrid
                    width: parent.width
                    columns: 3
                    rowSpacing: 6
                    columnSpacing: 6

                    Repeater {
                        model: appLauncher.apps
                        delegate: Rectangle {
                            required property var modelData
                            readonly property color appCol: Theme.calmAccent(modelData.accent)
                            Layout.fillWidth: true
                            implicitHeight: 58
                            radius: 0
                            opacity: modelData.available ? 1.0 : 0.35
                            color: appArea.pressed
                                   ? Qt.rgba(appCol.r, appCol.g, appCol.b, 0.22)
                                   : (appArea.containsMouse ? Theme.surfaceAlt : Theme.voidBg)
                            border.width: 1
                            border.color: appArea.containsMouse ? appCol : Theme.border

                            Behavior on color { ColorAnimation { duration: 100 } }
                            Behavior on border.color { ColorAnimation { duration: 100 } }

                            // Left micro registration stripe
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 2
                                color: appArea.containsMouse ? appCol : Theme.borderStrong
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 8
                                anchors.topMargin: 5
                                anchors.bottomMargin: 5
                                spacing: 8

                                Rectangle {
                                    width: 30
                                    height: 30
                                    radius: 0
                                    color: Qt.rgba(appCol.r, appCol.g, appCol.b, 0.12)
                                    border.width: 1
                                    border.color: Qt.rgba(appCol.r, appCol.g, appCol.b, 0.55)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.badge
                                        color: appCol
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.name
                                        color: Theme.textBright
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.subtitle
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                    }
                                    Text {
                                        text: modelData.category
                                        color: appCol
                                        font.family: Theme.fontMono
                                        font.pixelSize: 7
                                        font.letterSpacing: 0.9
                                    }
                                }
                            }

                            MouseArea {
                                id: appArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: modelData.available ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: if (modelData.available) appLauncher.launchApp(modelData.id)
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: "CONFIG // EDITA APPS.JSON"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                    font.letterSpacing: 0.8
                }
                Item { Layout.fillWidth: true }
                ActionButton {
                    text: "Editar apps"
                    implicitWidth: 88
                    implicitHeight: 24
                    fontSize: 9
                    onClicked: appLauncher.systemAction("edit_apps")
                }
                ActionButton {
                    text: "Recargar"
                    implicitWidth: 74
                    implicitHeight: 24
                    fontSize: 9
                    onClicked: appLauncher.reload()
                }
            }
        }
    }

    // ---------- Row 2.5: Device Control & Mission Strip ----------
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 42
        radius: 0
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.border

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 0
            anchors.rightMargin: 10
            spacing: 7

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 38
                color: Theme.surface
                Rectangle {
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: Theme.borderStrong
                }
                Text {
                    anchors.centerIn: parent
                    text: "IO"
                    color: Theme.jadeGlow
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }
            }

            ActionButton {
                text: deviceCtrl.wifiEnabled ? "WI-FI: " + deviceCtrl.wifiSsid : "WI-FI OFF"
                accent: deviceCtrl.wifiEnabled ? Theme.jadeGlow : Theme.textDim
                active: deviceCtrl.wifiEnabled
                implicitWidth: 138
                implicitHeight: 26
                fontSize: 9
                onClicked: deviceCtrl.setWifi(!deviceCtrl.wifiEnabled)
            }

            ActionButton {
                text: deviceCtrl.btEnabled ? "BT ON" : "BT OFF"
                accent: deviceCtrl.btEnabled ? Theme.jadeSoft : Theme.textDim
                active: deviceCtrl.btEnabled
                muted: !deviceCtrl.btAvailable
                implicitWidth: 62
                implicitHeight: 26
                fontSize: 9
                onClicked: deviceCtrl.setBluetooth(!deviceCtrl.btEnabled)
            }

            Rectangle { width: 1; height: 20; color: Theme.borderStrong }

            Text {
                text: "BRT"
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 9
            }

            Slider {
                id: brSlider
                from: 10
                to: 100
                stepSize: 5
                value: deviceCtrl.brightnessPercent
                enabled: deviceCtrl.brightnessAvailable
                Layout.preferredWidth: 82
                onMoved: deviceCtrl.setBrightness(Math.round(value))
                background: Rectangle {
                    x: brSlider.leftPadding
                    y: brSlider.topPadding + brSlider.availableHeight / 2 - height / 2
                    width: brSlider.availableWidth
                    height: 3
                    radius: 0
                    color: Theme.borderStrong
                    Rectangle {
                        width: brSlider.visualPosition * parent.width
                        height: parent.height
                        radius: 0
                        color: Theme.warn
                    }
                }
                handle: Rectangle {
                    x: brSlider.leftPadding + brSlider.visualPosition * (brSlider.availableWidth - width)
                    y: brSlider.topPadding + brSlider.availableHeight / 2 - height / 2
                    width: 8; height: 14; radius: 0
                    color: Theme.textBright
                    border.color: Theme.warn
                    border.width: 1
                }
            }

            Text {
                Layout.preferredWidth: 30
                text: deviceCtrl.brightnessPercent + "%"
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 9
            }

            Rectangle { width: 1; height: 20; color: Theme.borderStrong }

            Repeater {
                model: [
                    { id: "power-saver", label: "ECO" },
                    { id: "balanced", label: "BAL" },
                    { id: "performance", label: "MAX" }
                ]
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.label
                    accent: modelData.id === "performance" ? Theme.warn : (modelData.id === "power-saver" ? Theme.ok : Theme.jadeGlow)
                    active: deviceCtrl.powerProfile === modelData.id
                    invertedActive: deviceCtrl.powerProfile === modelData.id
                    implicitWidth: 44
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: deviceCtrl.setPowerProfile(modelData.id)
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "MODO"
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 9
            }

            Repeater {
                model: deviceCtrl.missions
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.name
                    accent: Theme.calmAccent(modelData.accent || "#64B496")
                    active: deviceCtrl.activeMission === modelData.id
                    invertedActive: deviceCtrl.activeMission === modelData.id
                    implicitWidth: 68
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: deviceCtrl.activateMission(modelData.id)
                }
            }
        }
    }

    // ---------- Row 3: Media & Audio Bar ----------
    MediaBar {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 54
        Layout.minimumHeight: 54
    }
}
