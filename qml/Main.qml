import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "components"
import "views"

Window {
    id: win
    width: 1260
    height: 780
    minimumWidth: 1020
    minimumHeight: 650
    visible: true
    title: "AGY Bridge HUD — Puente de Mando"
    color: "#070B12"
    flags: Qt.Window | Qt.FramelessWindowHint | (agyBridge.alwaysOnTop ? Qt.WindowStaysOnTopHint : 0)

    property int currentTab: 0
    onVisibleChanged: bridgeHost.setWindowActivity(win.visible, win.currentTab)
    onCurrentTabChanged: bridgeHost.setWindowActivity(win.visible, win.currentTab)
    property string toastText: ""
    property string toastLevel: "ok"
    property bool toastVisible: false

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
        onTriggered: clockText.text = Qt.formatDateTime(new Date(), "hh:mm:ss  ·  dd MMM")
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

    Shortcut {
        sequence: "Escape"
        onActivated: win.hide()
    }
    Shortcut {
        sequence: "Ctrl+1"
        onActivated: win.currentTab = 0
    }
    Shortcut {
        sequence: "Ctrl+2"
        onActivated: win.currentTab = 1
    }
    Shortcut {
        sequence: "Ctrl+3"
        onActivated: win.currentTab = 2
    }
    Shortcut {
        sequence: "Ctrl+4"
        onActivated: win.currentTab = 3
    }
    Shortcut {
        sequence: "Ctrl+5"
        onActivated: win.currentTab = 4
    }
    Shortcut {
        sequence: "Ctrl+6"
        onActivated: win.currentTab = 5
    }

    // Outer frame border
    Rectangle {
        anchors.fill: parent
        color: "#070B12"
        border.width: 1
        border.color: "#1B3452"

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // ---------- Header / Top Command Bar ----------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                color: "#0A121E"

                // Drag handle for frameless Wayland/X11 window
                MouseArea {
                    anchors.fill: parent
                    onPressed: win.startSystemMove()
                    onDoubleClicked: win.toggleMax()
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: "#1C3553"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 14

                    // Brand & static status dot (no infinite animation -> minimal idle CPU)
                    RowLayout {
                        spacing: 9
                        Rectangle {
                            width: 10
                            height: 10
                            radius: 5
                            color: agyBridge.busy ? "#F59E0B" : (agyBridge.quotaExhausted ? "#F43F5E" : "#22D3EE")
                            Behavior on color { ColorAnimation { duration: 220 } }
                        }

                        ColumnLayout {
                            spacing: 0
                            Text {
                                text: "AGY BRIDGE // PUENTE DE MANDO"
                                color: "#EAF4FF"
                                font.family: "Exo 2"
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                font.letterSpacing: 1.8
                            }
                            Text {
                                text: agyBridge.busy ? "AGENTE TRANSMITIENDO" : "SISTEMA NOMINAL · WAYLAND KDE"
                                color: agyBridge.busy ? "#F59E0B" : "#6E8EAD"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 9
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Primary Navigation Tabs
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: [
                                { idx: 0, label: "PUENTE", key: "1" },
                                { idx: 1, label: "CONSOLA", key: "2" },
                                { idx: 2, label: "MCP", key: "3" },
                                { idx: 3, label: "SISTEMA", key: "4" },
                                { idx: 4, label: debugBus.errorCount > 0 ? "DEBUG (" + debugBus.errorCount + ")" : "DEBUG", key: "5" },
                                { idx: 5, label: voiceCtrl.running ? voiceCtrl.assistantName.toUpperCase() + " ●" : "VOZ", key: "6" }
                            ]
                            delegate: ActionButton {
                                required property var modelData
                                text: modelData.label
                                badge: modelData.key
                                active: win.currentTab === modelData.idx
                                accent: (modelData.idx === 5 && voiceCtrl.state === "awake")
                                        ? "#F59E0B"
                                        : ((modelData.idx === 5 && voiceCtrl.running)
                                           ? "#10B981"
                                           : ((modelData.idx === 4 && debugBus.errorCount > 0) ? "#F43F5E" : (modelData.idx === 1 && agyBridge.busy ? "#F59E0B" : "#22D3EE")))
                                implicitHeight: 32
                                fontSize: 10
                                onClicked: win.currentTab = modelData.idx
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Clock
                    Text {
                        id: clockText
                        color: "#7BA2C4"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                    }

                    // Window controls
                    RowLayout {
                        spacing: 4
                        ActionButton {
                            text: agyBridge.alwaysOnTop ? "PIN" : "pin"
                            accent: agyBridge.alwaysOnTop ? "#F59E0B" : "#64748B"
                            active: agyBridge.alwaysOnTop
                            implicitWidth: 38
                            implicitHeight: 28
                            fontSize: 9
                            onClicked: agyBridge.setAlwaysOnTop(!agyBridge.alwaysOnTop)
                        }
                        ActionButton {
                            text: "—"
                            implicitWidth: 30
                            implicitHeight: 28
                            onClicked: win.showMinimized()
                        }
                        ActionButton {
                            text: "□"
                            implicitWidth: 30
                            implicitHeight: 28
                            onClicked: win.toggleMax()
                        }
                        ActionButton {
                            text: "✕"
                            danger: true
                            implicitWidth: 30
                            implicitHeight: 28
                            onClicked: bridgeHost.requestQuit()
                        }
                    }
                }
            }

            // ---------- Main Viewport ----------
            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 12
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

            // ---------- Status Footer ----------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                color: "#09111B"

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    color: "#15283E"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 16

                    Text {
                        text: "CPU " + Math.round(sysMon.cpuPercent) + "%  ·  RAM " + sysMon.ramUsedGb.toFixed(1) + "G  ·  VOL " + (mediaCtrl.muted ? "MUTE" : mediaCtrl.volumePercent + "%")
                        color: "#6E8EAD"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "Ctrl+1-6 Vistas  ·  Esc Ocultar (Atajo toggle)"
                        color: "#4F6B88"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 9
                    }
                }
            }
        }

        // Non-intrusive toast notification (top-right, never covers media or action bars)
        Rectangle {
            visible: win.toastVisible
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 18
            anchors.topMargin: 64
            z: 50
            radius: 6
            implicitWidth: Math.min(440, toastLabel.implicitWidth + 28)
            implicitHeight: 34
            color: "#0E1826"
            border.width: 1
            border.color: win.toastLevel === "error" ? "#F43F5E" : (win.toastLevel === "warn" ? "#F59E0B" : "#10B981")

            Text {
                id: toastLabel
                anchors.centerIn: parent
                text: win.toastText
                color: "#EAF4FF"
                font.family: "JetBrains Mono"
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        // Subtle Wayland resize grips on bottom-right corner
        MouseArea {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 16
            height: 16
            cursorShape: Qt.SizeFDiagCursor
            onPressed: win.startSystemResize(Qt.BottomEdge | Qt.RightEdge)
        }
    }
}
