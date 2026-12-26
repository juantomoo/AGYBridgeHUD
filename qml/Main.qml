import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "theme"
import "components"
import "views"

Window {
    id: win
    width: 1320
    height: 800
    minimumWidth: 1080
    minimumHeight: 650
    visible: true
    title: "AGY Bridge HUD — Puente de Mando"
    color: Theme.voidBg
    flags: Qt.Window | Qt.FramelessWindowHint | (agyBridge.alwaysOnTop ? Qt.WindowStaysOnTopHint : 0)

    property int currentTab: 0
    property int activeModule: 0
    property bool paletteOpen: false

    onPaletteOpenChanged: {
        if (paletteOpen) cmdPalette.open()
        else if (cmdPalette.visible) cmdPalette.close()
    }

    onVisibleChanged: bridgeHost.setWindowActivity(win.visible, win.currentTab)
    onCurrentTabChanged: {
        activeModule = 0
        bridgeHost.setWindowActivity(win.visible, win.currentTab)
    }

    property string toastText: ""
    property string toastLevel: "ok"
    property bool toastVisible: false

    readonly property var tabMeta: [
        { code: "CR-01", tag: "PUENTE",     sub: "CORE BRIDGE",    icon: "ai",       file: "views/BridgeView.qml",    tip: "CR-01 · PUENTE (Ctrl+1): Telemetría del PC, lanzador de favoritas y todas las apps del sistema, controles rápidos y multimedia." },
        { code: "AG-02", tag: "AGY BRIDGE", sub: "AI CORE & MCP",  icon: "terminal", file: "views/AgyBridgeView.qml", tip: "AG-02 · AGY BRIDGE (Ctrl+2): Núcleo IA, cuota, consola stream-json, parámetros, servidores MCP, plugins, conversaciones y control remoto." },
        { code: "SY-03", tag: "SISTEMA",    sub: "HW TELEMETRY",   icon: "cpu",      file: "views/SystemView.qml",    tip: "SY-03 · SISTEMA (Ctrl+3): Históricos de CPU/RAM/Red, sensores térmicos hwmon, núcleos y procesos con guardia crítica." },
        { code: "DB-04", tag: "DEBUG",      sub: "DIAGNOSTICS",    icon: "pulse",    file: "views/DebugView.qml",     tip: "DB-04 · DEBUG (Ctrl+4): Flujo de eventos en vivo, filtros, recarga QML en caliente, auto-test y snapshots." },
        { code: "VZ-05", tag: "VOZ",        sub: "AUDIO LINK",     icon: "voice",    file: "views/VoiceView.qml",     tip: "VZ-05 · VOZ (Ctrl+5): Asistente offline «Hola Xisqua» (Vosk + Whisper ES + Piper neural), prueba rápida y personalización." }
    ]

    function openSection(tabIdx, moduleIdx) {
        if (win.currentTab === tabIdx) {
            win.activeModule = moduleIdx
            if (viewLoader.item && viewLoader.item.hasOwnProperty("activeModule")) {
                viewLoader.item.activeModule = moduleIdx
            }
        } else {
            win.currentTab = tabIdx
            win.activeModule = moduleIdx
        }
    }

    function showToast(level, msg) {
        toastLevel = level
        toastText = msg
        toastVisible = true
        toastTimer.restart()
    }

    function toggleMax() {
        if (win.visibility === Window.Maximized) win.showNormal()
        else win.showMaximized()
    }

    Timer {
        id: toastTimer
        interval: 3400
        onTriggered: win.toastVisible = false
    }

    Timer {
        id: clockTimer
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            clockText.text = Qt.formatDateTime(new Date(), "hh:mm:ss")
            dateText.text = Qt.formatDateTime(new Date(), "dd MMM").toUpperCase()
        }
    }

    Connections {
        target: agyBridge
        function onNotice(level, message) { win.showToast(level, message) }
    }
    Connections {
        target: mediaCtrl
        function onNotice(level, message) { win.showToast(level, message) }
    }
    Connections {
        target: appLauncher
        function onNotice(level, message) { win.showToast(level, message) }
    }
    Connections {
        target: sysMon
        function onNotice(level, message) { win.showToast(level, message) }
    }
    Connections {
        target: deviceCtrl
        function onNotice(level, message) { win.showToast(level, message) }
    }
    Connections {
        target: bridgeHost
        function onNotice(level, message) { win.showToast(level, message) }
    }
    Connections {
        target: voiceCtrl
        function onNotice(level, message) { win.showToast(level, message) }
    }
    Connections {
        target: kdeCtrl
        function onNotice(level, message) { win.showToast(level, message) }
    }

    Shortcut { sequence: "Ctrl+K"; onActivated: win.paletteOpen = !win.paletteOpen }
    Shortcut { sequence: "Escape"; onActivated: { if (win.paletteOpen) win.paletteOpen = false; else win.hide() } }
    Shortcut { sequence: "Ctrl+1"; onActivated: win.currentTab = 0 }
    Shortcut { sequence: "Ctrl+2"; onActivated: win.currentTab = 1 }
    Shortcut { sequence: "Ctrl+3"; onActivated: win.currentTab = 2 }
    Shortcut { sequence: "Ctrl+4"; onActivated: win.currentTab = 3 }
    Shortcut { sequence: "Ctrl+5"; onActivated: win.currentTab = 4 }

    Rectangle {
        anchors.fill: parent
        color: Theme.windowBg
        border.width: 1
        border.color: Theme.borderStrong

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // ---------- Silo S3 Top Navigation Rail ----------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                color: Theme.deepBg

                MouseArea {
                    anchors.fill: parent
                    onPressed: win.startSystemMove()
                    onDoubleClicked: win.toggleMax()
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.borderStrong
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 0
                    anchors.rightMargin: 8
                    spacing: 12

                    Rectangle {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 184
                        color: Theme.text

                        HoverHandler { id: brandHover }
                        HudTip {
                            y: parent.height + 4
                            visible: brandHover.hovered
                            text: "AGY Bridge HUD V4.3 · Arrastra la barra superior para mover la ventana o haz doble clic para maximizar."
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Rectangle {
                                width: 6
                                height: 6
                                radius: 0
                                color: agyBridge.busy ? Theme.warn : (agyBridge.quotaExhausted ? Theme.err : Theme.jade)
                            }
                            Text {
                                text: "AGY // BRIDGE"
                                color: Theme.textInvert
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.letterSpacing: 1.4
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "V4.3"
                                color: Theme.jade
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }
                    }

                    Text {
                        text: (agyBridge.busy ? "TX" : (agyBridge.quotaExhausted ? "QUOTA 0%" : "NOMINAL"))
                              + "  ›  " + win.tabMeta[win.currentTab].code
                              + "  ›  " + win.tabMeta[win.currentTab].sub
                        color: agyBridge.busy ? Theme.warn : (agyBridge.quotaExhausted ? Theme.err : Theme.jadeGlow)
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.letterSpacing: 0.8
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.hairline
                        opacity: 0.55
                    }

                    // Primary 5-sector navigation tabs
                    RowLayout {
                        spacing: 3
                        Repeater {
                            model: win.tabMeta
                            delegate: Rectangle {
                                required property int index
                                required property var modelData
                                readonly property bool isActive: win.currentTab === index
                                readonly property bool alertDot: (index === 3 && debugBus.errorCount > 0)
                                                                 || (index === 1 && agyBridge.busy)
                                                                 || (index === 4 && voiceCtrl.state === "awake")
                                readonly property color dotCol: index === 3 ? Theme.err : Theme.warn

                                Layout.preferredHeight: 28
                                Layout.preferredWidth: tabRow.implicitWidth + 16
                                radius: 0
                                color: isActive ? Theme.text : (tabMouse.containsMouse ? Theme.surfaceAlt : "transparent")
                                border.width: isActive ? 0 : (tabMouse.containsMouse ? 1 : 0)
                                border.color: Theme.borderStrong

                                Row {
                                    id: tabRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    HudIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: modelData.icon
                                        width: 13
                                        height: 13
                                        color: isActive ? Theme.textInvert : (tabMouse.containsMouse ? Theme.textBright : Theme.textMuted)
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: index === 4 && voiceCtrl.running
                                              ? voiceCtrl.assistantName.toUpperCase()
                                              : (index === 3 && debugBus.errorCount > 0 ? "DBG·" + debugBus.errorCount : modelData.tag)
                                        color: isActive ? Theme.textInvert : (tabMouse.containsMouse ? Theme.textBright : Theme.textMuted)
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        font.weight: isActive ? Font.Bold : Font.Medium
                                        font.letterSpacing: 1.0
                                    }
                                    Rectangle {
                                        visible: alertDot || (index === 4 && voiceCtrl.running)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 5
                                        height: 5
                                        radius: 0
                                        color: alertDot ? dotCol : Theme.jadeGlow
                                    }
                                }

                                MouseArea {
                                    id: tabMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.currentTab = index
                                }

                                HudTip {
                                    visible: tabMouse.containsMouse
                                    text: modelData.tip
                                }
                            }
                        }
                    }

                    Rectangle { width: 1; height: 18; color: Theme.borderStrong }

                    RowLayout {
                        spacing: 6
                        Text {
                            id: clockText
                            color: Theme.textBright
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                        Text {
                            id: dateText
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                        }
                    }

                    ActionButton {
                        iconName: "search"
                        text: "⌘K"
                        tip: "Abrir paleta rápida de comandos (Ctrl+K): buscar apps, módulos, misiones, acciones KDE u órdenes para AGY."
                        accent: Theme.jadeGlow
                        implicitWidth: 48
                        implicitHeight: 24
                        fontSize: 9
                        onClicked: win.paletteOpen = !win.paletteOpen
                    }

                    RowLayout {
                        spacing: 3
                        ActionButton {
                            iconName: "pin"
                            iconOnly: true
                            iconSize: 13
                            tip: agyBridge.alwaysOnTop ? "Desfijar ventana (dejar de mantener encima)." : "Fijar ventana siempre encima de otras aplicaciones."
                            accent: agyBridge.alwaysOnTop ? Theme.warn : Theme.textDim
                            active: agyBridge.alwaysOnTop
                            invertedActive: agyBridge.alwaysOnTop
                            implicitWidth: 26
                            implicitHeight: 24
                            onClicked: agyBridge.setAlwaysOnTop(!agyBridge.alwaysOnTop)
                        }
                        ActionButton {
                            iconName: "min"
                            iconOnly: true
                            iconSize: 12
                            tip: "Minimizar ventana."
                            implicitWidth: 26
                            implicitHeight: 24
                            onClicked: win.showMinimized()
                        }
                        ActionButton {
                            iconName: "win-max"
                            iconOnly: true
                            iconSize: 12
                            tip: "Maximizar o restaurar tamaño de ventana."
                            implicitWidth: 26
                            implicitHeight: 24
                            onClicked: win.toggleMax()
                        }
                        ActionButton {
                            iconName: "close"
                            iconOnly: true
                            iconSize: 12
                            tip: "Cerrar completamente AGY Bridge HUD y detener el worker de voz. (Usa Esc para solo ocultar.)"
                            danger: true
                            implicitWidth: 26
                            implicitHeight: 24
                            onClicked: bridgeHost.requestQuit()
                        }
                    }
                }
            }

            // ---------- Body: 3BP Left Index Rail + Lazy Active View ----------
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 184
                    Layout.minimumWidth: 178
                    color: Theme.deepBg

                    Rectangle {
                        anchors.right: parent.right
                        width: 1
                        height: parent.height
                        color: Theme.border
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 14
                        anchors.bottomMargin: 10
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "SECTOR // 0" + (win.currentTab + 1)
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: 8
                                    font.letterSpacing: 1.0
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle { width: 4; height: 4; color: Theme.jadeGlow }
                                Rectangle { width: 4; height: 4; color: Theme.borderStrong }
                            }
                            Text {
                                text: win.tabMeta[win.currentTab].code
                                color: Theme.textBright
                                font.family: Theme.fontMono
                                font.pixelSize: 30
                                font.weight: Font.Medium
                                font.letterSpacing: 1.5
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Theme.borderStrong
                            }
                            Text {
                                text: win.tabMeta[win.currentTab].sub
                                color: Theme.jadeGlow
                                font.family: Theme.fontDisplay
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1.6
                            }
                        }

                        // Clickable subsystem shortcuts in left rail
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 7

                            Repeater {
                                model: [
                                    { icon: "cpu",   name: "SYSTEM",  status: deviceCtrl.alerts.length > 0 ? "ALERT" : "OK", col: deviceCtrl.alerts.length > 0 ? Theme.warn : Theme.jadeGlow, detail: sysMon.hostname, tab: 2, mod: 0, tip: "Abrir SY-03 SISTEMA: históricos, temperaturas y procesos." },
                                    { icon: "ai",    name: "AGY CLI", status: agyBridge.quotaExhausted ? "0%" : (agyBridge.busy ? "TX" : "RDY"), col: agyBridge.quotaExhausted ? Theme.err : (agyBridge.busy ? Theme.warn : Theme.ok), detail: "v" + agyBridge.agyVersion, tab: 1, mod: 0, tip: "Abrir AG-02 Núcleo IA: cuota, cuenta activa y acciones rápidas." },
                                    { icon: "mcp",   name: "MCP",     status: agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length, col: agyBridge.mcpEnabledCount > 0 ? Theme.jadeGlow : Theme.textDim, detail: agyBridge.pluginsEnabledCount + " plugins", tab: 1, mod: 3, tip: "Abrir AG-02 · Servidores MCP y plugins integrados." },
                                    { icon: "voice", name: "VOICE",   status: voiceCtrl.state === "awake" ? "LIVE" : (voiceCtrl.running ? "ON" : "OFF"), col: voiceCtrl.state === "awake" ? Theme.warn : (voiceCtrl.running ? Theme.jadeGlow : Theme.textDim), detail: voiceCtrl.assistantName, tab: 4, mod: 0, tip: "Abrir VZ-05 VOZ: estado del asistente «Hola Xisqua»." },
                                    { icon: deviceCtrl.wifiEnabled ? "wifi" : "wifi-off", name: "NET", status: deviceCtrl.wifiEnabled ? "UP" : "OFF", col: deviceCtrl.wifiEnabled ? Theme.ok : Theme.textDim, detail: deviceCtrl.wifiEnabled ? deviceCtrl.wifiSsid : "sin red", tab: 0, mod: 0, tip: "Estado de la red Wi-Fi (clic para volver a CR-01 PUENTE)." }
                                ]
                                delegate: Item {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: subRow.implicitHeight + 4

                                    RowLayout {
                                        id: subRow
                                        anchors.fill: parent
                                        spacing: 7
                                        HudIcon {
                                            name: modelData.icon
                                            width: 13
                                            height: 13
                                            color: modelData.col
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: modelData.name
                                                    color: subMouse.containsMouse ? Theme.textBright : Theme.textSoft
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 9
                                                    font.weight: Font.DemiBold
                                                    font.letterSpacing: 0.7
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: modelData.status
                                                    color: modelData.col
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: modelData.detail
                                                color: Theme.textDim
                                                font.family: Theme.fontMono
                                                font.pixelSize: 8
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: subMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.openSection(modelData.tab, modelData.mod)
                                    }

                                    HudTip {
                                        visible: subMouse.containsMouse
                                        text: modelData.tip
                                    }
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                text: "NODE MONITOR"
                                color: Theme.textMuted
                                font.family: Theme.fontDisplay
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1.3
                            }
                            HexCluster {
                                Layout.alignment: Qt.AlignHCenter
                                cpuPct: sysMon.cpuPercent
                                ramPct: sysMon.ramPercent
                                diskPct: sysMon.diskPercent
                                cpuTemp: sysMon.cpuTemp
                                agyActive: agyBridge.busy
                                voiceActive: voiceCtrl.running
                                quotaAlert: agyBridge.quotaExhausted
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            ActionButton {
                                Layout.fillWidth: true
                                iconName: deviceCtrl.wifiEnabled ? "wifi" : "wifi-off"
                                iconOnly: true
                                iconSize: 14
                                tip: deviceCtrl.wifiEnabled ? "Wi-Fi conectado a «" + deviceCtrl.wifiSsid + "». Clic para apagar." : "Wi-Fi apagado. Clic para encender."
                                active: deviceCtrl.wifiEnabled
                                accent: deviceCtrl.wifiEnabled ? Theme.jadeGlow : Theme.textDim
                                implicitHeight: 28
                                onClicked: deviceCtrl.setWifi(!deviceCtrl.wifiEnabled)
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                iconName: deviceCtrl.btEnabled ? "bt" : "bt-off"
                                iconOnly: true
                                iconSize: 14
                                tip: deviceCtrl.btEnabled ? "Bluetooth activo. Clic para apagar." : "Bluetooth apagado. Clic para encender."
                                active: deviceCtrl.btEnabled
                                muted: !deviceCtrl.btAvailable
                                accent: deviceCtrl.btEnabled ? Theme.jadeSoft : Theme.textDim
                                implicitHeight: 28
                                onClicked: deviceCtrl.setBluetooth(!deviceCtrl.btEnabled)
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                iconName: "camera"
                                iconOnly: true
                                iconSize: 14
                                tip: "Abrir Spectacle para tomar captura de pantalla."
                                accent: Theme.sageMuted
                                implicitHeight: 28
                                onClicked: appLauncher.systemAction("screenshot")
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                iconName: "lock"
                                iconOnly: true
                                iconSize: 14
                                tip: "Bloquear la sesión del equipo."
                                accent: Theme.warn
                                implicitHeight: 28
                                onClicked: appLauncher.systemAction("lock")
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "UPTIME"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                                Item { Layout.fillWidth: true }
                                Text { text: sysMon.uptimeText; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 8 }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "APPS"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                                Item { Layout.fillWidth: true }
                                Text { text: appLauncher.favoriteCount + "★ / " + appLauncher.systemAppsCount; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 8; font.weight: Font.Bold }
                            }
                        }
                    }
                }

                // Lazy-instantiated active view
                Loader {
                    id: viewLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 10
                    source: Qt.resolvedUrl(win.tabMeta[win.currentTab].file)
                    onLoaded: {
                        if (item && item.hasOwnProperty("openAgyModuleRequested")) {
                            item.openAgyModuleRequested.connect(function(modIdx) { win.openSection(1, modIdx) })
                        }
                        if (item && item.hasOwnProperty("openConsoleRequested")) {
                            item.openConsoleRequested.connect(function() { win.openSection(1, 1) })
                        }
                        if (item && item.hasOwnProperty("activeModule")) {
                            item.activeModule = win.activeModule
                        }
                    }
                }
            }

            // ---------- 3BP Bottom Index Strip ----------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                color: Theme.deepBg

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    color: Theme.borderStrong
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 20

                    RowLayout {
                        spacing: 6
                        Text { text: "01"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        HudIcon { name: "cpu"; width: 12; height: 12; color: Theme.textMuted }
                        Text { text: Math.round(sysMon.cpuPercent) + "%"; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        Text { text: sysMon.cpuTemp > 0 ? Math.round(sysMon.cpuTemp) + "°C" : ""; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                        HoverHandler { id: bCpu }
                        HudTip { visible: bCpu.hovered; text: "Uso global y temperatura actual de CPU." }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "02"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        Text { text: "RAM " + sysMon.ramUsedGb.toFixed(1) + "G"; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        Text { text: Math.round(sysMon.ramPercent) + "%"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                        HoverHandler { id: bRam }
                        HudTip { visible: bRam.hovered; text: "Memoria RAM usada de " + Math.round(sysMon.ramTotalGb) + " GB totales." }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "03"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        HudIcon { name: mediaCtrl.muted ? "vol-mute" : "vol"; width: 12; height: 12; color: mediaCtrl.muted ? Theme.err : Theme.textMuted }
                        Text { text: mediaCtrl.muted ? "MUTE" : mediaCtrl.volumePercent + "%"; color: mediaCtrl.muted ? Theme.err : Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        HudIcon { name: mediaCtrl.micMuted ? "mic-off" : "mic"; width: 12; height: 12; color: mediaCtrl.micMuted ? Theme.warn : Theme.textDim }
                        Text { text: mediaCtrl.micMuted ? "OFF" : mediaCtrl.micPercent + "%"; color: mediaCtrl.micMuted ? Theme.warn : Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                        HoverHandler { id: bAud }
                        HudTip { visible: bAud.hovered; text: "Nivel de salida de audio y micrófono (PipeWire)." }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "04"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        HudIcon { name: deviceCtrl.powerProfile === "performance" ? "max" : (deviceCtrl.powerProfile === "power-saver" ? "eco" : "bal"); width: 12; height: 12; color: Theme.textMuted }
                        Text { text: (deviceCtrl.powerProfile || "bal").toUpperCase(); color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        HudIcon { name: "sun"; width: 12; height: 12; color: Theme.textDim }
                        Text { text: deviceCtrl.brightnessPercent + "%"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                        HoverHandler { id: bPwr }
                        HudTip { visible: bPwr.hovered; text: "Perfil energético de PowerDevil y brillo actual de pantalla." }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "CTRL+K PALETA  ·  CTRL+1–5 VISTAS  ·  ESC OCULTAR"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.letterSpacing: 0.7
                    }
                }
            }
        }

        // Sharp laboratory toast notification
        Rectangle {
            visible: win.toastVisible
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 16
            anchors.topMargin: 52
            z: 50
            radius: 0
            implicitWidth: Math.min(460, toastRow.implicitWidth + 24)
            implicitHeight: 32
            color: win.toastLevel === "error" ? Theme.errWell : (win.toastLevel === "warn" ? Theme.warnWell : Theme.jadeWell)
            border.width: 1
            border.color: win.toastLevel === "error" ? Theme.err : (win.toastLevel === "warn" ? Theme.warn : Theme.jadeGlow)

            RowLayout {
                id: toastRow
                anchors.centerIn: parent
                spacing: 8
                Rectangle {
                    width: 5; height: 5; radius: 0
                    color: win.toastLevel === "error" ? Theme.err : (win.toastLevel === "warn" ? Theme.warn : Theme.okBright)
                }
                Text {
                    text: win.toastText
                    color: Theme.textBright
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
        }

        CommandPalette {
            id: cmdPalette
            onNavigate: (tabIdx, moduleIdx) => win.openSection(tabIdx, moduleIdx)
            onClosed: win.paletteOpen = false
        }

        MouseArea {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 14
            height: 14
            cursorShape: Qt.SizeFDiagCursor
            onPressed: win.startSystemResize(Qt.BottomEdge | Qt.RightEdge)
        }
    }

    onActiveModuleChanged: {
        if (viewLoader.item && viewLoader.item.hasOwnProperty("activeModule")) {
            viewLoader.item.activeModule = win.activeModule
        }
    }
}
