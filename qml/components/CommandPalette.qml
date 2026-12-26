import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// GothZen KRunner-style command palette (Ctrl+K) searching views, missions, actions, apps & AGY.
Item {
    id: root
    anchors.fill: parent
    visible: false
    z: 80

    property int selectedIndex: 0
    property var results: []
    signal navigate(int tabIdx, int moduleIdx)
    signal closed()

    function open() {
        visible = true
        searchInput.text = ""
        selectedIndex = 0
        rebuildResults()
        Qt.callLater(function() { searchInput.forceActiveFocus() })
    }

    function close() {
        visible = false
        closed()
    }

    function fold(str) {
        return (str || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    }

    function buildBaseItems() {
        var items = [
            // Views & modules
            { kind: "VISTA", label: "CR-01 · 01-A Telemetría", sub: "Diales CPU/RAM/Disco/Batería", icon: "cpu", accent: Theme.jadeGlow, run: function() { root.navigate(0, 0) } },
            { kind: "VISTA", label: "CR-01 · 01-B Favoritas", sub: "Aplicaciones fijadas", icon: "star-fill", accent: Theme.warn, run: function() { root.navigate(0, 1) } },
            { kind: "VISTA", label: "CR-01 · 01-C Todas las Apps", sub: "Catálogo completo .desktop", icon: "apps", accent: Theme.jadeSoft, run: function() { root.navigate(0, 2) } },
            { kind: "VISTA", label: "CR-01 · 01-D Misiones & Auto", sub: "Editor de modos y automatizaciones", icon: "focus", accent: Theme.ok, run: function() { root.navigate(0, 3) } },
            { kind: "VISTA", label: "CR-01 · 01-E KDE Plasma", sub: "Spectacle, escritorios KWin, KDE Connect", icon: "camera", accent: Theme.sageMuted, run: function() { root.navigate(0, 4) } },
            { kind: "VISTA", label: "AG-02 · 02-A Núcleo IA", sub: "Cuota, cuenta y órdenes rápidas", icon: "ai", accent: Theme.ok, run: function() { root.navigate(1, 0) } },
            { kind: "VISTA", label: "AG-02 · 02-B Consola", sub: "Streaming stream-json de AGY", icon: "terminal", accent: Theme.jadeGlow, run: function() { root.navigate(1, 1) } },
            { kind: "VISTA", label: "AG-02 · 02-C Config AGY", sub: "Modelo, esfuerzo, permisos, resume", icon: "sliders", accent: Theme.jadeGlow, run: function() { root.navigate(1, 2) } },
            { kind: "VISTA", label: "AG-02 · 02-D MCP", sub: "Servidores MCP activos", icon: "mcp", accent: Theme.jadeGlow, run: function() { root.navigate(1, 3) } },
            { kind: "VISTA", label: "AG-02 · 02-E Plugins", sub: "Plugins y skills instalados", icon: "apps", accent: Theme.sageMuted, run: function() { root.navigate(1, 4) } },
            { kind: "VISTA", label: "AG-02 · 02-F Convs", sub: "Conversaciones guardadas", icon: "list", accent: Theme.jadeSoft, run: function() { root.navigate(1, 5) } },
            { kind: "VISTA", label: "AG-02 · 02-G Infra", sub: "Servidor compartido y control remoto", icon: "server", accent: Theme.warn, run: function() { root.navigate(1, 6) } },
            { kind: "VISTA", label: "SY-03 · 03-A Histórico", sub: "Curvas CPU/RAM/Red", icon: "pulse", accent: Theme.jadeGlow, run: function() { root.navigate(2, 0) } },
            { kind: "VISTA", label: "SY-03 · 03-B Térmico & Núcleos", sub: "Sensores hwmon y hilos CPU", icon: "temp", accent: Theme.warn, run: function() { root.navigate(2, 1) } },
            { kind: "VISTA", label: "SY-03 · 03-C Procesos", sub: "Top procesos con SIGTERM seguro", icon: "list", accent: Theme.jadeSoft, run: function() { root.navigate(2, 2) } },
            { kind: "VISTA", label: "DB-04 · 04-A Debug en Vivo", sub: "Flujo DebugBus con filtros", icon: "pulse", accent: Theme.jadeGlow, run: function() { root.navigate(3, 0) } },
            { kind: "VISTA", label: "DB-04 · 04-B Herramientas Debug", sub: "Selftest, Hot-Reload, snapshot", icon: "settings", accent: Theme.ok, run: function() { root.navigate(3, 1) } },
            { kind: "VISTA", label: "VZ-05 · 05-A Enlace de Voz", sub: "Retícula «Hola Xisqua»", icon: "voice", accent: Theme.jadeGlow, run: function() { root.navigate(4, 0) } },
            { kind: "VISTA", label: "VZ-05 · 05-B Personalización Voz", sub: "Ciudad, TTL Whisper, limpieza caché", icon: "settings", accent: Theme.sageMuted, run: function() { root.navigate(4, 1) } },

            // Quick Actions & KDE
            { kind: "ACCIÓN", label: "Captura región → Analizar en Consola", sub: "Spectacle + envío a AGY 02-B", icon: "camera", accent: Theme.warn, run: function() { kdeCtrl.captureScreenshot("region", true) } },
            { kind: "ACCIÓN", label: "Captura región → Portapapeles", sub: "Spectacle background copy", icon: "camera", accent: Theme.sageMuted, run: function() { kdeCtrl.captureScreenshot("region", false) } },
            { kind: "ACCIÓN", label: "Escritorio siguiente (KWin)", sub: "Cambiar escritorio virtual", icon: "next", accent: Theme.jadeSoft, run: function() { kdeCtrl.nextDesktop() } },
            { kind: "ACCIÓN", label: "Escritorio anterior (KWin)", sub: "Volver al escritorio previo", icon: "prev", accent: Theme.jadeSoft, run: function() { kdeCtrl.prevDesktop() } },
            { kind: "ACCIÓN", label: "Mostrar / ocultar escritorio", sub: "KWin showDesktop", icon: "win-max", accent: Theme.jadeGlow, run: function() { kdeCtrl.toggleShowDesktop() } },
            { kind: "ACCIÓN", label: "Estado Repo (AGY)", sub: "Diagnóstico rápido en 02-B", icon: "code", accent: Theme.ok, run: function() { agyBridge.runQuickAction("repo_status"); root.navigate(1, 1) } },
            { kind: "ACCIÓN", label: "Salud PC (AGY)", sub: "Análisis de rendimiento", icon: "pulse", accent: Theme.ok, run: function() { agyBridge.runQuickAction("system_health"); root.navigate(1, 1) } },
            { kind: "ACCIÓN", label: "Plan 3 Pasos (AGY)", sub: "Siguiente hito táctico", icon: "list", accent: Theme.jadeGlow, run: function() { agyBridge.runQuickAction("plan_next"); root.navigate(1, 1) } },
            { kind: "ACCIÓN", label: "Abrir Antigravity 2.0", sub: "Aplicación de escritorio", icon: "ai", accent: Theme.jadeGlow, run: function() { agyBridge.launchAntigravity() } },
            { kind: "ACCIÓN", label: "Abrir AGY Terminal (TUI)", sub: "Sesión interactiva Konsole", icon: "terminal", accent: Theme.jadeGlow, run: function() { agyBridge.openAgyTerminal() } },
            { kind: "ACCIÓN", label: "Abrir AGY Hub :4400", sub: "Interfaz web local", icon: "server", accent: Theme.jadeSoft, run: function() { agyBridge.openAgyHub() } },
            { kind: "ACCIÓN", label: "Alternar escucha Xisqua", sub: "Activar o detener wake word", icon: "voice", accent: Theme.jadeGlow, run: function() { voiceCtrl.toggleListening() } },
            { kind: "ACCIÓN", label: "Hablar orden ahora", sub: "Salta la frase wake / barge-in", icon: "mic", accent: Theme.warn, run: function() { voiceCtrl.triggerNow() } },
            { kind: "ACCIÓN", label: "Silenciar voz TTS", sub: "Detiene lectura Piper actual", icon: "vol-mute", accent: Theme.err, run: function() { voiceCtrl.stopSpeaking() } },
            { kind: "ACCIÓN", label: "Reproducir / Pausar música", sub: "MPRIS inteligente (Strawberry)", icon: "play", accent: Theme.jadeGlow, run: function() { mediaCtrl.playPause() } },
            { kind: "ACCIÓN", label: "Alternar Wi-Fi", sub: "Encender o apagar radio Wi-Fi", icon: "wifi", accent: Theme.jadeGlow, run: function() { deviceCtrl.setWifi(!deviceCtrl.wifiEnabled) } },
            { kind: "ACCIÓN", label: "Alternar Bluetooth", sub: "Encender o apagar Bluetooth", icon: "bt", accent: Theme.jadeSoft, run: function() { deviceCtrl.setBluetooth(!deviceCtrl.btEnabled) } },
            { kind: "ACCIÓN", label: "Auto-test (selftest)", sub: "Verificar subsistemas del HUD", icon: "check", accent: Theme.ok, run: function() { bridgeHost.runSelfTest() } },
            { kind: "ACCIÓN", label: "Recargar QML en caliente", sub: "Validación segura sin cerrar", icon: "sync", accent: Theme.jadeGlow, run: function() { bridgeHost.reloadQml() } },
            { kind: "ACCIÓN", label: "Bloquear sesión", sub: "loginctl lock-session", icon: "lock", accent: Theme.warn, run: function() { appLauncher.systemAction("lock") } }
        ]

        // Mission modes
        var ms = deviceCtrl.missions || []
        for (var i = 0; i < ms.length; i++) {
            (function(m) {
                items.push({
                    kind: "MISIÓN",
                    label: "Modo " + m.name,
                    sub: m.subtitle || "Configuración de entorno",
                    icon: "focus",
                    accent: Theme.calmAccent(m.accent || "#64B496"),
                    run: function() { deviceCtrl.activateMission(m.id) }
                })
            })(ms[i])
        }

        // Favorite apps
        var favs = appLauncher.apps || []
        for (var f = 0; f < favs.length; f++) {
            (function(a) {
                items.push({
                    kind: "FAV",
                    label: a.name,
                    sub: a.subtitle || a.category || "Favorita",
                    sysicon: a.icon || "application-x-executable",
                    accent: Theme.warn,
                    search: fold((a.name || "") + " " + (a.subtitle || "") + " " + (a.category || "")),
                    run: function() { appLauncher.launchApp(a.id) }
                })
            })(favs[f])
        }

        // Full .desktop apps
        var sysApps = appLauncher.systemApps || []
        for (var s = 0; s < sysApps.length; s++) {
            (function(a) {
                items.push({
                    kind: "APP",
                    label: a.name,
                    sub: a.category + (a.subtitle ? " · " + a.subtitle : ""),
                    sysicon: a.icon || "application-x-executable",
                    accent: Theme.jadeSoft,
                    search: a.search || fold(a.name + " " + a.category),
                    run: function() { appLauncher.launchDesktopApp(a.desktopId) }
                })
            })(sysApps[s])
        }
        return items
    }

    function rebuildResults() {
        var qRaw = (searchInput.text || "").trim()
        var q = fold(qRaw)
        var terms = q ? q.split(/\s+/) : []
        var all = buildBaseItems()
        var out = []
        for (var i = 0; i < all.length; i++) {
            var it = all[i]
            var blob = it.search || fold(it.kind + " " + it.label + " " + (it.sub || ""))
            var match = true
            for (var t = 0; t < terms.length; t++) {
                if (blob.indexOf(terms[t]) === -1) { match = false; break }
            }
            if (match) out.push(it)
            if (out.length >= 24) break
        }
        if (qRaw.length > 0) {
            out.push({
                kind: "AGY",
                label: "Enviar orden a AGY: «" + qRaw + "»",
                sub: "Despacha en AG-02 · 02-B Consola",
                icon: "send",
                accent: Theme.ok,
                run: function() {
                    root.navigate(1, 1)
                    agyBridge.sendPrompt(qRaw)
                }
            })
        }
        results = out
        selectedIndex = 0
        if (resultList.count > 0) resultList.positionViewAtIndex(0, ListView.Beginning)
    }

    function runCurrent() {
        if (!results || selectedIndex < 0 || selectedIndex >= results.length) return
        var item = results[selectedIndex]
        close()
        if (item && item.run) item.run()
    }

    Rectangle {
        anchors.fill: parent
        color: "#B80B0C0C"
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        width: Math.min(720, root.width - 80)
        height: Math.min(520, root.height - 120)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 76
        color: Theme.deepBg
        border.width: 1
        border.color: Theme.jadeGlow

        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 3; color: Theme.jadeGlow }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 8

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                HudIcon { name: "search"; width: 15; height: 15; color: Theme.jadeGlow }
                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    color: Theme.textBright
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    selectionColor: Theme.jade
                    selectedTextColor: Theme.textBright
                    onTextChanged: root.rebuildResults()
                    Keys.onEscapePressed: root.close()
                    Keys.onReturnPressed: root.runCurrent()
                    Keys.onEnterPressed: root.runCurrent()
                    Keys.onDownPressed: {
                        if (root.results.length > 0) {
                            root.selectedIndex = Math.min(root.results.length - 1, root.selectedIndex + 1)
                            resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
                        }
                    }
                    Keys.onUpPressed: {
                        if (root.results.length > 0) {
                            root.selectedIndex = Math.max(0, root.selectedIndex - 1)
                            resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
                        }
                    }
                    Text {
                        anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                        visible: !searchInput.text
                        text: "Buscar app, módulo, misión, acción KDE o escribir orden para AGY..."
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                    }
                }
                Text { text: "CTRL+K · ESC"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderStrong }

            ListView {
                id: resultList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 3
                model: root.results
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: rowRect
                    required property int index
                    required property var modelData
                    readonly property bool isSel: index === root.selectedIndex
                    width: resultList.width
                    height: 44
                    color: isSel ? Theme.surfaceAlt : (rm.containsMouse ? Theme.panelBg : "transparent")
                    border.width: isSel ? 1 : 0
                    border.color: modelData.accent || Theme.jadeGlow

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                        Image {
                            visible: Boolean(rowRect.modelData.sysicon)
                            Layout.preferredWidth: 24; Layout.preferredHeight: 24
                            sourceSize: Qt.size(24, 24); fillMode: Image.PreserveAspectFit; asynchronous: true
                            source: rowRect.modelData.sysicon ? ("image://sysicon/" + encodeURIComponent(rowRect.modelData.sysicon)) : ""
                        }
                        HudIcon {
                            visible: !rowRect.modelData.sysicon
                            name: rowRect.modelData.icon || "ai"
                            width: 15; height: 15
                            color: rowRect.modelData.accent || Theme.jadeGlow
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 0
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: rowRect.modelData.label; color: Theme.textBright; font.family: Theme.fontDisplay; font.pixelSize: 12; font.weight: rowRect.isSel ? Font.Bold : Font.Medium }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: rowRect.modelData.sub || ""; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                        }
                        Rectangle {
                            color: Theme.voidBg; border.width: 1; border.color: rowRect.modelData.accent || Theme.borderStrong
                            implicitWidth: kindTxt.implicitWidth + 10; implicitHeight: 18
                            Text { id: kindTxt; anchors.centerIn: parent; text: rowRect.modelData.kind; color: rowRect.modelData.accent || Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 8; font.weight: Font.Bold }
                        }
                    }

                    MouseArea {
                        id: rm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = rowRect.index
                        onClicked: { root.selectedIndex = rowRect.index; root.runCurrent() }
                    }
                }
            }
        }
    }
}
