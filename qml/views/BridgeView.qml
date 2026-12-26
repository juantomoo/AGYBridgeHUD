import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

ColumnLayout {
    id: root
    spacing: 10
    property int activeModule: 0
    property string selectedCategory: "Todas"
    property string appQuery: ""
    property var filteredApps: []

    signal openConsoleRequested()
    signal openMcpRequested()

    function refreshFilteredApps() {
        filteredApps = appLauncher.filterSystemApps(selectedCategory, appQuery)
    }

    Component.onCompleted: refreshFilteredApps()

    Connections {
        target: appLauncher
        function onSystemAppsChanged() { root.refreshFilteredApps() }
        function onAppsChanged() { root.refreshFilteredApps() }
    }

    // Proactive alert strip (only visible when triggered)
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
            HudIcon { name: "warn"; width: 14; height: 14; color: Theme.warn }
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

    // Centralized dynamic FocusStage: ONLY the active module is instantiated.
    FocusStage {
        id: stage
        Layout.fillWidth: true
        Layout.fillHeight: true
        currentIndex: root.activeModule
        onModuleChanged: (idx) => { root.activeModule = idx }
        modules: [
            { code: "01-A", title: "Telemetría", icon: "cpu",  metric: Math.round(sysMon.cpuPercent) + "%", accent: Theme.jadeGlow, comp: compTelemetry },
            { code: "01-B", title: "Núcleo IA",  icon: "ai",   metric: agyBridge.quotaExhausted ? "0%" : (agyBridge.usagePercent >= 0 ? agyBridge.usagePercent + "%" : "..."), accent: agyBridge.quotaExhausted ? Theme.err : Theme.ok, comp: compAiCore },
            { code: "01-C", title: "Favoritas",  icon: "star-fill", metric: String(appLauncher.favoriteCount), accent: Theme.warn, comp: compFavorites },
            { code: "01-D", title: "Todas",      icon: "apps", metric: String(appLauncher.systemAppsCount), accent: Theme.jadeSoft, comp: compAllApps }
        ]
    }

    // ---------- 01-A: Showcase Telemetry Module ----------
    Component {
        id: compTelemetry
        HudPanel {
            code: "01-A"
            title: "Telemetría del Equipo"
            subtitle: sysMon.hostname + " · " + sysMon.uptimeText + " · LOAD " + sysMon.loadAvg
            accent: Theme.jadeGlow
            pad: 16

            // Four large hero cryo dials
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 240
                    value: sysMon.cpuPercent
                    label: "CPU"
                    subText: sysMon.cpuTemp > 0 ? Math.round(sysMon.cpuTemp) + "°C · " + sysMon.cpuCount + "T" : sysMon.cpuCount + " hilos"
                    accent: Theme.jadeGlow
                }
                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 240
                    value: sysMon.ramPercent
                    label: "MEMORIA"
                    subText: sysMon.ramUsedGb.toFixed(1) + " / " + Math.round(sysMon.ramTotalGb) + " GB"
                    accent: Theme.jadeSoft
                }
                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 240
                    value: sysMon.diskPercent
                    label: "DISCO"
                    subText: Math.round(sysMon.diskUsedGb) + " / " + Math.round(sysMon.diskTotalGb) + " GB"
                    accent: Theme.sageMuted
                }
                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 240
                    value: sysMon.batteryPercent >= 0 ? sysMon.batteryPercent : 100
                    valueText: sysMon.batteryPercent >= 0 ? Math.round(sysMon.batteryPercent) + "%" : "AC"
                    label: sysMon.batteryPlugged ? "CARGANDO" : "BATERÍA"
                    subText: sysMon.gpuTemp > 0 ? "GPU " + Math.round(sysMon.gpuTemp) + "°C" : ""
                    accent: Theme.ok
                    invertWarning: true
                }
            }

            // Secondary oscilloscope traces + thermal strip
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 118
                spacing: 10

                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    values: sysMon.cpuHistory
                    label: "CPU %"
                    rightText: Math.round(sysMon.cpuPercent) + "%"
                    lineColor: Theme.jadeGlow
                }
                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    values: sysMon.ramHistory
                    label: "RAM %"
                    rightText: sysMon.ramUsedGb.toFixed(1) + "G"
                    lineColor: Theme.jadeSoft
                }
                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    values: sysMon.netHistory
                    autoScale: true
                    label: "RED K/S"
                    rightText: "↓" + sysMon.netDownKbps.toFixed(0) + " ↑" + sysMon.netUpKbps.toFixed(0)
                    lineColor: Theme.ok
                }
                Rectangle {
                    Layout.preferredWidth: 200
                    Layout.fillHeight: true
                    color: Theme.voidBg
                    border.width: 1
                    border.color: Theme.border
                    GridLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 12
                        Text { text: "CPU TMP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                        Text { text: sysMon.cpuTemp > 0 ? sysMon.cpuTemp.toFixed(1) + " °C" : "N/D"; color: sysMon.cpuTemp >= 82 ? Theme.err : (sysMon.cpuTemp >= 70 ? Theme.warn : Theme.jadeGlow); font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        Text { text: "GPU TMP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                        Text { text: sysMon.gpuTemp > 0 ? sysMon.gpuTemp.toFixed(1) + " °C" : "N/D"; color: sysMon.gpuTemp >= 80 ? Theme.err : Theme.jadeSoft; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        Text { text: "NVME"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                        Text { text: sysMon.nvmeTemp > 0 ? sysMon.nvmeTemp.toFixed(1) + " °C" : "N/D"; color: sysMon.nvmeTemp >= 70 ? Theme.warn : Theme.ok; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                    }
                }
            }
        }
    }

    // ---------- 01-B: Showcase AI Core & Quick Actions Module ----------
    Component {
        id: compAiCore
        HudPanel {
            code: "01-B"
            title: "Núcleo IA · Antigravity & AGY"
            subtitle: "v" + agyBridge.agyVersion + " · " + agyBridge.accountEmail
            accent: agyBridge.quotaExhausted ? Theme.err : Theme.ok
            pad: 16

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 18

                // Left hero quota dial + account summary
                ColumnLayout {
                    Layout.preferredWidth: 320
                    Layout.fillHeight: true
                    spacing: 12

                    ArcGauge {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.maximumHeight: 260
                        value: agyBridge.quotaExhausted ? 0 : (agyBridge.usagePercent >= 0 ? agyBridge.usagePercent : 0)
                        valueText: agyBridge.quotaExhausted ? "0%" : (agyBridge.usagePercent >= 0 ? agyBridge.usagePercent + "%" : "...")
                        label: agyBridge.quotaExhausted ? "AGOTADA" : "CUOTA SEMANAL"
                        subText: agyBridge.usageReset !== "--" ? "↻ " + agyBridge.usageReset.slice(0, 12) : ""
                        accent: Theme.ok
                        invertWarning: true
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 92
                        color: Theme.voidBg
                        border.width: 1
                        border.color: Theme.border
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6
                            RowLayout {
                                spacing: 8
                                Rectangle { width: 8; height: 8; color: agyBridge.antigravityRunning ? Theme.okBright : Theme.borderStrong }
                                Text {
                                    text: agyBridge.antigravityRunning ? "Antigravity 2.0 ACTIVO" : "Antigravity 2.0 en espera"
                                    color: Theme.textBright
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                            }
                            Text {
                                text: "MCP: " + agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length
                                      + "  ·  Plugins: " + agyBridge.pluginsEnabledCount
                                      + "  ·  Sesiones: " + agyBridge.localConvCount
                                color: Theme.textSoft
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: "SRV: " + agyBridge.serverStatus.toUpperCase() + "  ·  REM: " + agyBridge.remoteStatus.toUpperCase()
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        ActionButton {
                            Layout.fillWidth: true
                            iconName: "ai"
                            text: "Antigravity 2"
                            accent: Theme.jadeGlow
                            active: agyBridge.antigravityRunning
                            implicitHeight: 36
                            fontSize: 11
                            onClicked: agyBridge.launchAntigravity()
                        }
                        ActionButton {
                            iconName: "users"
                            text: agyBridge.signedIn ? (agyBridge.quotaExhausted ? "Respaldo" : "Cuenta") : "Entrar"
                            accent: agyBridge.quotaExhausted ? Theme.err : (agyBridge.signedIn ? Theme.warn : Theme.ok)
                            active: agyBridge.quotaExhausted || !agyBridge.signedIn
                            muted: agyBridge.authBusy
                            implicitWidth: 104
                            implicitHeight: 36
                            fontSize: 11
                            onClicked: agyBridge.signedIn ? agyBridge.switchAccount() : agyBridge.loginAccount()
                        }
                    }
                }

                Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Theme.border }

                // Right spacious tactical quick actions matrix
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    Text {
                        text: "ÓRDENES RÁPIDAS & ENLACES IA"
                        color: Theme.textMuted
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.5
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 2
                        rowSpacing: 10
                        columnSpacing: 10

                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "terminal"; iconSize: 18; fontSize: 13; text: "AGY Terminal"; accent: Theme.jadeGlow; onClicked: agyBridge.openAgyTerminal() }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "globe"; iconSize: 18; fontSize: 13; text: "OpenCode Hub"; accent: Theme.sageMuted; onClicked: appLauncher.launchApp("opencode") }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "code"; iconSize: 18; fontSize: 13; text: "Estado Repo"; accent: Theme.ok; onClicked: { agyBridge.runQuickAction("repo_status"); root.openConsoleRequested() } }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "pulse"; iconSize: 18; fontSize: 13; text: "Salud PC"; accent: Theme.ok; onClicked: { agyBridge.runQuickAction("system_health"); root.openConsoleRequested() } }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "list"; iconSize: 18; fontSize: 13; text: "Plan 3 Pasos"; accent: Theme.jadeGlow; onClicked: { agyBridge.runQuickAction("plan_next"); root.openConsoleRequested() } }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "server"; iconSize: 18; fontSize: 13; text: "AGY Hub :4400"; accent: Theme.jadeSoft; onClicked: agyBridge.openAgyHub() }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "mcp"; iconSize: 18; fontSize: 13; text: "Panel MCP (" + agyBridge.mcpEnabledCount + ")"; accent: Theme.jadeGlow; onClicked: root.openMcpRequested() }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "sync"; iconSize: 18; fontSize: 13; text: "Sincronizar"; accent: Theme.jadeSoft; onClicked: agyBridge.refreshAll() }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ActionButton {
                            Layout.fillWidth: true
                            iconName: "stop"
                            iconSize: 14
                            text: agyBridge.busy ? "PARADA DE EMERGENCIA (AGY ACTIVO)" : "KILL SWITCH AGY"
                            danger: true
                            implicitHeight: 38
                            fontSize: 11
                            onClicked: agyBridge.killActiveTask()
                        }
                        ActionButton {
                            iconName: "camera"
                            text: "Captura"
                            accent: Theme.sageMuted
                            implicitWidth: 116
                            implicitHeight: 38
                            fontSize: 11
                            onClicked: appLauncher.systemAction("screenshot")
                        }
                        ActionButton {
                            iconName: "lock"
                            text: "Bloquear"
                            accent: Theme.warn
                            implicitWidth: 116
                            implicitHeight: 38
                            fontSize: 11
                            onClicked: appLauncher.systemAction("lock")
                        }
                    }
                }
            }
        }
    }

    // ---------- 01-C: Favorites Launcher (Real System Icons) ----------
    Component {
        id: compFavorites
        HudPanel {
            code: "01-C"
            title: "Aplicaciones Favoritas"
            subtitle: appLauncher.favoriteCount + " fijadas · config/apps.json"
            accent: Theme.warn
            pad: 14

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: favGrid.implicitHeight
                clip: true

                GridLayout {
                    id: favGrid
                    width: parent.width
                    columns: 4
                    rowSpacing: 10
                    columnSpacing: 10

                    Repeater {
                        model: appLauncher.apps
                        delegate: Rectangle {
                            required property var modelData
                            readonly property color appCol: Theme.calmAccent(modelData.accent)
                            Layout.fillWidth: true
                            implicitHeight: 74
                            radius: 0
                            opacity: modelData.available ? 1.0 : 0.38
                            color: favMouse.pressed
                                   ? Qt.rgba(appCol.r, appCol.g, appCol.b, 0.20)
                                   : (favMouse.containsMouse ? Theme.surfaceAlt : Theme.voidBg)
                            border.width: 1
                            border.color: favMouse.containsMouse ? appCol : Theme.border

                            Behavior on color { ColorAnimation { duration: 100 } }
                            Behavior on border.color { ColorAnimation { duration: 100 } }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 3
                                color: favMouse.containsMouse ? appCol : Theme.borderStrong
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 10
                                spacing: 12

                                Image {
                                    Layout.preferredWidth: 40
                                    Layout.preferredHeight: 40
                                    sourceSize: Qt.size(40, 40)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    source: "image://sysicon/" + encodeURIComponent(modelData.icon || "application-x-executable")
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.name
                                        color: Theme.textBright
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.subtitle
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                    }
                                    Text {
                                        text: modelData.category
                                        color: appCol
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.letterSpacing: 1.0
                                    }
                                }
                            }

                            MouseArea {
                                id: favMouse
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
                    text: "Usa «01-D Todas» para buscar y fijar nuevas apps con ★"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                }
                Item { Layout.fillWidth: true }
                ActionButton {
                    iconName: "apps"
                    text: "Explorar todas (" + appLauncher.systemAppsCount + ")"
                    accent: Theme.jadeGlow
                    implicitHeight: 28
                    fontSize: 10
                    onClicked: root.activeModule = 3
                }
                ActionButton {
                    iconName: "edit"
                    text: "Editar JSON"
                    implicitHeight: 28
                    fontSize: 10
                    onClicked: appLauncher.systemAction("edit_apps")
                }
                ActionButton {
                    iconName: "sync"
                    iconOnly: true
                    implicitWidth: 32
                    implicitHeight: 28
                    onClicked: {
                        appLauncher.reload()
                        appLauncher.refreshSystemApps()
                    }
                }
            }
        }
    }

    // ---------- 01-D: Full Categorized System Launcher (OS Launcher Replacement) ----------
    Component {
        id: compAllApps
        HudPanel {
            code: "01-D"
            title: "Todas las Aplicaciones"
            subtitle: root.filteredApps.length + " de " + appLauncher.systemAppsCount + " instaladas"
            accent: Theme.jadeSoft
            pad: 12

            // Search bar + category tabs
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    color: Theme.voidBg
                    border.width: 1
                    border.color: searchBox.activeFocus ? Theme.jadeGlow : Theme.borderStrong

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 8
                        HudIcon { name: "search"; width: 15; height: 15; color: searchBox.activeFocus ? Theme.jadeGlow : Theme.textMuted }
                        TextInput {
                            id: searchBox
                            Layout.fillWidth: true
                            color: Theme.textBright
                            font.family: Theme.fontDisplay
                            font.pixelSize: 13
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            text: root.appQuery
                            onTextChanged: {
                                root.appQuery = text
                                root.refreshFilteredApps()
                            }
                            Keys.onReturnPressed: {
                                if (root.filteredApps.length > 0) {
                                    appLauncher.launchDesktopApp(root.filteredApps[0].desktopId)
                                }
                            }
                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: !searchBox.text && !searchBox.activeFocus
                                text: "Buscar aplicación, categoría o comando (Enter abre la primera)..."
                                color: Theme.textDim
                                font.family: Theme.fontBody
                                font.pixelSize: 12
                            }
                        }
                        ActionButton {
                            visible: searchBox.text.length > 0
                            iconName: "close"
                            iconOnly: true
                            iconSize: 11
                            implicitWidth: 24
                            implicitHeight: 24
                            onClicked: searchBox.text = ""
                        }
                    }
                }

                ActionButton {
                    iconName: "sync"
                    text: "Reescanear"
                    implicitHeight: 36
                    fontSize: 10
                    onClicked: {
                        appLauncher.refreshSystemApps()
                        root.refreshFilteredApps()
                    }
                }
            }

            // Category filter strip
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                contentWidth: catRow.implicitWidth
                contentHeight: 30
                clip: true

                Row {
                    id: catRow
                    spacing: 5
                    Repeater {
                        model: appLauncher.systemCategories
                        delegate: ActionButton {
                            required property string modelData
                            text: modelData
                            accent: Theme.jadeGlow
                            active: root.selectedCategory === modelData
                            invertedActive: root.selectedCategory === modelData
                            implicitHeight: 26
                            fontSize: 9
                            onClicked: {
                                root.selectedCategory = modelData
                                root.refreshFilteredApps()
                            }
                        }
                    }
                }
            }

            // Virtualized GridView (minimal RAM even for 300+ system apps!)
            GridView {
                id: allGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.max(220, Math.floor(width / Math.max(3, Math.floor(width / 250))))
                cellHeight: 62
                model: root.filteredApps
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Item {
                    required property var modelData
                    width: allGrid.cellWidth
                    height: allGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        color: itemMouse.containsMouse ? Theme.surfaceAlt : Theme.voidBg
                        border.width: 1
                        border.color: itemMouse.containsMouse ? Theme.jadeGlow : Theme.border

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appLauncher.launchDesktopApp(modelData.desktopId)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 10

                            Image {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                sourceSize: Qt.size(34, 34)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                                source: "image://sysicon/" + encodeURIComponent(modelData.icon || "application-x-executable")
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
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.subtitle ? (modelData.category + " · " + modelData.subtitle) : modelData.category
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                }
                            }

                            // Pin/unpin favorite star button
                            Rectangle {
                                z: 5
                                width: 26
                                height: 26
                                color: starMouse.containsMouse ? Theme.surface : "transparent"
                                border.width: starMouse.containsMouse ? 1 : 0
                                border.color: Theme.warn
                                HudIcon {
                                    anchors.centerIn: parent
                                    name: modelData.isFavorite ? "star-fill" : "star"
                                    width: 14
                                    height: 14
                                    color: modelData.isFavorite ? Theme.warn : Theme.textDim
                                }
                                MouseArea {
                                    id: starMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appLauncher.toggleFavorite(modelData.desktopId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------- Persistent Icon-Driven Device Control Strip ----------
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
                Layout.preferredWidth: 40
                color: Theme.surface
                Rectangle {
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: Theme.borderStrong
                }
                HudIcon {
                    anchors.centerIn: parent
                    name: "sliders"
                    width: 15
                    height: 15
                    color: Theme.jadeGlow
                }
            }

            ActionButton {
                iconName: deviceCtrl.wifiEnabled ? "wifi" : "wifi-off"
                text: deviceCtrl.wifiEnabled ? deviceCtrl.wifiSsid : "OFF"
                accent: deviceCtrl.wifiEnabled ? Theme.jadeGlow : Theme.textDim
                active: deviceCtrl.wifiEnabled
                implicitWidth: Math.min(160, Math.max(92, deviceCtrl.wifiSsid.length * 7 + 44))
                implicitHeight: 28
                fontSize: 9
                onClicked: deviceCtrl.setWifi(!deviceCtrl.wifiEnabled)
            }

            ActionButton {
                iconName: deviceCtrl.btEnabled ? "bt" : "bt-off"
                iconOnly: true
                iconSize: 15
                accent: deviceCtrl.btEnabled ? Theme.jadeSoft : Theme.textDim
                active: deviceCtrl.btEnabled
                muted: !deviceCtrl.btAvailable
                implicitWidth: 32
                implicitHeight: 28
                onClicked: deviceCtrl.setBluetooth(!deviceCtrl.btEnabled)
            }

            Rectangle { width: 1; height: 20; color: Theme.borderStrong }

            HudIcon { name: "sun"; width: 14; height: 14; color: Theme.warn }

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
                    { id: "power-saver", icon: "eco", col: Theme.ok },
                    { id: "balanced",    icon: "bal", col: Theme.jadeGlow },
                    { id: "performance", icon: "max", col: Theme.warn }
                ]
                delegate: ActionButton {
                    required property var modelData
                    iconName: modelData.icon
                    iconOnly: true
                    iconSize: 14
                    accent: modelData.col
                    active: deviceCtrl.powerProfile === modelData.id
                    invertedActive: deviceCtrl.powerProfile === modelData.id
                    implicitWidth: 32
                    implicitHeight: 28
                    onClicked: deviceCtrl.setPowerProfile(modelData.id)
                }
            }

            Item { Layout.fillWidth: true }

            HudIcon { name: "focus"; width: 13; height: 13; color: Theme.textMuted }

            Repeater {
                model: deviceCtrl.missions
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.name
                    accent: Theme.calmAccent(modelData.accent || "#64B496")
                    active: deviceCtrl.activeMission === modelData.id
                    invertedActive: deviceCtrl.activeMission === modelData.id
                    implicitWidth: 68
                    implicitHeight: 28
                    fontSize: 9
                    onClicked: deviceCtrl.activateMission(modelData.id)
                }
            }
        }
    }

    // ---------- Persistent Graphic Media & Audio Bar ----------
    MediaBar {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 50
        Layout.minimumHeight: 50
    }
}
