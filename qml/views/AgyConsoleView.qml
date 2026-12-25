import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 12

    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 132
        Layout.minimumHeight: 126
        title: "Parámetros de Misión AGY"
        subtitle: agyBridge.busy ? "TRANSMITIENDO · " + agyBridge.activeTaskLabel : "CANAL LISTO"
        accent: agyBridge.busy ? "#F59E0B" : "#22D3EE"

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Model selector
            ColumnLayout {
                spacing: 3
                Text { text: "MODELO"; color: "#6E8EAD"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 1.0 }
                ComboBox {
                    id: modelBox
                    Layout.preferredWidth: 205
                    Layout.preferredHeight: 30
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
                        leftPadding: 10
                        text: modelBox.displayText
                        color: "#EAF4FF"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                    background: Rectangle {
                        color: "#09111B"
                        border.color: "#1E3550"
                        border.width: 1
                        radius: 5
                    }
                    delegate: ItemDelegate {
                        required property int index
                        required property var modelData
                        width: modelBox.width
                        highlighted: modelBox.highlightedIndex === index
                        contentItem: Text {
                            text: modelData.label
                            color: highlighted ? "#22D3EE" : "#CBE4F9"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 11
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: highlighted ? "#13263C" : "#0A1320"
                        }
                    }
                    popup: Popup {
                        y: modelBox.height + 2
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
                            color: "#0A1320"
                            border.color: "#1E3550"
                            border.width: 1
                            radius: 6
                        }
                    }
                }
            }

            // Effort
            ColumnLayout {
                spacing: 3
                Text { text: "ESFUERZO"; color: "#6E8EAD"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 1.0 }
                RowLayout {
                    spacing: 4
                    Repeater {
                        model: ["low", "medium", "high", "xhigh", "max"]
                        delegate: ActionButton {
                            required property string modelData
                            text: modelData.toUpperCase()
                            active: agyBridge.activeEffort === modelData
                            implicitWidth: 54
                            implicitHeight: 30
                            fontSize: 9
                            onClicked: agyBridge.setEffort(modelData)
                        }
                    }
                }
            }

            // Mode
            ColumnLayout {
                spacing: 3
                Text { text: "MODO"; color: "#6E8EAD"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 1.0 }
                RowLayout {
                    spacing: 4
                    Repeater {
                        model: [
                            { id: "plan", label: "PLAN" },
                            { id: "accept-edits", label: "EDITS" },
                            { id: "auto", label: "AUTO" }
                        ]
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label
                            accent: modelData.id === "auto" ? "#F59E0B" : "#10B981"
                            active: agyBridge.activeMode === modelData.id
                            implicitWidth: 60
                            implicitHeight: 32
                            fontSize: 9
                            onClicked: agyBridge.setMode(modelData.id)
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Workspace
            ColumnLayout {
                spacing: 3
                Text { text: "WORKSPACE"; color: "#6E8EAD"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 1.0 }
                ComboBox {
                    id: wsBox
                    Layout.preferredWidth: 195
                    Layout.preferredHeight: 32
                    model: agyBridge.workspaces
                    currentIndex: Math.max(0, agyBridge.workspaces.indexOf(agyBridge.activeWorkspace))
                    onActivated: agyBridge.setWorkspace(currentText)
                    contentItem: Text {
                        leftPadding: 10
                        text: {
                            var p = wsBox.displayText || ""
                            var parts = p.split("/")
                            return parts[parts.length - 1] || p
                        }
                        color: "#EAF4FF"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideMiddle
                    }
                    background: Rectangle {
                        color: "#09111B"
                        border.color: "#1E3550"
                        border.width: 1
                        radius: 5
                    }
                    delegate: ItemDelegate {
                        required property int index
                        required property string modelData
                        width: wsBox.width
                        highlighted: wsBox.highlightedIndex === index
                        contentItem: Text {
                            text: modelData
                            elide: Text.ElideMiddle
                            color: highlighted ? "#22D3EE" : "#CBE4F9"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: highlighted ? "#13263C" : "#0A1320"
                        }
                    }
                    popup: Popup {
                        y: wsBox.height + 2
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
                            color: "#0A1320"
                            border.color: "#1E3550"
                            border.width: 1
                            radius: 6
                        }
                    }
                }
            }
        }

        // Row 2 inside params: agent, project, and permission mode
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text { text: "AGENTE"; color: "#6E8EAD"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 0.9 }
            ComboBox {
                id: agentBox
                Layout.preferredWidth: 195
                Layout.preferredHeight: 26
                model: ["(estándar)"].concat(agyBridge.agents)
                currentIndex: agyBridge.activeAgent ? Math.max(0, agyBridge.agents.indexOf(agyBridge.activeAgent) + 1) : 0
                onActivated: agyBridge.setAgent(currentIndex === 0 ? "" : currentText)
                contentItem: Text {
                    leftPadding: 8
                    text: agentBox.displayText
                    color: "#EAF4FF"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                background: Rectangle { color: "#09111B"; border.color: "#1E3550"; border.width: 1; radius: 5 }
                delegate: ItemDelegate {
                    required property int index
                    required property string modelData
                    width: agentBox.width
                    highlighted: agentBox.highlightedIndex === index
                    contentItem: Text {
                        text: modelData
                        color: highlighted ? "#22D3EE" : "#CBE4F9"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                    background: Rectangle { color: highlighted ? "#13263C" : "#0A1320" }
                }
                popup: Popup {
                    y: agentBox.height + 2
                    width: Math.max(agentBox.width, 240)
                    implicitHeight: Math.min(240, contentItem.implicitHeight + 4)
                    padding: 2
                    contentItem: ListView {
                        clip: true
                        implicitHeight: contentHeight
                        model: agentBox.popup.visible ? agentBox.delegateModel : null
                        currentIndex: agentBox.highlightedIndex
                    }
                    background: Rectangle { color: "#0A1320"; border.color: "#1E3550"; border.width: 1; radius: 6 }
                }
            }

            Text { text: "PROYECTO"; color: "#6E8EAD"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 0.9 }
            Rectangle {
                Layout.preferredWidth: 165
                implicitHeight: 26
                radius: 5
                color: "#09111B"
                border.width: 1
                border.color: projInput.activeFocus ? "#22D3EE" : "#1E3550"
                TextInput {
                    id: projInput
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    color: "#EAF4FF"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: agyBridge.activeProject
                    onEditingFinished: agyBridge.setProject(text)
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !projInput.text && !projInput.activeFocus
                        text: "(opcional)"
                        color: "#4F6B88"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text { text: "PERMISOS"; color: "#6E8EAD"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 0.9 }
            Repeater {
                model: [
                    { id: "auto", label: "ADMIN", color: "#F59E0B" },
                    { id: "sandbox", label: "SANDBOX", color: "#38BDF8" },
                    { id: "safe", label: "SEGURO", color: "#10B981" }
                ]
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.label
                    accent: modelData.color
                    active: agyBridge.permissionMode === modelData.id
                    implicitWidth: 74
                    implicitHeight: 26
                    fontSize: 9
                    onClicked: agyBridge.setPermissionMode(modelData.id)
                }
            }
        }
    }

    // Streaming Output Panel
    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: true
        title: "Flujo de Salida · stream-json"
        subtitle: (agyBridge.accountEmail ? agyBridge.accountEmail + "  ·  " : "")
                  + (agyBridge.lastConversationId ? "ID " + agyBridge.lastConversationId.slice(0, 12) : agyBridge.activeWorkspace)
        accent: agyBridge.quotaExhausted ? "#F43F5E" : "#10B981"

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#05090F"
            border.color: "#162A40"
            border.width: 1
            radius: 6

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
                    color: "#CBE4F9"
                    selectionColor: "#1D4E5E"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 12
                    text: agyBridge.outputLog
                    background: null
                    onTextChanged: {
                        if (autoScrollBtn.active) {
                            Qt.callLater(outScroll.scrollToBottom)
                        }
                    }
                    onContentHeightChanged: {
                        if (autoScrollBtn.active) {
                            Qt.callLater(outScroll.scrollToBottom)
                        }
                    }
                }
            }
        }

        // Critical action confirmation banner (admin mode guard)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 54
            visible: agyBridge.criticalPending
            radius: 6
            color: "#22180A"
            border.width: 1
            border.color: "#F59E0B"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 10

                Text { text: "⚠"; color: "#FBBF24"; font.pixelSize: 16 }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Confirmación crítica: " + agyBridge.criticalReason
                        color: "#FEF3C7"
                        font.family: "Noto Sans"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: agyBridge.criticalPromptPreview
                        color: "#FCD34D"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 9
                    }
                }

                ActionButton {
                    text: "Confirmar y ejecutar"
                    accent: "#F59E0B"
                    active: true
                    implicitWidth: 152
                    implicitHeight: 32
                    fontSize: 10
                    onClicked: agyBridge.confirmCriticalPrompt()
                }
                ActionButton {
                    text: "Cancelar"
                    danger: true
                    implicitWidth: 82
                    implicitHeight: 32
                    fontSize: 10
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
            radius: 6
            color: "#221018"
            border.width: 1
            border.color: "#F43F5E"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 10

                Text {
                    text: "⚠"
                    color: "#FB7185"
                    font.pixelSize: 15
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Cuota agotada en " + agyBridge.accountEmail
                        color: "#FFE4E8"
                        font.family: "Noto Sans"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: agyBridge.quotaMessage || "Cierra sesión e inicia con tu cuenta de respaldo para continuar."
                        color: "#FDA4AF"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 9
                    }
                }

                ActionButton {
                    text: agyBridge.authBusy ? "Abriendo..." : "Cambiar a cuenta de respaldo"
                    badge: "↻"
                    accent: "#F59E0B"
                    active: true
                    muted: agyBridge.authBusy
                    implicitWidth: 210
                    implicitHeight: 32
                    fontSize: 10
                    onClicked: agyBridge.switchAccount()
                }

                ActionButton {
                    text: "Cerrar sesión"
                    danger: true
                    muted: agyBridge.authBusy
                    implicitWidth: 96
                    implicitHeight: 32
                    fontSize: 10
                    onClicked: agyBridge.logoutAccount()
                }

                ActionButton {
                    text: "×"
                    implicitWidth: 28
                    implicitHeight: 28
                    fontSize: 11
                    onClicked: agyBridge.dismissQuotaAlert()
                }
            }
        }

        // Input Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 54
                radius: 6
                color: "#09111B"
                border.width: 1
                border.color: promptInput.activeFocus ? "#22D3EE" : "#1E3550"

                TextInput {
                    id: promptInput
                    anchors.fill: parent
                    anchors.margins: 12
                    color: "#EAF4FF"
                    font.family: "Noto Sans"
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
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !promptInput.text && !promptInput.activeFocus
                        text: "Escribe una orden para AGY (Enter para transmitir)..."
                        color: "#4F6B88"
                        font.family: "Noto Sans"
                        font.pixelSize: 12
                    }
                }
            }

            ActionButton {
                text: "ENVIAR"
                badge: "▶"
                accent: "#10B981"
                active: !agyBridge.busy
                muted: agyBridge.busy
                implicitWidth: 108
                implicitHeight: 54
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
                implicitWidth: 100
                implicitHeight: 54
                onClicked: agyBridge.killActiveTask()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ActionButton {
                text: "Copiar salida"
                implicitWidth: 108
                implicitHeight: 28
                fontSize: 10
                onClicked: appLauncher.copyText(agyBridge.outputLog)
            }
            ActionButton {
                text: "Limpiar consola"
                implicitWidth: 118
                implicitHeight: 28
                fontSize: 10
                onClicked: agyBridge.clearOutput()
            }
            ActionButton {
                id: autoScrollBtn
                property bool autoFollow: true
                text: autoFollow ? "FINAL: ON" : "FINAL: OFF"
                accent: autoFollow ? "#10B981" : "#64748B"
                active: autoFollow
                implicitWidth: 92
                implicitHeight: 28
                fontSize: 10
                onClicked: {
                    autoFollow = !autoFollow
                    if (autoFollow) Qt.callLater(outScroll.scrollToBottom)
                }
            }
            ActionButton {
                text: agyBridge.resumeEnabled ? "MEMORIA: ON" : "MEMORIA: OFF"
                accent: agyBridge.resumeEnabled ? "#22D3EE" : "#64748B"
                active: agyBridge.resumeEnabled
                implicitWidth: 112
                implicitHeight: 28
                fontSize: 10
                onClicked: agyBridge.setResumeEnabled(!agyBridge.resumeEnabled)
            }
            ActionButton {
                text: "Nueva sesión"
                accent: "#38BDF8"
                implicitWidth: 102
                implicitHeight: 28
                fontSize: 10
                onClicked: agyBridge.newSession()
            }
            ActionButton {
                text: "Portapapeles →"
                accent: "#818CF8"
                implicitWidth: 116
                implicitHeight: 28
                fontSize: 10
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
                text: "Abrir TUI en Konsole"
                accent: "#38BDF8"
                implicitWidth: 152
                implicitHeight: 28
                fontSize: 10
                onClicked: agyBridge.openAgyTerminal()
            }
        }
    }
}
