import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "theme"
import "components"
import "views"

Window {
    id: win
    width: 1280
    height: 780
    minimumWidth: 1080
    minimumHeight: 650
    visible: true
    title: "AGY Bridge HUD — Puente de Mando"
    color: Theme.voidBg
    flags: Qt.Window | Qt.FramelessWindowHint | (agyBridge.alwaysOnTop ? Qt.WindowStaysOnTopHint : 0)

    property int currentTab: 0
    onVisibleChanged: bridgeHost.setWindowActivity(win.visible, win.currentTab)
    onCurrentTabChanged: bridgeHost.setWindowActivity(win.visible, win.currentTab)
    property string toastText: ""
    property string toastLevel: "ok"
    property bool toastVisible: false

    readonly property var tabMeta: [
        { code: "CR-01", tag: "PUENTE",  sub: "CORE BRIDGE" },
        { code: "CO-02", tag: "CONSOLA", sub: "AGY STREAM" },
        { code: "MC-03", tag: "MCP",     sub: "NODES & PLUG" },
        { code: "SY-04", tag: "SISTEMA", sub: "HW TELEMETRY" },
        { code: "DB-05", tag: "DEBUG",   sub: "DIAGNOSTICS" },
        { code: "VZ-06", tag: "VOZ",     sub: "AUDIO LINK" }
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

    // Outer architectural frame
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

                // Bottom hairline rail
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.borderStrong
                }

                // Left solid inverted Silo module block
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 0
                    anchors.rightMargin: 8
                    spacing: 12

                    Rectangle {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 180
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
                                text: "V4"
                                color: Theme.jade
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }
                    }

                    // Status breadcrumb (cluster path style from Silo)
                    Text {
                        text: (agyBridge.busy ? "TX ACTIVE" : (agyBridge.quotaExhausted ? "QUOTA 0%" : "NOMINAL"))
                              + "  ›  " + win.tabMeta[win.currentTab].code
                              + "  ›  " + win.tabMeta[win.currentTab].sub
                        color: agyBridge.busy ? Theme.warn : (agyBridge.quotaExhausted ? Theme.err : Theme.jadeGlow)
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        font.letterSpacing: 0.8
                    }

                    // Connecting Silo hairline divider
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Theme.hairline
                        opacity: 0.6
                    }

                    // Monochrome Silo navigation tabs (active tab = SOLID INVERTED bone-sage block)
                    RowLayout {
                        spacing: 3
                        Repeater {
                            model: [
                                { idx: 0, label: "PUENTE",  key: "01" },
                                { idx: 1, label: "CONSOLA", key: "02" },
                                { idx: 2, label: "MCP",     key: "03" },
                                { idx: 3, label: "SISTEMA", key: "04" },
                                { idx: 4, label: debugBus.errorCount > 0 ? "DEBUG·" + debugBus.errorCount : "DEBUG", key: "05" },
                                { idx: 5, label: voiceCtrl.running ? voiceCtrl.assistantName.toUpperCase() : "VOZ", key: "06" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isActive: win.currentTab === modelData.idx
                                readonly property bool alertDot: (modelData.idx === 4 && debugBus.errorCount > 0)
                                                                 || (modelData.idx === 1 && agyBridge.busy)
                                                                 || (modelData.idx === 5 && voiceCtrl.state === "awake")
                                readonly property color dotCol: modelData.idx === 4 ? Theme.err : Theme.warn

                                Layout.preferredHeight: 26
                                Layout.preferredWidth: tabRow.implicitWidth + 18
                                radius: 0
                                color: isActive ? Theme.text : (tabMouse.containsMouse ? Theme.surfaceAlt : "transparent")
                                border.width: isActive ? 0 : (tabMouse.containsMouse ? 1 : 0)
                                border.color: Theme.borderStrong

                                Row {
                                    id: tabRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        text: modelData.key
                                        color: isActive ? Theme.jade : Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        text: modelData.label
                                        color: isActive ? Theme.textInvert : (tabMouse.containsMouse ? Theme.textBright : Theme.textMuted)
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 10
                                        font.weight: isActive ? Font.Bold : Font.Medium
                                        font.letterSpacing: 1.0
                                    }
                                    Rectangle {
                                        visible: alertDot || (modelData.idx === 5 && voiceCtrl.running)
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
                                    onClicked: win.currentTab = modelData.idx
                                }
                            }
                        }
                    }

                    Rectangle { width: 1; height: 18; color: Theme.borderStrong }

                    // Minimal clock stack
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

                    // Window controls
                    RowLayout {
                        spacing: 3
                        ActionButton {
                            text: agyBridge.alwaysOnTop ? "PIN" : "pin"
                            accent: agyBridge.alwaysOnTop ? Theme.warn : Theme.textDim
                            active: agyBridge.alwaysOnTop
                            invertedActive: agyBridge.alwaysOnTop
                            implicitWidth: 34
                            implicitHeight: 24
                            fontSize: 9
                            onClicked: agyBridge.setAlwaysOnTop(!agyBridge.alwaysOnTop)
                        }
                        ActionButton {
                            text: "—"
                            implicitWidth: 26
                            implicitHeight: 24
                            fontSize: 10
                            onClicked: win.showMinimized()
                        }
                        ActionButton {
                            text: "□"
                            implicitWidth: 26
                            implicitHeight: 24
                            fontSize: 10
                            onClicked: win.toggleMax()
                        }
                        ActionButton {
                            text: "✕"
                            danger: true
                            implicitWidth: 26
                            implicitHeight: 24
                            fontSize: 10
                            onClicked: bridgeHost.requestQuit()
                        }
                    }
                }
            }

            // ---------- Body: 3BP Left Technical Index Rail + Main Viewport ----------
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // 3BP BASEMENT LAB Left Index Rail
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 180
                    Layout.minimumWidth: 174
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

                        // Big section code (e.g., CR-01)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "SECTOR // " + (win.currentTab + 1)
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
                                font.pixelSize: 28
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

                        // 01..05 Subsystem Index Table (from 3bp_sect5_01.jpg left column)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: [
                                    { idx: "01", name: "SYSTEM",  status: deviceCtrl.alerts.length > 0 ? "ALERT" : "ACTIVE",  col: deviceCtrl.alerts.length > 0 ? Theme.warn : Theme.jadeGlow, detail: sysMon.hostname },
                                    { idx: "02", name: "AGY CLI", status: agyBridge.quotaExhausted ? "QUOTA" : (agyBridge.busy ? "TX" : "READY"), col: agyBridge.quotaExhausted ? Theme.err : (agyBridge.busy ? Theme.warn : Theme.ok), detail: "v" + agyBridge.agyVersion },
                                    { idx: "03", name: "MCP",     status: agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length, col: agyBridge.mcpEnabledCount > 0 ? Theme.jadeGlow : Theme.textDim, detail: agyBridge.pluginsEnabledCount + " plugins" },
                                    { idx: "04", name: "VOICE",   status: voiceCtrl.state === "awake" ? "AWAKE" : (voiceCtrl.running ? "GUARD" : "OFF"), col: voiceCtrl.state === "awake" ? Theme.warn : (voiceCtrl.running ? Theme.jadeGlow : Theme.textDim), detail: voiceCtrl.assistantName },
                                    { idx: "05", name: "NET",     status: deviceCtrl.wifiEnabled ? "UP" : "DOWN", col: deviceCtrl.wifiEnabled ? Theme.ok : Theme.textDim, detail: deviceCtrl.wifiEnabled ? deviceCtrl.wifiSsid : "sin red" }
                                ]
                                delegate: RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        Layout.preferredWidth: 16
                                        text: modelData.idx
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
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

                        // Thin divider
                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                        // Hex Cluster Node Monitor (Silo + 3BP signature)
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

                        // Quick vertical telemetry readouts
                        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }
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
                                Text { text: "LOAD"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                                Item { Layout.fillWidth: true }
                                Text { text: sysMon.loadAvg; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 8 }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "THEME"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                                Item { Layout.fillWidth: true }
                                Text { text: "GOTHZEN"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 8; font.weight: Font.Bold }
                            }
                        }
                    }
                }

                // Active View Content Area
                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 10
                    currentIndex: win.currentTab

                    BridgeView {
                        onOpenConsoleRequested: win.currentTab = 1
                        onOpenMcpRequested: win.currentTab = 2
                    }
                    AgyConsoleView {}
                    McpControlView {
                        onOpenConsoleRequested: win.currentTab = 1
                    }
                    SystemView {}
                    DebugView {}
                    VoiceView {}
                }
            }

            // ---------- 3BP BASEMENT LAB Bottom Index Strip ----------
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
                    spacing: 22

                    RowLayout {
                        spacing: 6
                        Text { text: "01"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Medium }
                        Column {
                            spacing: 0
                            Text { text: "CPU " + Math.round(sysMon.cpuPercent) + "%"; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 8; font.weight: Font.Bold }
                            Text { text: sysMon.cpuTemp > 0 ? Math.round(sysMon.cpuTemp) + "°C" : sysMon.cpuCount + "T"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 7 }
                        }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "02"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Medium }
                        Column {
                            spacing: 0
                            Text { text: "RAM " + sysMon.ramUsedGb.toFixed(1) + "G"; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 8; font.weight: Font.Bold }
                            Text { text: Math.round(sysMon.ramPercent) + "% USED"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 7 }
                        }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "03"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Medium }
                        Column {
                            spacing: 0
                            Text { text: "AUDIO " + (mediaCtrl.muted ? "MUTE" : mediaCtrl.volumePercent + "%"); color: mediaCtrl.muted ? Theme.err : Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 8; font.weight: Font.Bold }
                            Text { text: mediaCtrl.micMuted ? "MIC OFF" : "MIC " + mediaCtrl.micPercent + "%"; color: mediaCtrl.micMuted ? Theme.warn : Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 7 }
                        }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "04"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 13; font.weight: Font.Medium }
                        Column {
                            spacing: 0
                            Text { text: "PWR " + (deviceCtrl.powerProfile || "bal").toUpperCase(); color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 8; font.weight: Font.Bold }
                            Text { text: "BRT " + deviceCtrl.brightnessPercent + "%"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 7 }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "WAYLAND KDE  ·  CTRL+1–6 VISTAS  ·  ESC OCULTAR"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.letterSpacing: 0.7
                    }
                }
            }
        }

        // Sharp laboratory toast notification (top-right, never covers controls)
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

        // Subtle Wayland resize grip
        MouseArea {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 14
            height: 14
            cursorShape: Qt.SizeFDiagCursor
            onPressed: win.startSystemResize(Qt.BottomEdge | Qt.RightEdge)
        }
    }
}
