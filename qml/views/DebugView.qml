import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// DB-04 DEBUG: Flujo en vivo DebugBus + herramientas de diagnóstico y recarga QML.
FocusStage {
    id: root
    property int activeModule: 0
    property bool scrollLocked: true

    function levelColor(lvl) {
        if (lvl === "ERROR") return Theme.err
        if (lvl === "WARN") return Theme.warn
        if (lvl === "OK") return Theme.ok
        if (lvl === "TOOL") return Theme.sageMuted
        if (lvl === "IPC") return Theme.jadeGlow
        if (lvl === "QML") return Theme.warnBright
        return Theme.textMuted
    }

    currentIndex: root.activeModule
    onModuleChanged: (idx) => { root.activeModule = idx }
    modules: [
        { code: "04-A", title: "Flujo en Vivo", icon: "pulse",    metric: String(debugBus.entryCount), accent: debugBus.errorCount > 0 ? Theme.err : Theme.jadeGlow, comp: compStream, tip: "04-A Flujo en Vivo: registro en tiempo real de eventos IPC, QML, voz y AGY con filtros." },
        { code: "04-B", title: "Herramientas",  icon: "settings", metric: debugBus.errorCount > 0 ? debugBus.errorCount + " ERR" : "OK", accent: debugBus.errorCount > 0 ? Theme.err : Theme.ok, comp: compTools, tip: "04-B Herramientas: auto-test del sistema, recarga en caliente QML, snapshot PNG y comandos CLI." }
    ]

    Component {
        id: compStream
        HudPanel {
            code: "04-A"; title: "Flujo de Eventos en Tiempo Real"
            subtitle: debugBus.entryCount + " eventos · " + debugBus.errorCount + " errores"
            tip: "04-A Flujo en Vivo: depuración continua de AGY Bridge HUD (también en logs/bridge.log)."
            accent: debugBus.errorCount > 0 ? Theme.err : Theme.jadeGlow; pad: 12

            RowLayout {
                Layout.fillWidth: true; spacing: 5
                Repeater {
                    model: ["ALL", "INFO", "OK", "WARN", "ERROR", "TOOL", "IPC", "QML"]
                    delegate: ActionButton {
                        required property string modelData
                        text: modelData === "ALL" ? "TODOS" : modelData
                        tip: modelData === "ALL" ? "Mostrar todos los niveles de registro." : "Filtrar eventos por nivel: " + modelData + "."
                        accent: modelData === "ALL" ? Theme.jadeGlow : root.levelColor(modelData)
                        active: debugBus.filterLevel === modelData
                        invertedActive: debugBus.filterLevel === modelData
                        implicitWidth: 56; implicitHeight: 28; fontSize: 8
                        onClicked: debugBus.setFilterLevel(modelData)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.minimumWidth: 110; implicitHeight: 28
                    color: Theme.voidBg; border.width: 1; border.color: searchInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                        HudIcon { name: "search"; width: 13; height: 13; color: Theme.textDim }
                        TextInput {
                            id: searchInput; Layout.fillWidth: true
                            color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 10
                            verticalAlignment: TextInput.AlignVCenter; clip: true
                            text: debugBus.filterText
                            onTextChanged: debugBus.setFilterText(text)
                            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !searchInput.text && !searchInput.activeFocus; text: "Filtrar origen o mensaje..."; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                        }
                    }
                }

                ActionButton {
                    iconName: "sync"; text: "Reload"
                    tip: "Validar y recargar todos los archivos QML sin cerrar la aplicación."
                    accent: Theme.jadeGlow; implicitHeight: 28; fontSize: 9
                    onClicked: bridgeHost.reloadQml()
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true
                color: Theme.voidBg; border.color: Theme.border; border.width: 1

                ListView {
                    id: logList
                    anchors.fill: parent; anchors.margins: 8; clip: true; spacing: 4
                    model: debugBus.entries
                    onCountChanged: { if (root.scrollLocked) Qt.callLater(function() { logList.positionViewAtEnd() }) }
                    Component.onCompleted: Qt.callLater(function() { logList.positionViewAtEnd() })

                    delegate: Rectangle {
                        required property var modelData
                        width: logList.width; implicitHeight: Math.max(28, msgText.implicitHeight + 10)
                        color: modelData.level === "ERROR" ? Theme.errWell : (modelData.level === "WARN" ? Theme.warnWell : Theme.panelBg)
                        border.width: 1; border.color: modelData.level === "ERROR" ? Theme.err : Theme.border

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                            Text { Layout.preferredWidth: 58; text: modelData.ts; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                            Rectangle {
                                Layout.preferredWidth: 48; implicitHeight: 17
                                color: Qt.rgba(root.levelColor(modelData.level).r, root.levelColor(modelData.level).g, root.levelColor(modelData.level).b, 0.16)
                                border.width: 1; border.color: Qt.rgba(root.levelColor(modelData.level).r, root.levelColor(modelData.level).g, root.levelColor(modelData.level).b, 0.45)
                                Text { anchors.centerIn: parent; text: modelData.level; color: root.levelColor(modelData.level); font.family: Theme.fontMono; font.pixelSize: 8; font.weight: Font.Bold }
                            }
                            Text { Layout.preferredWidth: 76; elide: Text.ElideRight; text: modelData.source; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10 }
                            Text { id: msgText; Layout.fillWidth: true; wrapMode: Text.Wrap; text: modelData.message; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: 11 }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 6
                ActionButton { iconName: "check"; text: "Auto-Test"; tip: "Ejecutar comprobaciones automáticas de QML, sensores, apps, AGY, MCP y voz."; accent: Theme.ok; implicitHeight: 28; fontSize: 9; onClicked: bridgeHost.runSelfTest() }
                ActionButton { iconName: "camera"; text: "Snapshot"; tip: "Guardar una captura PNG real de la ventana actual en logs/."; accent: Theme.jadeSoft; implicitHeight: 28; fontSize: 9; onClicked: bridgeHost.takeSnapshot() }
                ActionButton { iconName: "clipboard"; text: "Copiar"; tip: "Copiar todo el registro visible al portapapeles."; implicitHeight: 28; fontSize: 9; onClicked: appLauncher.copyText(debugBus.dumpText()) }
                ActionButton { iconName: "trash"; text: "Limpiar"; tip: "Vaciar el buffer en memoria de eventos."; danger: true; implicitHeight: 28; fontSize: 9; onClicked: debugBus.clear() }
                Item { Layout.fillWidth: true }
                ActionButton {
                    text: root.scrollLocked ? "AUTO-SCROLL: ON" : "AUTO-SCROLL: OFF"
                    tip: "Mantener el flujo anclado automáticamente al evento más reciente."
                    active: root.scrollLocked; accent: Theme.jadeGlow; implicitHeight: 28; fontSize: 9
                    onClicked: root.scrollLocked = !root.scrollLocked
                }
            }
        }
    }

    Component {
        id: compTools
        HudPanel {
            code: "04-B"; title: "Herramientas de Diagnóstico"; subtitle: debugBus.logPath
            tip: "04-B Herramientas: utilidades de mantenimiento y referencia rápida de ctl.py."
            accent: Theme.ok; pad: 20

            GridLayout {
                Layout.fillWidth: true; columns: 2; rowSpacing: 14; columnSpacing: 14
                ActionButton { Layout.fillWidth: true; implicitHeight: 62; iconName: "check"; iconSize: 20; fontSize: 13; text: "Ejecutar Auto-Test (12 checks)"; tip: "Validar todos los subsistemas integrados."; accent: Theme.ok; onClicked: bridgeHost.runSelfTest() }
                ActionButton { Layout.fillWidth: true; implicitHeight: 62; iconName: "sync"; iconSize: 20; fontSize: 13; text: "Recargar QML en vivo"; tip: "Recargar la interfaz tras editar archivos .qml."; accent: Theme.jadeGlow; onClicked: bridgeHost.reloadQml() }
                ActionButton { Layout.fillWidth: true; implicitHeight: 62; iconName: "camera"; iconSize: 20; fontSize: 13; text: "Capturar Snapshot PNG"; tip: "Generar captura de diagnóstico PNG de la ventana."; accent: Theme.jadeSoft; onClicked: bridgeHost.takeSnapshot() }
                ActionButton {
                    Layout.fillWidth: true; implicitHeight: 62; iconName: "pulse"; iconSize: 20; fontSize: 13
                    text: bridgeHost.autoReload ? "AUTO-RELOAD ACTIVO" : "Activar Auto-Reload QML"
                    tip: "Vigilar archivos .qml y recargar automáticamente al guardar cambios."
                    accent: bridgeHost.autoReload ? Theme.ok : Theme.warn
                    active: bridgeHost.autoReload
                    onClicked: bridgeHost.setAutoReload(!bridgeHost.autoReload)
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true
                color: Theme.voidBg; border.width: 1; border.color: Theme.border
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 16; spacing: 8
                    Text { text: "REFERENCIA CLI EN TIEMPO REAL"; color: Theme.jadeGlow; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.4 }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        color: Theme.text; font.family: Theme.fontMono; font.pixelSize: 12; lineHeight: 1.6
                        text: "./run.sh ctl status\n./run.sh ctl selftest\n./run.sh ctl logs --follow\n./run.sh ctl tab agy && ./run.sh ctl module 3   # MCP\n./run.sh ctl reload\n./run.sh ctl snapshot logs/ui.png\n./run.sh ctl voice status"
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
