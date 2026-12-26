import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// AG-02 AGY BRIDGE: Unified AI command hub combining Núcleo IA (ex 01-B),
// Consola Stream & Parámetros (ex CO-02), and MCP/Plugins/Convs/Infra (ex MC-03).
FocusStage {
    id: root
    property int activeModule: 0
    property bool autoFollow: true

    currentIndex: root.activeModule
    onModuleChanged: (idx) => { root.activeModule = idx }
    modules: [
        { code: "02-A", title: "Núcleo",  icon: "ai",       metric: agyBridge.quotaExhausted ? "0%" : (agyBridge.usagePercent >= 0 ? agyBridge.usagePercent + "%" : "..."), accent: agyBridge.quotaExhausted ? Theme.err : Theme.ok, comp: compAiCore, tip: "02-A Núcleo IA: cuota semanal, cuenta activa, Antigravity 2.0 y accesos tácticos rápidos." },
        { code: "02-B", title: "Consola", icon: "terminal", metric: agyBridge.busy ? "TX" : "RDY", accent: agyBridge.busy ? Theme.warn : Theme.ok, comp: compStream, tip: "02-B Consola: flujo en vivo stream-json de AGY CLI, envío de órdenes y guardia crítica." },
        { code: "02-C", title: "Config",  icon: "sliders",  metric: agyBridge.activeEffort.toUpperCase(), accent: Theme.jadeGlow, comp: compParams, tip: "02-C Parámetros: modelo, esfuerzo, modo, permisos, workspace, agente, proyecto y memoria continua." },
        { code: "02-D", title: "MCP",     icon: "mcp",      metric: agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length, accent: Theme.jadeGlow, comp: compMcp, tip: "02-D MCP: activar o desactivar servidores MCP reales configurados en AGY." },
        { code: "02-E", title: "Plugins", icon: "apps",     metric: agyBridge.pluginsEnabledCount + "/" + agyBridge.plugins.length, accent: Theme.sageMuted, comp: compPlugins, tip: "02-E Plugins: gestionar plugins y paquetes de skills instalados en AGY." },
        { code: "02-F", title: "Convs",   icon: "list",     metric: String(agyBridge.conversations.length), accent: Theme.jadeSoft, comp: compConvs, tip: "02-F Convs: explorar, retomar, compactar o eliminar conversaciones guardadas de AGY." },
        { code: "02-G", title: "Infra",   icon: "server",   metric: agyBridge.serverStatus === "active" ? "ON" : "OFF", accent: agyBridge.serverStatus === "active" ? Theme.ok : Theme.warn, comp: compInfra, tip: "02-G Infra: servidor AGY compartido, daemon de control remoto y agentes registrados." }
    ]

    // ---------- 02-A: Núcleo IA & Quick Actions ----------
    Component {
        id: compAiCore
        HudPanel {
            code: "02-A"
            title: "Núcleo IA · Antigravity & AGY"
            subtitle: "v" + agyBridge.agyVersion + " · " + agyBridge.accountEmail
            tip: "02-A Núcleo IA: monitor de cuota semanal, sesión de Google/AGY y órdenes rápidas."
            accent: agyBridge.quotaExhausted ? Theme.err : Theme.ok
            pad: 16

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 18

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
                        tip: "Cuota disponible de tu cuenta actual de AGY. Cuando llega a 0% puedes cambiar a cuenta de respaldo."
                        accent: Theme.ok
                        invertWarning: true
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 92
                        color: Theme.voidBg
                        border.width: 1
                        border.color: Theme.border
                        HoverHandler { id: agyCardHover }
                        HudTip { visible: agyCardHover.hovered; text: "Resumen de estado de Antigravity 2.0, MCP, plugins, conversaciones y servicios AGY." }
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 6
                            RowLayout {
                                spacing: 8
                                Rectangle { width: 8; height: 8; color: agyBridge.antigravityRunning ? Theme.okBright : Theme.borderStrong }
                                Text {
                                    text: agyBridge.antigravityRunning ? "Antigravity 2.0 ACTIVO" : "Antigravity 2.0 en espera"
                                    color: Theme.textBright; font.family: Theme.fontDisplay; font.pixelSize: 13; font.weight: Font.DemiBold
                                }
                            }
                            Text {
                                text: "MCP: " + agyBridge.mcpEnabledCount + "/" + agyBridge.mcpServers.length
                                      + "  ·  Plugins: " + agyBridge.pluginsEnabledCount
                                      + "  ·  Sesiones: " + agyBridge.localConvCount
                                color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 10
                            }
                            Text {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: "SRV: " + agyBridge.serverStatus.toUpperCase() + "  ·  REM: " + agyBridge.remoteStatus.toUpperCase()
                                color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        ActionButton {
                            Layout.fillWidth: true
                            iconName: "ai"
                            text: "Antigravity 2"
                            tip: "Abrir la aplicación de escritorio Antigravity 2.0."
                            accent: Theme.jadeGlow
                            active: agyBridge.antigravityRunning
                            implicitHeight: 36; fontSize: 11
                            onClicked: agyBridge.launchAntigravity()
                        }
                        ActionButton {
                            iconName: "users"
                            text: agyBridge.signedIn ? (agyBridge.quotaExhausted ? "Respaldo" : "Cuenta") : "Entrar"
                            tip: agyBridge.signedIn ? "Cerrar sesión actual e iniciar con una cuenta de respaldo en Konsole." : "Iniciar sesión en AGY con tu cuenta de Google."
                            accent: agyBridge.quotaExhausted ? Theme.err : (agyBridge.signedIn ? Theme.warn : Theme.ok)
                            active: agyBridge.quotaExhausted || !agyBridge.signedIn
                            muted: agyBridge.authBusy
                            implicitWidth: 104; implicitHeight: 36; fontSize: 11
                            onClicked: agyBridge.signedIn ? agyBridge.switchAccount() : agyBridge.loginAccount()
                        }
                    }
                }

                Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Theme.border }

                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 12
                    Text { text: "ÓRDENES RÁPIDAS & ENLACES IA"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.5 }

                    GridLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true; columns: 2; rowSpacing: 10; columnSpacing: 10
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "terminal"; iconSize: 18; fontSize: 13; text: "AGY Terminal"; tip: "Abrir la interfaz interactiva (TUI) de AGY CLI en Konsole."; accent: Theme.jadeGlow; onClicked: agyBridge.openAgyTerminal() }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "globe"; iconSize: 18; fontSize: 13; text: "OpenCode Hub"; tip: "Abrir OpenCode web local en el puerto 14096."; accent: Theme.sageMuted; onClicked: appLauncher.launchApp("opencode") }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "code"; iconSize: 18; fontSize: 13; text: "Estado Repo"; tip: "Pedir a AGY un resumen rápido del repositorio activo y abrir 02-B Consola."; accent: Theme.ok; onClicked: { agyBridge.runQuickAction("repo_status"); root.activeModule = 1 } }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "pulse"; iconSize: 18; fontSize: 13; text: "Salud PC"; tip: "Ejecutar diagnóstico de rendimiento/salud del PC mediante AGY."; accent: Theme.ok; onClicked: { agyBridge.runQuickAction("system_health"); root.activeModule = 1 } }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "list"; iconSize: 18; fontSize: 13; text: "Plan 3 Pasos"; tip: "Solicitar a AGY un plan ejecutivo de 3 pasos para el siguiente hito."; accent: Theme.jadeGlow; onClicked: { agyBridge.runQuickAction("plan_next"); root.activeModule = 1 } }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "server"; iconSize: 18; fontSize: 13; text: "AGY Hub :4400"; tip: "Abrir el panel web local del servidor AGY en el puerto 4400."; accent: Theme.jadeSoft; onClicked: agyBridge.openAgyHub() }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "mcp"; iconSize: 18; fontSize: 13; text: "Servidores MCP (" + agyBridge.mcpEnabledCount + ")"; tip: "Ir al módulo 02-D para activar o desactivar servidores MCP."; accent: Theme.jadeGlow; onClicked: root.activeModule = 3 }
                        ActionButton { Layout.fillWidth: true; Layout.fillHeight: true; implicitHeight: 54; iconName: "sync"; iconSize: 18; fontSize: 13; text: "Sincronizar"; tip: "Actualizar cuota, modelos, MCP, plugins, conversaciones y servicios AGY."; accent: Theme.jadeSoft; onClicked: agyBridge.refreshAll() }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        ActionButton {
                            Layout.fillWidth: true; iconName: "stop"; iconSize: 14
                            text: agyBridge.busy ? "PARADA DE EMERGENCIA (AGY ACTIVO)" : "KILL SWITCH AGY"
                            tip: "Terminar inmediatamente cualquier turno activo de AGY lanzado desde el puente."
                            danger: true; implicitHeight: 38; fontSize: 11
                            onClicked: agyBridge.killActiveTask()
                        }
                        ActionButton { iconName: "camera"; text: "Captura"; tip: "Abrir Spectacle para capturar pantalla."; accent: Theme.sageMuted; implicitWidth: 116; implicitHeight: 38; fontSize: 11; onClicked: appLauncher.systemAction("screenshot") }
                        ActionButton { iconName: "lock"; text: "Bloquear"; tip: "Bloquear inmediatamente la sesión."; accent: Theme.warn; implicitWidth: 116; implicitHeight: 38; fontSize: 11; onClicked: appLauncher.systemAction("lock") }
                    }
                }
            }
        }
    }

    // ---------- 02-B: Large Centralized Stream Console ----------
    Component {
        id: compStream
        HudPanel {
            code: "02-B"
            title: "Flujo de Salida · stream-json"
            subtitle: agyBridge.activeModel + " · " + agyBridge.activeMode.toUpperCase() + " · " + agyBridge.permissionMode.toUpperCase()
            tip: "02-B Consola: salida en streaming de AGY CLI. Mantiene la vista anclada al final cuando FINAL: ON está activo."
            accent: agyBridge.quotaExhausted ? Theme.err : (agyBridge.busy ? Theme.warn : Theme.ok)
            pad: 12

            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true
                color: Theme.voidBg; border.color: Theme.border; border.width: 1

                ScrollView {
                    id: outScroll
                    anchors.fill: parent; anchors.margins: 12; clip: true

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
                        readOnly: true; wrapMode: TextEdit.Wrap; selectByMouse: true
                        color: Theme.text; selectionColor: Theme.jade; selectedTextColor: Theme.textBright
                        font.family: Theme.fontMono; font.pixelSize: 13
                        text: agyBridge.outputLog
                        background: null
                        onTextChanged: { if (root.autoFollow) Qt.callLater(outScroll.scrollToBottom) }
                        onContentHeightChanged: { if (root.autoFollow) Qt.callLater(outScroll.scrollToBottom) }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 50
                visible: agyBridge.criticalPending
                color: Theme.warnWell; border.width: 1; border.color: Theme.warn
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                    HudIcon { name: "warn"; width: 16; height: 16; color: Theme.warn }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "CONFIRMACIÓN CRÍTICA: " + agyBridge.criticalReason; color: Theme.warnBright; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: agyBridge.criticalPromptPreview; color: Theme.warn; font.family: Theme.fontMono; font.pixelSize: 9 }
                    }
                    ActionButton { text: "Confirmar"; iconName: "check"; tip: "Autorizar y ejecutar esta acción potencialmente destructiva."; accent: Theme.warn; active: true; invertedActive: true; implicitHeight: 30; fontSize: 9; onClicked: agyBridge.confirmCriticalPrompt() }
                    ActionButton { text: "Cancelar"; iconName: "close"; tip: "Abortar la orden crítica sin ejecutarla."; danger: true; implicitHeight: 30; fontSize: 9; onClicked: agyBridge.cancelCriticalPrompt() }
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 50
                visible: agyBridge.quotaExhausted
                color: Theme.errWell; border.width: 1; border.color: Theme.err
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 8
                    HudIcon { name: "warn"; width: 16; height: 16; color: Theme.err }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "CUOTA AGOTADA" + (agyBridge.accountEmail ? " (" + agyBridge.accountEmail + ")" : ""); color: Theme.errBright; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold }
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: agyBridge.quotaMessage || "Cambia a tu cuenta de respaldo."; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 9 }
                    }
                    ActionButton { text: "Respaldo"; tip: "Cerrar sesión y entrar con otra cuenta de Google."; accent: Theme.err; active: true; muted: agyBridge.authBusy; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.switchAccount() }
                    ActionButton { text: "Entrar"; tip: "Iniciar sesión en AGY con tu navegador."; accent: Theme.ok; muted: agyBridge.authBusy; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.loginAccount() }
                    ActionButton { text: "Salir"; tip: "Cerrar la sesión activa de AGY CLI."; danger: true; muted: agyBridge.authBusy; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.logoutAccount() }
                    ActionButton { iconName: "close"; iconOnly: true; tip: "Ocultar aviso de cuota."; implicitWidth: 28; implicitHeight: 28; onClicked: agyBridge.dismissQuotaAlert() }
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 50
                    color: Theme.voidBg; border.color: promptInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong; border.width: 1
                    Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 3; color: promptInput.activeFocus ? Theme.jadeGlow : Theme.border }
                    TextInput {
                        id: promptInput
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; anchors.topMargin: 8; anchors.bottomMargin: 8
                        color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 13
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        Keys.onReturnPressed: {
                            var cmd = promptInput.text.trim()
                            if (cmd.length > 0 && !agyBridge.busy) { agyBridge.sendPrompt(cmd); promptInput.text = "" }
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
                    iconName: "send"; text: "ENVIAR"
                    tip: "Enviar la orden escrita a AGY CLI con los parámetros activos (Enter)."
                    accent: Theme.ok; active: !agyBridge.busy; invertedActive: !agyBridge.busy; muted: agyBridge.busy
                    implicitWidth: 112; implicitHeight: 50; fontSize: 10
                    onClicked: {
                        var cmd = promptInput.text.trim()
                        if (cmd.length > 0) { agyBridge.sendPrompt(cmd); promptInput.text = "" }
                    }
                }
                ActionButton {
                    iconName: "stop"; iconOnly: true; iconSize: 16
                    tip: "Detener inmediatamente la ejecución actual de AGY."
                    danger: true; implicitWidth: 50; implicitHeight: 50
                    onClicked: agyBridge.killActiveTask()
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 6
                ActionButton { iconName: "clipboard"; text: "Copiar"; tip: "Copiar todo el texto de la consola al portapapeles."; implicitHeight: 28; fontSize: 9; onClicked: appLauncher.copyText(agyBridge.outputLog) }
                ActionButton { iconName: "trash"; text: "Limpiar"; tip: "Vaciar el historial visible de la consola (no borra la sesión de AGY)."; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.clearOutput() }
                ActionButton {
                    iconName: "list"; text: root.autoFollow ? "FINAL: ON" : "FINAL: OFF"
                    tip: root.autoFollow ? "Desactivar seguimiento automático para leer mensajes antiguos." : "Activar seguimiento automático para ver siempre la última línea."
                    accent: root.autoFollow ? Theme.ok : Theme.textDim; active: root.autoFollow
                    implicitHeight: 28; fontSize: 9
                    onClicked: { root.autoFollow = !root.autoFollow; if (root.autoFollow) Qt.callLater(outScroll.scrollToBottom) }
                }
                ActionButton {
                    iconName: "sync"; text: agyBridge.resumeEnabled ? "MEM: ON" : "MEM: OFF"
                    tip: "Activar o desactivar memoria continua (--resume) entre turnos."
                    accent: agyBridge.resumeEnabled ? Theme.jadeGlow : Theme.textDim; active: agyBridge.resumeEnabled
                    implicitHeight: 28; fontSize: 9
                    onClicked: agyBridge.setResumeEnabled(!agyBridge.resumeEnabled)
                }
                ActionButton { text: "Nueva sesión"; tip: "Olvidar el ID actual y abrir una conversación limpia en el próximo turno."; accent: Theme.jadeSoft; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.newSession() }
                ActionButton {
                    iconName: "clipboard"; text: "Pegar"
                    tip: "Insertar el contenido actual del portapapeles (wl-paste) en el campo de orden."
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
                ActionButton { iconName: "terminal"; text: "TUI"; tip: "Abrir AGY en modo terminal interactivo (Konsole)."; accent: Theme.jadeGlow; implicitHeight: 28; fontSize: 9; onClicked: agyBridge.openAgyTerminal() }
            }
        }
    }

    // ---------- 02-C: Mission Parameters ----------
    Component {
        id: compParams
        HudPanel {
            code: "02-C"
            title: "Parámetros de Misión AGY"
            subtitle: agyBridge.accountEmail + (agyBridge.lastConversationId ? " · ID " + agyBridge.lastConversationId.slice(0, 12) : "")
            tip: "02-C Parámetros: define el modelo, nivel de razonamiento, modo, permisos y carpeta de trabajo."
            accent: Theme.jadeGlow
            pad: 20

            GridLayout {
                Layout.fillWidth: true; Layout.maximumWidth: 920
                columns: 2; rowSpacing: 18; columnSpacing: 24

                Text { text: "MODELO ACTIVO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                ComboBox {
                    id: modelBox
                    Layout.fillWidth: true; Layout.preferredHeight: 38
                    model: agyBridge.models; textRole: "label"; valueRole: "id"
                    currentIndex: {
                        for (var i = 0; i < agyBridge.models.length; i++) if (agyBridge.models[i].id === agyBridge.activeModel) return i
                        return 0
                    }
                    onActivated: agyBridge.setModel(currentValue)
                    contentItem: Text { leftPadding: 12; text: modelBox.displayText; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
                    background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    delegate: ItemDelegate {
                        required property int index; required property var modelData
                        width: modelBox.width; highlighted: modelBox.highlightedIndex === index
                        contentItem: Text { text: modelData.label; color: highlighted ? Theme.jadeGlow : Theme.text; font.family: Theme.fontMono; font.pixelSize: 11 }
                        background: Rectangle { color: highlighted ? Theme.jadeWell : Theme.voidBg }
                    }
                    popup: Popup {
                        y: modelBox.height + 1; width: modelBox.width; implicitHeight: Math.min(280, contentItem.implicitHeight + 4); padding: 2
                        contentItem: ListView { clip: true; implicitHeight: contentHeight; model: modelBox.popup.visible ? modelBox.delegateModel : null; currentIndex: modelBox.highlightedIndex }
                        background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    }
                    HoverHandler { id: mh }
                    HudTip { visible: mh.hovered; text: "Selecciona el modelo de IA que usará AGY (se sincroniza automáticamente con el esfuerzo)." }
                }

                Text { text: "ESFUERZO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: ["low", "medium", "high", "xhigh", "max"]
                        delegate: ActionButton {
                            required property string modelData
                            text: modelData.toUpperCase()
                            tip: "Ajustar nivel de esfuerzo/razonamiento a «" + modelData.toUpperCase() + "»."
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
                            { id: "plan", label: "PLAN", tip: "Modo PLAN: analiza y propone antes de editar archivos." },
                            { id: "accept-edits", label: "EDITS", tip: "Modo EDITS: aplica ediciones de código automáticamente." },
                            { id: "auto", label: "AUTO", tip: "Modo AUTO: ejecuta acciones y ediciones de forma autónoma." }
                        ]
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label; tip: modelData.tip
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
                            { id: "auto", label: "ADMIN", color: Theme.warn, tip: "ADMIN: administración sin bloqueos con confirmación solo para órdenes críticas destructivas." },
                            { id: "sandbox", label: "SANDBOX", color: Theme.jadeGlow, tip: "SANDBOX: ejecuta comandos en entorno aislado (--sandbox)." },
                            { id: "safe", label: "SEGURO", color: Theme.ok, tip: "SEGURO: solo permite comandos de lectura incluidos en la lista segura." }
                        ]
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label; tip: modelData.tip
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
                    Layout.fillWidth: true; Layout.preferredHeight: 38
                    model: agyBridge.workspaces
                    currentIndex: Math.max(0, agyBridge.workspaces.indexOf(agyBridge.activeWorkspace))
                    onActivated: agyBridge.setWorkspace(currentText)
                    contentItem: Text { leftPadding: 12; text: wsBox.displayText; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: Text.AlignVCenter; elide: Text.ElideMiddle }
                    background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    delegate: ItemDelegate {
                        required property int index; required property string modelData
                        width: wsBox.width; highlighted: wsBox.highlightedIndex === index
                        contentItem: Text { text: modelData; elide: Text.ElideMiddle; color: highlighted ? Theme.jadeGlow : Theme.text; font.family: Theme.fontMono; font.pixelSize: 10 }
                        background: Rectangle { color: highlighted ? Theme.jadeWell : Theme.voidBg }
                    }
                    popup: Popup {
                        y: wsBox.height + 1; width: wsBox.width; implicitHeight: Math.min(240, contentItem.implicitHeight + 4); padding: 2
                        contentItem: ListView { clip: true; implicitHeight: contentHeight; model: wsBox.popup.visible ? wsBox.delegateModel : null; currentIndex: wsBox.highlightedIndex }
                        background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    }
                    HoverHandler { id: wsh }
                    HudTip { visible: wsh.hovered; text: "Directorio de trabajo principal enviado a AGY con --add-dir." }
                }

                Text { text: "AGENTE"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                ComboBox {
                    id: agentBox
                    Layout.fillWidth: true; Layout.preferredHeight: 38
                    model: ["(estándar)"].concat(agyBridge.agents)
                    currentIndex: agyBridge.activeAgent ? Math.max(0, agyBridge.agents.indexOf(agyBridge.activeAgent) + 1) : 0
                    onActivated: agyBridge.setAgent(currentIndex === 0 ? "" : currentText)
                    contentItem: Text { leftPadding: 12; text: agentBox.displayText; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
                    background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    delegate: ItemDelegate {
                        required property int index; required property string modelData
                        width: agentBox.width; highlighted: agentBox.highlightedIndex === index
                        contentItem: Text { text: modelData; color: highlighted ? Theme.jadeGlow : Theme.text; font.family: Theme.fontMono; font.pixelSize: 10; elide: Text.ElideRight }
                        background: Rectangle { color: highlighted ? Theme.jadeWell : Theme.voidBg }
                    }
                    popup: Popup {
                        y: agentBox.height + 1; width: agentBox.width; implicitHeight: Math.min(240, contentItem.implicitHeight + 4); padding: 2
                        contentItem: ListView { clip: true; implicitHeight: contentHeight; model: agentBox.popup.visible ? agentBox.delegateModel : null; currentIndex: agentBox.highlightedIndex }
                        background: Rectangle { color: Theme.voidBg; border.color: Theme.borderStrong; border.width: 1 }
                    }
                    HoverHandler { id: agh }
                    HudTip { visible: agh.hovered; text: "Agente especializado opcional (--agent) registrado en AGY." }
                }

                Text { text: "PROYECTO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 38
                    color: Theme.voidBg; border.width: 1; border.color: projInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextInput {
                        id: projInput
                        anchors.fill: parent; anchors.margins: 10
                        color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        text: agyBridge.activeProject
                        onEditingFinished: agyBridge.setProject(text)
                        Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !projInput.text && !projInput.activeFocus; text: "(opcional)"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 11 }
                    }
                    HoverHandler { id: prh }
                    HudTip { visible: prh.hovered; text: "Identificador de proyecto opcional (--project) para agrupar turnos en AGY." }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                ActionButton {
                    text: agyBridge.resumeEnabled ? "MEMORIA CONTINUA (--resume): ON" : "MEMORIA CONTINUA: OFF"
                    tip: "Continuar automáticamente la misma conversación en cada orden enviada."
                    accent: agyBridge.resumeEnabled ? Theme.jadeGlow : Theme.textDim; active: agyBridge.resumeEnabled
                    implicitHeight: 34; fontSize: 10
                    onClicked: agyBridge.setResumeEnabled(!agyBridge.resumeEnabled)
                }
                ActionButton { text: "Nueva sesión"; tip: "Reiniciar el ID de conversación activa."; accent: Theme.jadeSoft; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.newSession() }
                Item { Layout.fillWidth: true }
                ActionButton { iconName: "terminal"; text: "Ir a Consola"; tip: "Volver al flujo en vivo (02-B Consola)."; accent: Theme.ok; active: true; invertedActive: true; implicitHeight: 34; fontSize: 10; onClicked: root.activeModule = 1 }
            }
        }
    }

    // ---------- 02-D: MCP Servers ----------
    Component {
        id: compMcp
        HudPanel {
            code: "02-D"
            title: "Servidores MCP"
            subtitle: agyBridge.mcpEnabledCount + " activos de " + agyBridge.mcpServers.length
            tip: "02-D Servidores MCP: enciende o apaga integraciones Model Context Protocol reales vía agy mcp enable/disable."
            accent: Theme.jadeGlow
            pad: 12

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { iconName: "sync"; text: "Actualizar"; tip: "Refrescar la lista de servidores MCP desde agy mcp list."; implicitHeight: 28; fontSize: 10; onClicked: agyBridge.refreshMcp() }
            }

            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                model: agyBridge.mcpServers
                delegate: McpRow {
                    required property var modelData
                    width: ListView.view.width
                    serverName: modelData.name; serverType: modelData.type
                    commandText: modelData.command; serverEnabled: modelData.enabled
                    onToggled: (name, enable) => agyBridge.toggleMcp(name, enable)
                }
            }
        }
    }

    // ---------- 02-E: Plugins ----------
    Component {
        id: compPlugins
        HudPanel {
            code: "02-E"
            title: "Plugins AGY"
            subtitle: agyBridge.pluginsEnabledCount + " activos de " + agyBridge.plugins.length
            tip: "02-E Plugins: activa o desactiva extensiones y paquetes de skills instalados en AGY."
            accent: Theme.sageMuted
            pad: 12

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { iconName: "sync"; text: "Actualizar"; tip: "Refrescar la lista de plugins desde agy plugin list."; implicitHeight: 28; fontSize: 10; onClicked: agyBridge.refreshPlugins() }
            }

            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                model: agyBridge.plugins
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; implicitHeight: 54
                    color: modelData.enabled ? Theme.jadeWell : Theme.voidBg
                    border.width: 1; border.color: modelData.enabled ? Theme.jade : Theme.border

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 12
                        Rectangle { width: 7; height: 7; color: modelData.enabled ? Theme.sageMuted : Theme.borderStrong }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            RowLayout {
                                spacing: 10
                                Text { text: modelData.name; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.DemiBold }
                                Text { text: "v" + modelData.version + " · " + modelData.skillsCount + " skills"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10 }
                            }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.source; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                        }
                        ActionButton {
                            text: modelData.enabled ? "ACTIVO" : "OFF"
                            tip: modelData.enabled ? "Desactivar plugin «" + modelData.name + "»." : "Activar plugin «" + modelData.name + "»."
                            accent: modelData.enabled ? Theme.sageMuted : Theme.textDim; active: modelData.enabled
                            implicitWidth: 88; implicitHeight: 28; fontSize: 10
                            onClicked: agyBridge.togglePlugin(modelData.name, !modelData.enabled)
                        }
                    }
                    HoverHandler { id: ph }
                    HudTip { visible: ph.hovered; text: "Plugin «" + modelData.name + "» v" + modelData.version + " (" + modelData.skillsCount + " skills) — " + modelData.source }
                }
            }
        }
    }

    // ---------- 02-F: Saved Conversations ----------
    Component {
        id: compConvs
        HudPanel {
            code: "02-F"
            title: "Conversaciones Guardadas"
            subtitle: agyBridge.conversationsSummary
            tip: "02-F Conversaciones: historial local de sesiones AGY para retomar, compactar o limpiar."
            accent: Theme.jadeSoft
            pad: 12

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Item { Layout.fillWidth: true }
                ActionButton { text: "Compactar"; tip: "Compactar el almacenamiento de conversaciones antiguas de AGY."; accent: Theme.warn; implicitHeight: 28; fontSize: 10; onClicked: agyBridge.compactConversations() }
                ActionButton { iconName: "sync"; text: "Actualizar"; tip: "Refrescar listado desde agy conversations list."; implicitHeight: 28; fontSize: 10; onClicked: agyBridge.refreshConversations() }
            }

            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                model: agyBridge.conversations
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; implicitHeight: 56
                    color: agyBridge.lastConversationId === modelData.id ? Theme.jadeWell : Theme.voidBg
                    border.width: 1; border.color: agyBridge.lastConversationId === modelData.id ? Theme.jadeGlow : Theme.border

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.title; color: Theme.textBright; font.family: Theme.fontBody; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { text: modelData.id.slice(0, 12) + "  ·  " + modelData.size + "  ·  " + modelData.modified + "  ·  " + modelData.status; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                        }
                        ActionButton {
                            text: "Retomar"
                            tip: "Cargar esta conversación en --resume y abrir 02-B Consola."
                            accent: Theme.jadeGlow; implicitWidth: 82; implicitHeight: 28; fontSize: 10
                            onClicked: { agyBridge.openConversation(modelData.id); root.activeModule = 1 }
                        }
                        ActionButton {
                            iconName: "trash"; iconOnly: true; danger: true
                            tip: "Eliminar permanentemente esta conversación guardada."
                            implicitWidth: 30; implicitHeight: 28
                            onClicked: agyBridge.cleanConversation(modelData.id)
                        }
                    }
                    HoverHandler { id: ch }
                    HudTip { visible: ch.hovered; text: "ID: " + modelData.id + " · " + modelData.size + " · " + modelData.modified }
                }
            }
        }
    }

    // ---------- 02-G: Shared Server, Remote Control & Agents ----------
    Component {
        id: compInfra
        RowLayout {
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true; Layout.preferredWidth: 50; Layout.fillHeight: true; spacing: 12

                HudPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 196
                    code: "02-G1"; title: "Servidor AGY Compartido"
                    subtitle: agyBridge.serverStatus.toUpperCase()
                    tip: "02-G1 Servidor AGY: gestiona el proceso compartido local (puerto 4400) y vistas web."
                    accent: agyBridge.serverStatus === "active" ? Theme.ok : Theme.jadeGlow
                    pad: 14

                    Text { Layout.fillWidth: true; wrapMode: Text.Wrap; text: agyBridge.serverDetail; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 11 }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ActionButton { Layout.fillWidth: true; iconName: "play"; text: "Iniciar"; tip: "Iniciar el servidor compartido de AGY."; accent: Theme.ok; active: agyBridge.serverStatus === "active"; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.serverAction("start") }
                        ActionButton { Layout.fillWidth: true; iconName: "sync"; text: "Reiniciar"; tip: "Reiniciar el servidor compartido de AGY."; accent: Theme.warn; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.serverAction("restart") }
                        ActionButton { iconName: "stop"; iconOnly: true; tip: "Detener el servidor compartido de AGY."; danger: true; implicitWidth: 38; implicitHeight: 34; onClicked: agyBridge.serverAction("stop") }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ActionButton { Layout.fillWidth: true; iconName: "globe"; text: "AGY Hub :4400"; tip: "Abrir el Hub web local de AGY en http://127.0.0.1:4400."; accent: Theme.jadeSoft; implicitHeight: 32; fontSize: 10; onClicked: agyBridge.openAgyHub() }
                        ActionButton { Layout.fillWidth: true; iconName: "users"; text: "Agent View"; tip: "Abrir la vista web de agentes de AGY."; accent: Theme.sageMuted; implicitHeight: 32; fontSize: 10; onClicked: agyBridge.openAgentView() }
                    }
                }

                HudPanel {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    code: "02-G2"; title: "Control Remoto AGY"
                    subtitle: agyBridge.remoteStatus.toUpperCase()
                    tip: "02-G2 Control Remoto: administra el daemon remote-control de AGY CLI."
                    accent: agyBridge.remoteStatus === "active" ? Theme.ok : Theme.warn
                    pad: 14

                    Text { Layout.fillWidth: true; wrapMode: Text.Wrap; text: agyBridge.remoteDetail; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 11 }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ActionButton { Layout.fillWidth: true; iconName: "play"; text: "Iniciar"; tip: "Iniciar el daemon de control remoto."; accent: Theme.ok; active: agyBridge.remoteStatus === "active"; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.remoteControlAction("start") }
                        ActionButton { Layout.fillWidth: true; iconName: "stop"; text: "Detener"; tip: "Detener el daemon de control remoto."; danger: true; implicitHeight: 34; fontSize: 10; onClicked: agyBridge.remoteControlAction("stop") }
                        ActionButton { iconName: "sync"; iconOnly: true; tip: "Comprobar estado actual del daemon remoto."; implicitWidth: 38; implicitHeight: 34; onClicked: agyBridge.refreshRemoteStatus() }
                    }
                }
            }

            HudPanel {
                Layout.fillWidth: true; Layout.preferredWidth: 50; Layout.fillHeight: true
                code: "02-G3"; title: "Agentes Registrados"
                subtitle: agyBridge.agents.length + " disponibles"
                tip: "02-G3 Agentes: haz clic en un agente para seleccionarlo por defecto (--agent) en 02-B Consola."
                accent: Theme.sageMuted
                pad: 14

                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                    model: agyBridge.agents
                    delegate: Rectangle {
                        required property string modelData
                        width: ListView.view.width; implicitHeight: 38
                        color: agyBridge.activeAgent === modelData ? Theme.jadeWell : Theme.voidBg
                        border.width: 1; border.color: agyBridge.activeAgent === modelData ? Theme.jadeGlow : Theme.border

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                            HudIcon { name: "ai"; width: 14; height: 14; color: agyBridge.activeAgent === modelData ? Theme.jadeGlow : Theme.textDim }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData; color: agyBridge.activeAgent === modelData ? Theme.textBright : Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 11 }
                            Text { visible: agyBridge.activeAgent === modelData; text: "ACTIVO"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 9; font.weight: Font.Bold }
                        }

                        MouseArea {
                            id: agMouse
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: agyBridge.setAgent(agyBridge.activeAgent === modelData ? "" : modelData)
                        }
                        HudTip {
                            visible: agMouse.containsMouse
                            text: agyBridge.activeAgent === modelData ? "Desactivar agente «" + modelData + "» (volver al estándar)." : "Activar agente «" + modelData + "» para los próximos turnos de AGY."
                        }
                    }
                }
            }
        }
    }
}
