import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

ColumnLayout {
    id: root
    spacing: 10

    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 122
        Layout.minimumHeight: 118
        code: "02-A"
        title: "Parámetros de Misión AGY"
        subtitle: agyBridge.busy ? "TRANSMITIENDO · " + agyBridge.activeTaskLabel : "CANAL LISTO"
        accent: agyBridge.busy ? Theme.warn : Theme.jadeGlow
        pad: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Model selector
            ColumnLayout {
                spacing: 3
                Text { text: "MODELO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 8; font.letterSpacing: 1.2 }
                ComboBox {
                    id: modelBox
                    Layout.preferredWidth: 196
                    Layout.preferredHeight: 28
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
                    contentItem: Text {
                        leftPadding: 8
                        text: modelBox.displayText
                        color: Theme.textBright
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                    background: Rectangle {
                        color: Theme.voidBg
                        border.color: Theme.borderStrong
                        border.width: 1
                        radius: 0
                    }
                    delegate: ItemDelegate {
                        required property int index
                        required property var modelData
                        width: modelBox.width
                        highlighted: modelBox.highlightedIndex === index
                        contentItem: Text {
                            text: modelData.label
                            color: highlighted ? Theme.jadeGlow : Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: highlighted ? Theme.jadeWell : Theme.voidBg
                        }
                    }
                    popup: Popup {
                        y: modelBox.height + 1
                        width: modelBox.width
                        implicitHeight: Math.min(260, contentItem.implicitHeight + 4)
                        padding: 2
                        contentItem: ListView {
                            clip: true
                            implicitHeight: contentHeight
                            model: modelBox.popup.visible ? modelBox.delegateModel : null
                            currentIndex: modelBox.highlightedIndex
                        }
                        background: Rectangle {
                            color: Theme.voidBg
                            border.color: Theme.borderStrong
                            border.width: 1
                            radius: 0
                        }
                    }
                }
            }

            // Effort
            ColumnLayout {
                spacing: 3
                Text { text: "ESFUERZO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 8; font.letterSpacing: 1.2 }
                RowLayout {
                    spacing: 3
                    Repeater {
                        model: ["low", "medium", "high", "xhigh", "max"]
                        delegate: ActionButton {
                            required property string modelData
                            text: modelData.toUpperCase()
                            active: agyBridge.activeEffort === modelData
                            invertedActive: agyBridge.activeEffort === modelData
                            implicitWidth: 50
                            implicitHeight: 28
                            fontSize: 8
                            onClicked: agyBridge.setEffort(modelData)
                        }
                    }
                }
            }

            // Mode
            ColumnLayout {
                spacing: 3
                Text { text: "MODO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 8; font.letterSpacing: 1.2 }
                RowLayout {
                    spacing: 3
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
                            implicitWidth: 54
                            implicitHeight: 28
                            fontSize: 8
                            onClicked: agyBridge.setMode(modelData.id)
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Workspace
            ColumnLayout {
                spacing: 3
                Text { text: "WORKSPACE"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 8; font.letterSpacing: 1.2 }
                ComboBox {
                    id: wsBox
                    Layout.preferredWidth: 184
                    Layout.preferredHeight: 28
                    model: agyBridge.workspaces
                    currentIndex: Math.max(0, agyBridge.workspaces.indexOf(agyBridge.activeWorkspace))
                    onActivated: agyBridge.setWorkspace(currentText)
                    contentItem: Text {
                        leftPadding: 8
                        text: {
                            var p = wsBox.displayText || ""
                            var parts = p.split("/")
                            return parts[parts.length - 1] || p
                        }
                        color: Theme.textBright
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideMiddle
                    }
                    background: Rectangle {
                        color: Theme.voidBg
                        border.color: Theme.borderStrong
                        border.width: 1
                        radius: 0
                    }
                    delegate: ItemDelegate {
                        required property int index
                        required property string modelData
                        width: wsBox.width
                        highlighted: wsBox.highlightedIndex === index
                        contentItem: Text {
                            text: modelData
                            elide: Text.ElideMiddle
                            color: highlighted ? Theme.jadeGlow : Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: highlighted ? Theme.jadeWell : Theme.voidBg
                        }
                    }
                    popup: Popup {
                        y: wsBox.height + 1
                        width: Math.max(wsBox.width, 320)
                        implicitHeight: Math.min(240, contentItem.implicitHeight + 4)
                        padding: 2
                        contentItem: ListView {
                            clip: true
                            implicitHeight: contentHeight
                            model: wsBox.popup.visible ? wsBox.delegateModel : null
                            currentIndex: wsBox.highlightedIndex
                        }
                        background: Rectangle {
                            color: Theme.voidBg
                            border.color: Theme.borderStrong
                            border.width: 1
                            radius: 0
                        }
                    }
                }
            }
        }

        // Row 2 inside params: agent, project, permissions
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text { text: "AGENTE"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 8; font.letterSpacing: 1.0 }
            ComboBox {
                id: agentBox
                Layout.preferredWidth: 185
                Layout.preferredHeight: 24
                model: ["(estándar)"].concat(agyBridge.agents)
                currentIndex: agyBridge.activeAgent ? Math.max(0, agyBridge.agents.indexOf(agyBridge.activeAgent) + 1) : 0
                onActivated: agyBridge.setAgent(currentIndex === 0 ? "" : currentText)
                contentItem: Text {
                    leftPadding: 8
                    text: agentBox.displayText
                    color: Theme.textBright
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1; radius: 0 }
                delegate: ItemDelegate {
                    required property int index
                    required property string modelData
                    width: agentBox.width
                    highlighted: agentBox.highlightedIndex === index
                    contentItem: Text {
                        text: modelData
                        color: highlighted ? Theme.jadeGlow : Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                    background: Rectangle { color: highlighted ? Theme.jadeWell : Theme.voidBg }
                }
                popup: Popup {
                    y: agentBox.height + 1
                    width: Math.max(agentBox.width, 240)
                    implicitHeight: Math.min(240, contentItem.implicitHeight + 4)
                    padding: 2
                    contentItem: ListView {
                        clip: true
                        implicitHeight: contentHeight
                        model: agentBox.popup.visible ? agentBox.delegateModel : null
                        currentIndex: agentBox.highlightedIndex
                    }
                    background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1; radius: 0 }
                }
            }

            Text { text: "PROYECTO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 8; font.letterSpacing: 1.0 }
            Rectangle {
                Layout.preferredWidth: 155
                implicitHeight: 24
                radius: 0
                color: Theme.voidBg
                border.width: 1
                border.color: projInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                TextInput {
                    id: projInput
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    color: Theme.textBright
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: agyBridge.activeProject
                    onEditingFinished: agyBridge.setProject(text)
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !projInput.text && !projInput.activeFocus
                        text: "(opcional)"
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text { text: "PERMISOS"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 8; font.letterSpacing: 1.0 }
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
                    implicitWidth: 68
                    implicitHeight: 24
                    fontSize: 8
                    onClicked: agyBridge.setPermissionMode(modelData.id)
                }
            }
        }
    }

    // Streaming Output Panel
    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: true
        code: "02-B"
        title: "Flujo de Salida · stream-json"
        subtitle: (agyBridge.accountEmail ? agyBridge.accountEmail + "  ·  " : "")
                  + (agyBridge.lastConversationId ? "ID " + agyBridge.lastConversationId.slice(0, 12) : agyBridge.activeWorkspace)
        accent: agyBridge.quotaExhausted ? Theme.err : Theme.ok
        pad: 10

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
                anchors.margins: 10
                clip: true

                function scrollToBottom() {
                    if (!outArea.selectedText) {
                        outArea.cursorPosition = outArea.length
                    }
                    var flick = outScroll.contentItem
                    if (!flick) return
                    var totalH = Math.max(outArea.contentHeight, (typeof flick.contentHeight === "number" ? flick.contentHeight : 0))
                    var viewH = Math.max(0, (typeof flick.height === "number" && flick.height > 0 ? flick.height : outScroll.height))
                    var targetY = Math.max(0, totalH - viewH)
                    if (typeof flick.contentY === "number") {
                        flick.contentY = targetY
                    } else if (outScroll.ScrollBar && outScroll.ScrollBar.vertical) {
                        outScroll.ScrollBar.vertical.position = Math.max(0, 1 - outScroll.ScrollBar.vertical.size)
                    }
                }

                onVisibleChanged: {
                    if (visible) Qt.callLater(scrollToBottom)
                }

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
                    font.pixelSize: 12
                    text: agyBridge.outputLog
                    background: null
                    onTextChanged: {
                        if (autoScrollBtn.active) Qt.callLater(outScroll.scrollToBottom)
                    }
                    onContentHeightChanged: {
                        if (autoScrollBtn.active) Qt.callLater(outScroll.scrollToBottom)
                    }
                }
            }
        }

        // Critical action confirmation banner (admin mode guard)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 50
            visible: agyBridge.criticalPending
            radius: 0
            color: Theme.warnWell
            border.width: 1
            border.color: Theme.warn

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 10

                Rectangle { width: 8; height: 8; color: Theme.warn }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "CONFIRMACIÓN CRÍTICA: " + agyBridge.criticalReason
                        color: Theme.warnBright
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: agyBridge.criticalPromptPreview
                        color: Theme.warn
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }

                ActionButton {
                    text: "Confirmar y ejecutar"
                    accent: Theme.warn
                    active: true
                    invertedActive: true
                    implicitWidth: 146
                    implicitHeight: 30
                    fontSize: 9
                    onClicked: agyBridge.confirmCriticalPrompt()
                }
                ActionButton {
                    text: "Cancelar"
                    danger: true
                    implicitWidth: 78
                    implicitHeight: 30
                    fontSize: 9
                    onClicked: agyBridge.cancelCriticalPrompt()
                }
            }
        }

        // Quota exhausted action banner
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 50
            visible: agyBridge.quotaExhausted
            radius: 0
            color: Theme.errWell
            border.width: 1
            border.color: Theme.err

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 10

                Rectangle { width: 8; height: 8; color: Theme.err }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "CUOTA AGOTADA" + (agyBridge.accountEmail ? " (" + agyBridge.accountEmail + ")" : "")
                        color: Theme.errBright
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: agyBridge.quotaMessage || "Cierra sesión e inicia con tu cuenta de respaldo."
                        color: Theme.textSoft
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }

                ActionButton {
                    text: "Cambiar a respaldo"
                    accent: Theme.err
                    active: true
                    muted: agyBridge.authBusy
                    implicitWidth: 140
                    implicitHeight: 30
                    fontSize: 9
                    onClicked: agyBridge.switchAccount()
                }
                ActionButton {
                    text: "Iniciar sesión"
                    accent: Theme.ok
                    muted: agyBridge.authBusy
                    implicitWidth: 104
                    implicitHeight: 30
                    fontSize: 9
                    onClicked: agyBridge.loginAccount()
                }
                ActionButton {
                    text: "Cerrar sesión"
                    danger: true
                    muted: agyBridge.authBusy
                    implicitWidth: 100
                    implicitHeight: 30
                    fontSize: 9
                    onClicked: agyBridge.logoutAccount()
                }
                ActionButton {
                    text: "×"
                    implicitWidth: 28
                    implicitHeight: 30
                    onClicked: agyBridge.dismissQuotaAlert()
                }
            }
        }

        // Prompt input row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                color: Theme.voidBg
                border.color: promptInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                border.width: 1
                radius: 0

                // Left input prompt caret marker
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 3
                    color: promptInput.activeFocus ? Theme.jadeGlow : Theme.border
                }

                TextInput {
                    id: promptInput
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8
                    color: Theme.textBright
                    font.family: Theme.fontMono
                    font.pixelSize: 12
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
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !promptInput.text && !promptInput.activeFocus
                        text: "> TRANSMITIR ORDEN A AGY (ENTER)..."
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                    }
                }
            }

            ActionButton {
                text: "ENVIAR"
                badge: "▶"
                accent: Theme.ok
                active: !agyBridge.busy
                invertedActive: !agyBridge.busy
                muted: agyBridge.busy
                implicitWidth: 104
                implicitHeight: 48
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
                text: "PARADA"
                badge: "■"
                danger: true
                implicitWidth: 96
                implicitHeight: 48
                fontSize: 10
                onClicked: agyBridge.killActiveTask()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            ActionButton {
                text: "Copiar salida"
                implicitWidth: 98
                implicitHeight: 26
                fontSize: 9
                onClicked: appLauncher.copyText(agyBridge.outputLog)
            }
            ActionButton {
                text: "Limpiar consola"
                implicitWidth: 108
                implicitHeight: 26
                fontSize: 9
                onClicked: agyBridge.clearOutput()
            }
            ActionButton {
                id: autoScrollBtn
                property bool autoFollow: true
                text: autoFollow ? "FINAL: ON" : "FINAL: OFF"
                accent: autoFollow ? Theme.ok : Theme.textDim
                active: autoFollow
                implicitWidth: 84
                implicitHeight: 26
                fontSize: 9
                onClicked: {
                    autoFollow = !autoFollow
                    if (autoFollow) Qt.callLater(outScroll.scrollToBottom)
                }
            }
            ActionButton {
                text: agyBridge.resumeEnabled ? "MEMORIA: ON" : "MEMORIA: OFF"
                accent: agyBridge.resumeEnabled ? Theme.jadeGlow : Theme.textDim
                active: agyBridge.resumeEnabled
                implicitWidth: 104
                implicitHeight: 26
                fontSize: 9
                onClicked: agyBridge.setResumeEnabled(!agyBridge.resumeEnabled)
            }
            ActionButton {
                text: "Nueva sesión"
                accent: Theme.jadeSoft
                implicitWidth: 96
                implicitHeight: 26
                fontSize: 9
                onClicked: agyBridge.newSession()
            }
            ActionButton {
                text: "Portapapeles →"
                accent: Theme.sageMuted
                implicitWidth: 106
                implicitHeight: 26
                fontSize: 9
                onClicked: {
                    var clip = deviceCtrl.readClipboard()
                    if (clip && clip.length > 0) {
                        promptInput.text = promptInput.text ? (promptInput.text + " " + clip.slice(0, 1200)) : clip.slice(0, 1200)
                        promptInput.forceActiveFocus()
                    }
                }
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                text: "TUI en Konsole"
                accent: Theme.jadeGlow
                implicitWidth: 118
                implicitHeight: 26
                fontSize: 9
                onClicked: agyBridge.openAgyTerminal()
            }
        }
    }
}
