import QtQuick
import QtQuick.Layouts
import "../theme"

// Dynamic centralized stage: inactive modules collapse into crisp Silo/3BP tabs,
// while ONLY the focused module is instantiated via Loader to save RAM & CPU.
ColumnLayout {
    id: root
    spacing: 10

    // Array of { code, title, icon, metric, accent, comp }
    property var modules: []
    property int currentIndex: 0
    readonly property bool compact: Boolean(modules && modules.length >= 6)
    signal moduleChanged(int index)

    readonly property var activeMod: (modules && modules.length > 0)
                                     ? modules[Math.max(0, Math.min(modules.length - 1, currentIndex))]
                                     : null

    function select(idx) {
        if (!modules || idx < 0 || idx >= modules.length) return
        currentIndex = idx
        moduleChanged(idx)
    }

    // ---------- Collapsed Module Tabs Strip ----------
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 44
        color: Theme.deepBg
        border.width: 1
        border.color: Theme.border

        RowLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 4

            Repeater {
                model: root.modules
                delegate: Rectangle {
                    id: tabRect
                    required property int index
                    required property var modelData
                    readonly property bool isSel: index === root.currentIndex
                    readonly property color modCol: modelData.accent ? Theme.calmAccent(modelData.accent) : Theme.jadeGlow

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 0
                    color: isSel ? Theme.text : (tabMouse.containsMouse ? Theme.surfaceAlt : Theme.panelBg)
                    border.width: 1
                    border.color: isSel ? Theme.text : (tabMouse.containsMouse ? modCol : Theme.border)

                    Behavior on color { ColorAnimation { duration: 110 } }

                    // Top micro accent bar for inactive focused cues
                    Rectangle {
                        visible: !tabRect.isSel
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 2
                        color: tabRect.modCol
                        opacity: tabMouse.containsMouse ? 0.95 : 0.45
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.compact ? 6 : 10
                        anchors.rightMargin: root.compact ? 6 : 10
                        spacing: root.compact ? 4 : 7

                        Text {
                            text: tabRect.modelData.code || ""
                            color: tabRect.isSel ? Theme.jade : tabRect.modCol
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }

                        HudIcon {
                            visible: Boolean(tabRect.modelData.icon)
                            name: tabRect.modelData.icon || ""
                            color: tabRect.isSel ? Theme.textInvert : (tabMouse.containsMouse ? Theme.textBright : Theme.textMuted)
                            width: root.compact ? 12 : 14
                            height: root.compact ? 12 : 14
                            strokeWidth: 1.8
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (tabRect.modelData.title || "").toUpperCase()
                            color: tabRect.isSel ? Theme.textInvert : (tabMouse.containsMouse ? Theme.textBright : Theme.textSoft)
                            font.family: Theme.fontDisplay
                            font.pixelSize: root.compact ? 10 : 11
                            font.weight: tabRect.isSel ? Font.Bold : Font.DemiBold
                            font.letterSpacing: root.compact ? 0.4 : 1.1
                        }

                        Text {
                            visible: Boolean(tabRect.modelData.metric)
                            text: tabRect.modelData.metric || ""
                            color: tabRect.isSel ? Theme.jade : tabRect.modCol
                            font.family: Theme.fontMono
                            font.pixelSize: root.compact ? 9 : 10
                            font.weight: Font.Bold
                        }
                    }

                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.select(tabRect.index)
                    }

                    HudTip {
                        visible: tabMouse.containsMouse && Boolean(tabRect.modelData.tip || tabRect.modelData.title)
                        text: tabRect.modelData.tip || ((tabRect.modelData.code ? tabRect.modelData.code + " · " : "") + (tabRect.modelData.title || ""))
                    }
                }
            }
        }
    }

    // ---------- Big Centralized Focused Viewport (lazy Loader!) ----------
    Loader {
        id: stageLoader
        Layout.fillWidth: true
        Layout.fillHeight: true
        active: root.activeMod !== null && root.activeMod.comp !== undefined
        asynchronous: false
        sourceComponent: active ? root.activeMod.comp : null
    }
}
