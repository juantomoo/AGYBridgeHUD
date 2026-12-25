import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 12
    signal openConsoleRequested()
    signal openMcpRequested()

    // ---------- Proactive Alert Banner (only visible when triggered) ----------
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 30
        visible: deviceCtrl.alerts.length > 0
        radius: 6
        color: "#1F160A"
        border.width: 1
        border.color: "#F59E0B"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10
            Text {
                text: "⚠"
                color: "#F59E0B"
                font.pixelSize: 12
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: {
                    var msgs = []
                    for (var i = 0; i < deviceCtrl.alerts.length; i++) msgs.push(deviceCtrl.alerts[i].text)
                    return msgs.join("  ·  ")
                }
                color: "#FDE68A"
                font.family: "JetBrains Mono"
                font.pixelSize: 10
            }
        }
    }

    // ---------- Row 1: Telemetry & AGY Core Status ----------
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 152
        Layout.minimumHeight: 146
        Layout.maximumHeight: 162
        spacing: 12

        // PC Gauges
        HudPanel {
            Layout.fillWidth: true
            Layout.preferredWidth: 56
            Layout.fillHeight: true
            title: "Telemetría del Equipo"
            subtitle: sysMon.hostname + " · " + sysMon.uptimeText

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
                    subText: sysMon.cpuTemp > 0 ? Math.round(sysMon.cpuTemp) + "°C" : sysMon.cpuCount + " hilos"
                    accent: "#22D3EE"
                }

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    value: sysMon.ramPercent
                    label: "RAM"
                    subText: sysMon.ramUsedGb.toFixed(1) + "/" + Math.round(sysMon.ramTotalGb) + "G"
                    accent: "#38BDF8"
                }

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    value: sysMon.diskPercent
                    label: "DISCO"
                    subText: Math.round(sysMon.diskUsedGb) + "/" + Math.round(sysMon.diskTotalGb) + "G"
                    accent: "#818CF8"
                }

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 112
                    value: sysMon.batteryPercent >= 0 ? sysMon.batteryPercent : 100
                    valueText: sysMon.batteryPercent >= 0 ? Math.round(sysMon.batteryPercent) + "%" : "AC"
                    label: sysMon.batteryPlugged ? "ENERGÍA+" : "BATERÍA"
                    subText: sysMon.gpuTemp > 0 ? "GPU " + Math.round(sysMon.gpuTemp) + "°" : ""
                    accent: "#10B981"
                    invertWarning: true
                }
            }
        }

        // AGY & Antigravity Core Status
        HudPanel {
            Layout.fillWidth: true
            Layout.preferredWidth: 44
            Layout.fillHeight: true
            title: "Núcleo IA · Antigravity & AGY"
            subtitle: "v" + agyBridge.agyVersion
            accent: "#10B981"

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                ArcGauge {
                    Layout.preferredWidth: 110
                    Layout.preferredHeight: 110
                    Layout.alignment: Qt.AlignVCenter
                    value: agyBridge.quotaExhausted ? 0 : (agyBridge.usagePercent >= 0 ? agyBridge.usagePercent : 0)
                    valueText: agyBridge.quotaExhausted ? "0%" : (agyBridge.usagePercent >= 0 ? agyBridge.usagePercent + "%" : "...")
                    label: agyBridge.quotaExhausted ? "AGOTADA" : "CUOTA"
                    subText: agyBridge.usageReset !== "--" ? "↻ " + agyBridge.usageReset.slice(0, 10) : ""
                    accent: "#10B981"
                    invertWarning: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        Rectangle {
                            width: 8; height: 8; radius: 4
                            color: agyBridge.antigravityRunning ? "#10B981" : "#64748B"
                        }
                        Text {
                            text: agyBridge.antigravityRunning ? "Antigravity 2.0 ACTIVO" : "Antigravity 2.0 en espera"
                            color: "#EAF4FF"
                            font.family: "Noto Sans"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        text: "MCP activos: " + agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length
                              + "  ·  Sesiones locales: " + agyBridge.localConvCount
                        color: "#7BA2C4"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: agyBridge.accountEmail + "  ·  Srv: " + agyBridge.serverStatus + "  ·  Rem: " + agyBridge.remoteStatus
                        color: agyBridge.quotaExhausted ? "#FB7185" : (agyBridge.signedIn ? "#6E8EAD" : "#F59E0B")
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        ActionButton {
                            text: "Antigravity 2"
                            badge: "AG"
                            accent: "#22D3EE"
                            active: agyBridge.antigravityRunning
                            Layout.fillWidth: true
                            implicitHeight: 28
                            fontSize: 10
                            onClicked: agyBridge.launchAntigravity()
                        }
                        ActionButton {
                            text: agyBridge.signedIn ? (agyBridge.quotaExhausted ? "Respaldo" : "Cuenta") : "Entrar"
                            accent: agyBridge.quotaExhausted ? "#F43F5E" : (agyBridge.signedIn ? "#F59E0B" : "#10B981")
                            active: agyBridge.quotaExhausted || !agyBridge.signedIn
                            muted: agyBridge.authBusy
                            implicitWidth: 74
                            implicitHeight: 28
                            fontSize: 10
                            onClicked: agyBridge.signedIn ? agyBridge.switchAccount() : agyBridge.loginAccount()
                        }
                        ActionButton {
                            text: "MCP (" + agyBridge.mcpEnabledCount + ")"
                            accent: "#10B981"
                            implicitWidth: 74
                            implicitHeight: 28
                            fontSize: 10
                            onClicked: root.openMcpRequested()
                        }
                    }
                }
            }
        }
    }

    // ---------- Row 2: Quick Actions & Favorite Apps ----------
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 12

        // Quick Actions Column
        HudPanel {
            Layout.fillWidth: false
            Layout.preferredWidth: 410
            Layout.minimumWidth: 370
            Layout.fillHeight: true
            title: "Acciones Rápidas"
            subtitle: "IA · SISTEMA"
            accent: "#F59E0B"

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 8
                columnSpacing: 8

                ActionButton {
                    Layout.fillWidth: true
                    text: "AGY Terminal"
                    badge: "CLI"
                    accent: "#38BDF8"
                    onClicked: agyBridge.openAgyTerminal()
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "OpenCode Hub"
                    badge: "OC"
                    accent: "#818CF8"
                    onClicked: appLauncher.launchApp("opencode")
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Estado Repo"
                    badge: "IA"
                    accent: "#10B981"
                    onClicked: {
                        agyBridge.runQuickAction("repo_status")
                        root.openConsoleRequested()
                    }
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Salud PC"
                    badge: "DX"
                    accent: "#10B981"
                    onClicked: {
                        agyBridge.runQuickAction("system_health")
                        root.openConsoleRequested()
                    }
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Plan 3 Pasos"
                    badge: "PL"
                    accent: "#22D3EE"
                    onClicked: {
                        agyBridge.runQuickAction("plan_next")
                        root.openConsoleRequested()
                    }
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "AGY Hub :4400"
                    badge: "WB"
                    accent: "#38BDF8"
                    onClicked: agyBridge.openAgyHub()
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Sincronizar"
                    badge: "↻"
                    accent: "#22D3EE"
                    onClicked: agyBridge.refreshAll()
                }
                ActionButton {
                    Layout.fillWidth: true
                    text: "Captura"
                    badge: "SC"
                    accent: "#F472B6"
                    onClicked: appLauncher.systemAction("screenshot")
                }
            }

            // Live sparklines inside quick panel
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 68
                spacing: 8
                Sparkline {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 68
                    values: sysMon.cpuHistory
                    label: "CPU %"
                    rightText: Math.round(sysMon.cpuPercent) + "%"
                    lineColor: "#22D3EE"
                }
                Sparkline {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 68
                    values: sysMon.netHistory
                    autoScale: true
                    label: "RED"
                    rightText: "↓" + sysMon.netDownKbps.toFixed(0) + " ↑" + sysMon.netUpKbps.toFixed(0) + " K/s"
                    lineColor: "#10B981"
                }
            }

            Item { Layout.fillHeight: true }

            // Emergency Kill Switch + Lock
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ActionButton {
                    Layout.fillWidth: true
                    text: agyBridge.busy ? "PARADA DE EMERGENCIA (AGY ACTIVO)" : "PARADA / KILL AGY"
                    badge: "■"
                    danger: true
                    onClicked: agyBridge.killActiveTask()
                }
                ActionButton {
                    text: "Bloquear"
                    accent: "#F59E0B"
                    implicitWidth: 88
                    onClicked: appLauncher.systemAction("lock")
                }
            }
        }

        // Frequent Applications Launcher Grid
        HudPanel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            title: "Lanzador de Aplicaciones"
            subtitle: "config/apps.json"
            accent: "#38BDF8"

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
                    columnSpacing: 8

                    Repeater {
                        model: appLauncher.apps
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 50
                            radius: 6
                            opacity: modelData.available ? 1.0 : 0.35
                            color: appArea.pressed
                                   ? Qt.rgba(Qt.color(modelData.accent).r, Qt.color(modelData.accent).g, Qt.color(modelData.accent).b, 0.22)
                                   : (appArea.containsMouse ? "#132236" : "#0A1320")
                            border.width: 1
                            border.color: appArea.containsMouse ? modelData.accent : "#1A2E46"

                            Behavior on color { ColorAnimation { duration: 110 } }
                            Behavior on border.color { ColorAnimation { duration: 110 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                anchors.topMargin: 6
                                anchors.bottomMargin: 6
                                spacing: 9

                                Rectangle {
                                    width: 34
                                    height: 34
                                    radius: 6
                                    color: Qt.rgba(Qt.color(modelData.accent).r, Qt.color(modelData.accent).g, Qt.color(modelData.accent).b, 0.14)
                                    border.width: 1
                                    border.color: modelData.accent
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.badge
                                        color: modelData.accent
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 12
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
                                        color: "#EAF4FF"
                                        font.family: "Noto Sans"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.subtitle
                                        color: "#6E8EAD"
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 9
                                    }
                                    Text {
                                        text: modelData.category
                                        color: modelData.accent
                                        font.family: "Exo 2"
                                        font.pixelSize: 8
                                        font.letterSpacing: 1.0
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
                spacing: 8
                Text {
                    text: "Edita apps.json para fijar tus accesos favoritos"
                    color: "#5E7B98"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 9
                }
                Item { Layout.fillWidth: true }
                ActionButton {
                    text: "Editar apps"
                    implicitWidth: 94
                    implicitHeight: 26
                    fontSize: 10
                    onClicked: appLauncher.systemAction("edit_apps")
                }
                ActionButton {
                    text: "Recargar"
                    implicitWidth: 80
                    implicitHeight: 26
                    fontSize: 10
                    onClicked: appLauncher.reload()
                }
            }
        }
    }

    // ---------- Row 2.5: Device Control & Mission Modes ----------
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 46
        radius: 8
        color: "#09121E"
        border.width: 1
        border.color: "#1B314C"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            ActionButton {
                text: deviceCtrl.wifiEnabled ? "WI-FI: " + deviceCtrl.wifiSsid : "WI-FI OFF"
                accent: deviceCtrl.wifiEnabled ? "#10B981" : "#64748B"
                active: deviceCtrl.wifiEnabled
                implicitWidth: 148
                implicitHeight: 28
                fontSize: 9
                onClicked: deviceCtrl.setWifi(!deviceCtrl.wifiEnabled)
            }

            ActionButton {
                text: deviceCtrl.btEnabled ? "BT ON" : "BT OFF"
                accent: deviceCtrl.btEnabled ? "#38BDF8" : "#64748B"
                active: deviceCtrl.btEnabled
                muted: !deviceCtrl.btAvailable
                implicitWidth: 68
                implicitHeight: 28
                fontSize: 9
                onClicked: deviceCtrl.setBluetooth(!deviceCtrl.btEnabled)
            }

            Rectangle { width: 1; height: 22; color: "#1B314C" }

            Text {
                text: "BRILLO"
                color: "#6E8EAD"
                font.family: "Exo 2"
                font.pixelSize: 9
                font.letterSpacing: 0.8
            }

            Slider {
                id: brSlider
                from: 10
                to: 100
                stepSize: 5
                value: deviceCtrl.brightnessPercent
                enabled: deviceCtrl.brightnessAvailable
                Layout.preferredWidth: 88
                onMoved: deviceCtrl.setBrightness(Math.round(value))
                background: Rectangle {
                    x: brSlider.leftPadding
                    y: brSlider.topPadding + brSlider.availableHeight / 2 - height / 2
                    width: brSlider.availableWidth
                    height: 4
                    radius: 2
                    color: "#172A40"
                    Rectangle {
                        width: brSlider.visualPosition * parent.width
                        height: parent.height
                        radius: 2
                        color: "#F59E0B"
                    }
                }
                handle: Rectangle {
                    x: brSlider.leftPadding + brSlider.visualPosition * (brSlider.availableWidth - width)
                    y: brSlider.topPadding + brSlider.availableHeight / 2 - height / 2
                    width: 12; height: 12; radius: 6
                    color: "#EAF4FF"
                    border.color: "#F59E0B"
                    border.width: 2
                }
            }

            Text {
                Layout.preferredWidth: 32
                text: deviceCtrl.brightnessPercent + "%"
                color: "#CBE4F9"
                font.family: "JetBrains Mono"
                font.pixelSize: 9
            }

            Rectangle { width: 1; height: 22; color: "#1B314C" }

            // Power profiles
            Repeater {
                model: [
                    { id: "power-saver", label: "ECO" },
                    { id: "balanced", label: "BAL" },
                    { id: "performance", label: "MAX" }
                ]
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.label
                    accent: modelData.id === "performance" ? "#F59E0B" : (modelData.id === "power-saver" ? "#10B981" : "#22D3EE")
                    active: deviceCtrl.powerProfile === modelData.id
                    implicitWidth: 46
                    implicitHeight: 28
                    fontSize: 9
                    onClicked: deviceCtrl.setPowerProfile(modelData.id)
                }
            }

            Item { Layout.fillWidth: true }

            // Mission modes
            Text {
                text: "MODO"
                color: "#6E8EAD"
                font.family: "Exo 2"
                font.pixelSize: 9
                font.letterSpacing: 0.8
            }

            Repeater {
                model: deviceCtrl.missions
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.name
                    accent: modelData.accent || "#22D3EE"
                    active: deviceCtrl.activeMission === modelData.id
                    implicitWidth: 74
                    implicitHeight: 28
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
        Layout.preferredHeight: 62
        Layout.minimumHeight: 62
    }
}
