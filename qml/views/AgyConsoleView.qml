import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

FocusStage {
    id: root
    property int activeModule: 0
    property bool autoFollow: true

    currentIndex: root.activeModule
    onModuleChanged: (idx) => { root.activeModule = idx }
    modules: [
        { code: "02-A", title: "Consola Stream", icon: "terminal", metric: agyBridge.busy ? "TX" : "RDY", accent: agyBridge.busy ? Theme.warn : Theme.ok, comp: compStream },
        { code: "02-B", title: "Parámetros",     icon: "sliders",  metric: agyBridge.activeEffort.toUpperCase(), accent: Theme.jadeGlow, comp: compParams }
    ]

    // ---------- 02-A: Large Centralized Stream Console ----------
    Component {
        id: compStream
        HudPanel {
            code: "02-A"
            title: "Flujo de Salida · stream-json"
            subtitle: agyBridge.activeModel + " · " + agyBridge.activeMode.toUpperCase() + " · " + agyBridge.permissionMode.toUpperCase()
            accent: agyBridge.quotaExhausted ? Theme.err : (agyBridge.busy ? Theme.warn : Theme.ok)
            pad: 12

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Theme.voidBg
                border.color: Theme.border
                border.width: 1
                radius: 0

                ScrollView {
                    id: outScroll
                    anchors.fill: parent
                    anchors.margins: 12
                    clip: true

                    function scrollToBottom() {
                        if (!outArea.selectedText) outArea.cursorPosition = outArea.length
                        var flick = outScroll.contentItem
                        if (!flick) return
                        var totalH = Math.max(outArea.contentHeight, (typeof flick.contentHeight === "number" ? flick.contentHeight : 0))
                        var viewH = Math.max(0, (typeof flick.height === "number" && flick.height > 0 ? flick.height : outScroll.height))
                        var targetY = Math.max(0, totalH - viewH)
                        if (typeof flick.contentY === "number") flick.contentY = targetY
                        else if (outScroll.ScrollBar && outScroll.ScrollBar.vertical) {
                            outScroll.ScrollBar.vertical.position = Math.max(0, 1 - outScroll.ScrollBar.vertical.size)
                        }
                    }

                    onVisibleChanged: { if (visible) Qt.callLater(scrollToBottom) }
                    Component.onCompleted: Qt.callLater(scrollToBottom)

                    TextArea {
                        id: outArea
                        width: Math.max(100, outScroll.availableWidth)
                        readOnly: true
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        color: Theme.text
                        selectionColor: Theme.jade
                        selectedTextColor: Theme.textBright
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        text: agyBridge.outputLog
                        background: null
                        onTextChanged: { if (root.autoFollow) Qt.callLater(outScroll.scrollToBottom) }
                        onContentHeightChanged: { if (root.autoFollow) Qt.callLater(outScroll.scrollToBottom) }
                    }
                }
            }

            // Critical confirmation banner
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                visible: agyBridge.criticalPending
                color: Theme.warnWell
                border.width: 1
                border.color: Theme.warn
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 10
                    HudIcon { name: "warn"; width: 16; height: 16; color: Theme.warn }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "CONFIRMACIÓN CRÍTICA: " + agyBridge.criticalReason; color: Theme.warnBright; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: agyBridge.criticalPromptPreview; color: Theme.warn; font.family: Theme.fontMono; font.pixelSize: 9 }
                    }
                    ActionButton { text: "Confirmar"; iconName: "check"; accent: Theme.warn; active: true; invertedActive: true; implicitHeight: 30; fontSize: 9; onClicked: agyBridge.confirmCriticalPrompt() }
                    ActionButton { text: "Cancelar"; iconName: "close"; danger: true; implicitHeight: 30; fontSize: 9; onClicked: agyBridge.cancelCriticalPrompt() }
                }
            }

            // Quota exhausted banner
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                visible: agyBridge.quotaExhausted
                color: Theme.errWell
                border.width: 1
                border.color: Theme.err
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8
                    HudIcon { name: "warn"; width: 16; height: 16; color: Theme.err }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "CUOTA AGOTADA" + (agyBridge.accountEmail ? " (" + agyBridge.accountEmail + ")" : ""); color: Theme.errBright; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: agyBridge.quotaMessage || "Cambia a tu cuenta de respaldo."; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9 }
                    }
                    ActionButton { text: "Respaldo"; accent: Theme.err; active: true; muted: agyBridge.authBusy; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.switchAccount() }
                    ActionButton { text: "Entrar"; accent: Theme.ok; muted: agyBridge.authBusy; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.loginAccount() }
                    ActionButton { text: "Salir"; danger: true; muted: agyBridge.authBusy; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.logoutAccount() }
                    ActionButton { iconName: "close"; iconOnly: true; implicitWidth: 28; implicitHeight: 28; onClicked: agyBridge.dismissQuotaAlert() }
                }
            }

            // Prompt input row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    color: Theme.voidBg
                    border.color: promptInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    border.width: 1
                    Rectangle {
                        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 3
                        color: promptInput.activeFocus ? Theme.jadeGlow : Theme.border
                    }
                    TextInput {
                        id: promptInput
                        anchors.fill: parent
                        anchors.leftMargin: 14; anchors.rightMargin: 12; anchors.topMargin: 8; anchors.bottomMargin: 8
                        color: Theme.textBright
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        Keys.onReturnPressed: {
                            var cmd = promptInput.text.trim()
                            if (cmd.length > 0 && !agyBridge.busy) {
                                agyBridge.sendPrompt(cmd)
                                promptInput.text = ""
                            }
                        }
                        Text {
                            anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                            visible: !promptInput.text && !promptInput.activeFocus
                            text: "> TRANSMITIR ORDEN A AGY (ENTER)..."
                            color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 12
                        }
                    }
                }

                ActionButton {
                    iconName: "send"
                    text: "ENVIAR"
                    accent: Theme.ok
                    active: !agyBridge.busy
                    invertedActive: !agyBridge.busy
                    muted: agyBridge.busy
                    implicitWidth: 112
                    implicitHeight: 50
                    fontSize: 10
                    onClicked: {
                        var cmd = promptInput.text.trim()
                        if (cmd.length > 0) {
                            agyBridge.sendPrompt(cmd)
                            promptInput.text = ""
                        }
                    }
                }

                ActionButton {
                    iconName: "stop"
                    iconOnly: true
                    iconSize: 16
                    danger: true
                    implicitWidth: 50
                    implicitHeight: 50
                    onClicked: agyBridge.killActiveTask()
                }
            }

            // Compact icon-driven console toolbar
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                ActionButton { iconName: "clipboard"; text: "Copiar"; implicitHeight: 28; fontSize: 9; onClicked: appLauncher.copyText(agyBridge.outputLog) }
                ActionButton { iconName: "trash"; text: "Limpiar"; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.clearOutput() }
                ActionButton {
                    iconName: "list"
                    text: root.autoFollow ? "FINAL: ON" : "FINAL: OFF"
                    accent: root.autoFollow ? Theme.ok : Theme.textDim
                    active: root.autoFollow
                    implicitHeight: 28; fontSize: 9
                    onClicked: {
                        root.autoFollow = !root.autoFollow
                        if (root.autoFollow) Qt.callLater(outScroll.scrollToBottom)
                    }
                }
                ActionButton {
                    iconName: "sync"
                    text: agyBridge.resumeEnabled ? "MEM: ON" : "MEM: OFF"
                    accent: agyBridge.resumeEnabled ? Theme.jadeGlow : Theme.textDim
                    active: agyBridge.resumeEnabled
                    implicitHeight: 28; fontSize: 9
                    onClicked: agyBridge.setResumeEnabled(!agyBridge.resumeEnabled)
                }
                ActionButton { text: "Nueva sesión"; accent: Theme.jadeSoft; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.newSession() }
                ActionButton {
                    iconName: "clipboard"; text: "Pegar"
                    accent: Theme.sageMuted; implicitHeight: 28; fontSize: 9
                    onClicked: {
                        var clip = deviceCtrl.readClipboard()
                        if (clip && clip.length > 0) {
                            promptInput.text = promptInput.text ? (promptInput.text + " " + clip.slice(0, 1200)) : clip.slice(0, 1200)
                            promptInput.forceActiveFocus()
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                ActionButton { iconName: "terminal"; text: "TUI"; accent: Theme.jadeGlow; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.openAgyTerminal() }
            }
        }
    }

    // ---------- 02-B: Spacious Mission Parameters Module ----------
    Component {
        id: compParams
        HudPanel {
            code: "02-B"
            title: "Parámetros de Misión AGY"
            subtitle: agyBridge.accountEmail + (agyBridge.lastConversationId ? " · ID " + agyBridge.lastConversationId.slice(0, 12) : "")
            accent: Theme.jadeGlow
            pad: 20

            GridLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: 920
                columns: 2
                rowSpacing: 18
                columnSpacing: 24

                Text { text: "MODELO ACTIVO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                ComboBox {
                    id: modelBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    model: agyBridge.models
                    textRole: "label"
                    valueRole: "id"
                    currentIndex: {
                        for (var i = 0; i < agyBridge.models.length; i++) {
                            if (agyBridge.models[i].id === agyBridge.activeModel) return i
                        }
                        return 0
                    }
                    onActivated: agyBridge.setModel(currentValue)
                    contentItem: Text { leftPadding: 12; text: modelBox.displayText; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
                    background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1; radius: 0 }
                    delegate: ItemDelegate {
                        required property int index
                        required property var modelData
                        width: modelBox.width
                        highlighted: modelBox.highlightedIndex === index
                        contentItem: Text { text: modelData.label; color: highlighted ? Theme.jadeGlow : Theme.text; font.family: Theme.fontMono; font.pixelSize: 11 }
                        background: Rectangle { color: highlighted ? Theme.jadeWell : Theme.voidBg }
                    }
                    popup: Popup {
                        y: modelBox.height + 1; width: modelBox.width; implicitHeight: Math.min(280, contentItem.implicitHeight + 4); padding: 2
                        contentItem: ListView { clip: true; implicitHeight: contentHeight; model: modelBox.popup.visible ? modelBox.delegateModel : null; currentIndex: modelBox.highlightedIndex }
                        background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    }
                }

                Text { text: "ESFUERZO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: ["low", "medium", "high", "xhigh", "max"]
                        delegate: ActionButton {
                            required property string modelData
                            text: modelData.toUpperCase()
                            active: agyBridge.activeEffort === modelData
                            invertedActive: agyBridge.activeEffort === modelData
                            implicitWidth: 82; implicitHeight: 36; fontSize: 10
                            onClicked: agyBridge.setEffort(modelData)
                        }
                    }
                }

                Text { text: "MODO OPERACIÓN"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: [
                            { id: "plan", label: "PLAN" },
                            { id: "accept-edits", label: "EDITS" },
                            { id: "auto", label: "AUTO" }
                        ]
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label
                            accent: modelData.id === "auto" ? Theme.warn : Theme.ok
                            active: agyBridge.activeMode === modelData.id
                            invertedActive: agyBridge.activeMode === modelData.id
                            implicitWidth: 100; implicitHeight: 36; fontSize: 10
                            onClicked: agyBridge.setMode(modelData.id)
                        }
                    }
                }

                Text { text: "PERMISOS"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: [
                            { id: "auto", label: "ADMIN", color: Theme.warn },
                            { id: "sandbox", label: "SANDBOX", color: Theme.jadeGlow },
                            { id: "safe", label: "SEGURO", color: Theme.ok }
                        ]
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label
                            accent: modelData.color
                            active: agyBridge.permissionMode === modelData.id
                            invertedActive: agyBridge.permissionMode === modelData.id
                            implicitWidth: 112; implicitHeight: 36; fontSize: 10
                            onClicked: agyBridge.setPermissionMode(modelData.id)
                        }
                    }
                }

                Text { text: "WORKSPACE"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                ComboBox {
                    id: wsBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    model: agyBridge.workspaces
                    currentIndex: Math.max(0, agyBridge.workspaces.indexOf(agyBridge.activeWorkspace))
                    onActivated: agyBridge.setWorkspace(currentText)
                    contentItem: Text { leftPadding: 12; text: wsBox.displayText; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: Text.AlignVCenter; elide: Text.ElideMiddle }
                    background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    delegate: ItemDelegate {
                        required property int index
                        required property string modelData
                        width: wsBox.width
                        highlighted: wsBox.highlightedIndex === index
                        contentItem: Text { text: modelData; elide: Text.ElideMiddle; color: highlighted ? Theme.jadeGlow : Theme.text; font.family: Theme.fontMono; font.pixelSize: 10 }
                        background: Rectangle { color: highlighted ? Theme.jadeWell : Theme.voidBg }
                    }
                    popup: Popup {
                        y: wsBox.height + 1; width: wsBox.width; implicitHeight: Math.min(240, contentItem.implicitHeight + 4); padding: 2
                        contentItem: ListView { clip: true; implicitHeight: contentHeight; model: wsBox.popup.visible ? wsBox.delegateModel : null; currentIndex: wsBox.highlightedIndex }
                        background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    }
                }

                Text { text: "AGENTE"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                ComboBox {
                    id: agentBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    model: ["(estándar)"].concat(agyBridge.agents)
                    currentIndex: agyBridge.activeAgent ? Math.max(0, agyBridge.agents.indexOf(agyBridge.activeAgent) + 1) : 0
                    onActivated: agyBridge.setAgent(currentIndex === 0 ? "" : currentText)
                    contentItem: Text { leftPadding: 12; text: agentBox.displayText; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
                    background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    delegate: ItemDelegate {
                        required property int index
                        required property string modelData
                        width: agentBox.width
                        highlighted: agentBox.highlightedIndex === index
                        contentItem: Text { text: modelData; color: highlighted ? Theme.jadeGlow : Theme.text; font.family: Theme.fontMono; font.pixelSize: 10; elide: Text.ElideRight }
                        background: Rectangle { color: highlighted ? Theme.jadeWell : Theme.voidBg }
                    }
                    popup: Popup {
                        y: agentBox.height + 1; width: agentBox.width; implicitHeight: Math.min(240, contentItem.implicitHeight + 4); padding: 2
                        contentItem: ListView { clip: true; implicitHeight: contentHeight; model: agentBox.popup.visible ? agentBox.delegateModel : null; currentIndex: agentBox.highlightedIndex }
                        background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    }
                }

                Text { text: "PROYECTO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    color: Theme.voidBg
                    border.width: 1
                    border.color: projInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextInput {
                        id: projInput
                        anchors.fill: parent; anchors.margins: 10
                        color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        text: agyBridge.activeProject
                        onEditingFinished: agyBridge.setProject(text)
                        Text {
                            anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                            visible: !projInput.text && !projInput.activeFocus
                            text: "(opcional)"
                            color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 11
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ActionButton {
                    text: agyBridge.resumeEnabled ? "MEMORIA CONTINUA (--resume): ON" : "MEMORIA CONTINUA: OFF"
                    accent: agyBridge.resumeEnabled ? Theme.jadeGlow : Theme.textDim
                    active: agyBridge.resumeEnabled
                    implicitHeight: 34; fontSize: 10
                    onClicked: agyBridge.setResumeEnabled(!agyBridge.resumeEnabled)
                }
                ActionButton { text: "Nueva sesión"; accent: Theme.jadeSoft; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.newSession() }
                Item { Layout.fillWidth: true }
                ActionButton { iconName: "terminal"; text: "Volver a Consola"; accent: Theme.ok; active: true; invertedActive: true; implicitHeight: 34; fontSize: 10; onClicked: root.activeModule = 0 }
            }
        }
    }
}
