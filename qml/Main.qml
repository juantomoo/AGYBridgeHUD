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

    onVisibleChanged: bridgeHost.setWindowActivity(win.visible, win.currentTab)
    onCurrentTabChanged: {
        activeModule = 0
        bridgeHost.setWindowActivity(win.visible, win.currentTab)
    }

    property string toastText: ""
    property string toastLevel: "ok"
    property bool toastVisible: false

    readonly property var tabMeta: [
        { code: "CR-01", tag: "PUENTE",  sub: "CORE BRIDGE",  icon: "ai",       file: "views/BridgeView.qml" },
        { code: "CO-02", tag: "CONSOLA", sub: "AGY STREAM",   icon: "terminal", file: "views/AgyConsoleView.qml" },
        { code: "MC-03", tag: "MCP",     sub: "NODES & PLUG", icon: "mcp",      file: "views/McpControlView.qml" },
        { code: "SY-04", tag: "SISTEMA", sub: "HW TELEMETRY", icon: "cpu",      file: "views/SystemView.qml" },
        { code: "DB-05", tag: "DEBUG",   sub: "DIAGNOSTICS",  icon: "pulse",    file: "views/DebugView.qml" },
        { code: "VZ-06", tag: "VOZ",     sub: "AUDIO LINK",   icon: "voice",    file: "views/VoiceView.qml" }
    ]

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

    Shortcut { sequence: "Escape"; onActivated: win.hide() }
    Shortcut { sequence: "Ctrl+1"; onActivated: win.currentTab = 0 }
    Shortcut { sequence: "Ctrl+2"; onActivated: win.currentTab = 1 }
    Shortcut { sequence: "Ctrl+3"; onActivated: win.currentTab = 2 }
    Shortcut { sequence: "Ctrl+4"; onActivated: win.currentTab = 3 }
    Shortcut { sequence: "Ctrl+5"; onActivated: win.currentTab = 4 }
    Shortcut { sequence: "Ctrl+6"; onActivated: win.currentTab = 5 }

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
                                text: "V4.1"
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

                    // Graphic navigation tabs with monochrome HudIcon
                    RowLayout {
                        spacing: 3
                        Repeater {
                            model: win.tabMeta
                            delegate: Rectangle {
                                required property int index
                                required property var modelData
                                readonly property bool isActive: win.currentTab === index
                                readonly property bool alertDot: (index === 4 && debugBus.errorCount > 0)
                                                                 || (index === 1 && agyBridge.busy)
                                                                 || (index === 5 && voiceCtrl.state === "awake")
                                readonly property color dotCol: index === 4 ? Theme.err : Theme.warn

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
                                        text: index === 5 && voiceCtrl.running
                                              ? voiceCtrl.assistantName.toUpperCase()
                                              : (index === 4 && debugBus.errorCount > 0 ? "DBG·" + debugBus.errorCount : modelData.tag)
                                        color: isActive ? Theme.textInvert : (tabMouse.containsMouse ? Theme.textBright : Theme.textMuted)
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        font.weight: isActive ? Font.Bold : Font.Medium
                                        font.letterSpacing: 1.0
                                    }
                                    Rectangle {
                                        visible: alertDot || (index === 5 && voiceCtrl.running)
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

                    // Icon-only window controls
                    RowLayout {
                        spacing: 3
                        ActionButton {
                            iconName: "pin"
                            iconOnly: true
                            iconSize: 13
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
                            implicitWidth: 26
                            implicitHeight: 24
                            onClicked: win.showMinimized()
                        }
                        ActionButton {
                            iconName: "win-max"
                            iconOnly: true
                            iconSize: 12
                            implicitWidth: 26
                            implicitHeight: 24
                            onClicked: win.toggleMax()
                        }
                        ActionButton {
                            iconName: "close"
                            iconOnly: true
                            iconSize: 12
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

                        // Compact graphic subsystem index
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 7

                            Repeater {
                                model: [
                                    { icon: "cpu",   name: "SYSTEM",  status: deviceCtrl.alerts.length > 0 ? "ALERT" : "OK", col: deviceCtrl.alerts.length > 0 ? Theme.warn : Theme.jadeGlow, detail: sysMon.hostname },
                                    { icon: "ai",    name: "AGY CLI", status: agyBridge.quotaExhausted ? "0%" : (agyBridge.busy ? "TX" : "RDY"), col: agyBridge.quotaExhausted ? Theme.err : (agyBridge.busy ? Theme.warn : Theme.ok), detail: "v" + agyBridge.agyVersion },
                                    { icon: "mcp",   name: "MCP",     status: agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length, col: agyBridge.mcpEnabledCount > 0 ? Theme.jadeGlow : Theme.textDim, detail: agyBridge.pluginsEnabledCount + " plugins" },
                                    { icon: "voice", name: "VOICE",   status: voiceCtrl.state === "awake" ? "LIVE" : (voiceCtrl.running ? "ON" : "OFF"), col: voiceCtrl.state === "awake" ? Theme.warn : (voiceCtrl.running ? Theme.jadeGlow : Theme.textDim), detail: voiceCtrl.assistantName },
                                    { icon: deviceCtrl.wifiEnabled ? "wifi" : "wifi-off", name: "NET", status: deviceCtrl.wifiEnabled ? "UP" : "OFF", col: deviceCtrl.wifiEnabled ? Theme.ok : Theme.textDim, detail: deviceCtrl.wifiEnabled ? deviceCtrl.wifiSsid : "sin red" }
                                ]
                                delegate: RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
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
                                                color: Theme.textSoft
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

                        // Quick graphic status strip for radio/audio
                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            ActionButton {
                                Layout.fillWidth: true
                                iconName: deviceCtrl.wifiEnabled ? "wifi" : "wifi-off"
                                iconOnly: true
                                iconSize: 14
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
                                accent: Theme.sageMuted
                                implicitHeight: 28
                                onClicked: appLauncher.systemAction("screenshot")
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                iconName: "lock"
                                iconOnly: true
                                iconSize: 14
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

                // Lazy-instantiated active view (frees inactive tab QML/Canvas RAM & CPU!)
                Loader {
                    id: viewLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 10
                    source: Qt.resolvedUrl(win.tabMeta[win.currentTab].file)
                    onLoaded: {
                        if (item && item.hasOwnProperty("openConsoleRequested")) {
                            item.openConsoleRequested.connect(function() { win.currentTab = 1 })
                        }
                        if (item && item.hasOwnProperty("openMcpRequested")) {
                            item.openMcpRequested.connect(function() { win.currentTab = 2 })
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
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "02"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        Text { text: "RAM " + sysMon.ramUsedGb.toFixed(1) + "G"; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        Text { text: Math.round(sysMon.ramPercent) + "%"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "03"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        HudIcon { name: mediaCtrl.muted ? "vol-mute" : "vol"; width: 12; height: 12; color: mediaCtrl.muted ? Theme.err : Theme.textMuted }
                        Text { text: mediaCtrl.muted ? "MUTE" : mediaCtrl.volumePercent + "%"; color: mediaCtrl.muted ? Theme.err : Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        HudIcon { name: mediaCtrl.micMuted ? "mic-off" : "mic"; width: 12; height: 12; color: mediaCtrl.micMuted ? Theme.warn : Theme.textDim }
                        Text { text: mediaCtrl.micMuted ? "OFF" : mediaCtrl.micPercent + "%"; color: mediaCtrl.micMuted ? Theme.warn : Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "04"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        HudIcon { name: deviceCtrl.powerProfile === "performance" ? "max" : (deviceCtrl.powerProfile === "power-saver" ? "eco" : "bal"); width: 12; height: 12; color: Theme.textMuted }
                        Text { text: (deviceCtrl.powerProfile || "bal").toUpperCase(); color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        HudIcon { name: "sun"; width: 12; height: 12; color: Theme.textDim }
                        Text { text: deviceCtrl.brightnessPercent + "%"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "CTRL+1–6 VISTAS  ·  ESC OCULTAR"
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
