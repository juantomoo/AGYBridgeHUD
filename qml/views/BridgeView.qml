import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// CR-01 PUENTE: Telemetría del equipo + lanzador dividido (Favoritas / Todas).
ColumnLayout {
    id: root
    spacing: 10
    property int activeModule: 0
    property string selectedCategory: "Todas"
    property string appQuery: ""
    property var filteredApps: []

    signal openAgyModuleRequested(int modIdx)
    signal openConsoleRequested()

    function refreshFilteredApps() {
        filteredApps = appLauncher.filterSystemApps(selectedCategory, appQuery)
    }

    Component.onCompleted: refreshFilteredApps()

    Connections {
        target: appLauncher
        function onSystemAppsChanged() { root.refreshFilteredApps() }
        function onAppsChanged() { root.refreshFilteredApps() }
    }

    // Proactive alert strip (only visible when triggered)
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 28
        visible: deviceCtrl.alerts.length > 0
        radius: 0
        color: Theme.warnWell
        border.width: 1
        border.color: Theme.warn

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8
            HudIcon { name: "warn"; width: 14; height: 14; color: Theme.warn }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: {
                    var msgs = []
                    for (var i = 0; i < deviceCtrl.alerts.length; i++) msgs.push(deviceCtrl.alerts[i].text)
                    return msgs.join("  ·  ")
                }
                color: Theme.warnBright
                font.family: Theme.fontMono
                font.pixelSize: 10
            }
        }
        HoverHandler { id: alertHover }
        HudTip { visible: alertHover.hovered; text: "Alertas proactivas del equipo (disco ≥ 90%, CPU ≥ 82 °C o batería ≤ 20%)." }
    }

    // Centralized dynamic FocusStage: ONLY the active module is instantiated.
    FocusStage {
        id: stage
        Layout.fillWidth: true
        Layout.fillHeight: true
        currentIndex: root.activeModule
        onModuleChanged: (idx) => { root.activeModule = idx }
        modules: [
            { code: "01-A", title: "Telemetría", icon: "cpu",       metric: Math.round(sysMon.cpuPercent) + "%", accent: Theme.jadeGlow, comp: compTelemetry, tip: "01-A Telemetría: diales principales de CPU, RAM, disco y batería/AC con históricos y temperaturas hwmon." },
            { code: "01-B", title: "Favoritas",  icon: "star-fill", metric: String(appLauncher.favoriteCount), accent: Theme.warn, comp: compFavorites, tip: "01-B Favoritas: accesos rápidos fijados en config/apps.json con íconos del sistema." },
            { code: "01-C", title: "Todas",      icon: "apps",      metric: String(appLauncher.systemAppsCount), accent: Theme.jadeSoft, comp: compAllApps, tip: "01-C Todas: catálogo completo de aplicaciones instaladas con categorías, búsqueda rápida y fijado con ★." },
            { code: "01-D", title: "Misiones",   icon: "focus",     metric: String(deviceCtrl.missions.length), accent: Theme.ok, comp: compMissions, tip: "01-D Misiones: editor visual de config/missions.json y automatizaciones locales (ECO batería baja, autostart KDE)." },
            { code: "01-E", title: "KDE",        icon: "camera",    metric: "D" + kdeCtrl.desktopCurrent + "/" + kdeCtrl.desktopCount, accent: Theme.sageMuted, comp: compKde, tip: "01-E KDE: Spectacle (captura → Consola AGY), escritorios virtuales KWin Wayland y KDE Connect." }
        ]
    }

    // ---------- 01-A: Showcase Telemetry Module ----------
    Component {
        id: compTelemetry
        HudPanel {
            code: "01-A"
            title: "Telemetría del Equipo"
            subtitle: sysMon.hostname + " · " + sysMon.uptimeText + " · LOAD " + sysMon.loadAvg
            tip: "01-A Telemetría del Equipo: estado instantáneo del hardware, energía e históricos de uso."
            accent: Theme.jadeGlow
            pad: 16

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 240
                    value: sysMon.cpuPercent
                    label: "CPU"
                    subText: sysMon.cpuTemp > 0 ? Math.round(sysMon.cpuTemp) + "°C · " + sysMon.cpuCount + "T" : sysMon.cpuCount + " hilos"
                    tip: "Uso global de procesador (" + sysMon.cpuCount + " hilos lógicos) y temperatura k10temp."
                    accent: Theme.jadeGlow
                }
                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 240
                    value: sysMon.ramPercent
                    label: "MEMORIA"
                    subText: sysMon.ramUsedGb.toFixed(1) + " / " + Math.round(sysMon.ramTotalGb) + " GB"
                    tip: "Memoria RAM física ocupada respecto al total instalado."
                    accent: Theme.jadeSoft
                }
                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 240
                    value: sysMon.diskPercent
                    label: "DISCO"
                    subText: Math.round(sysMon.diskUsedGb) + " / " + Math.round(sysMon.diskTotalGb) + " GB"
                    tip: "Espacio usado en la partición raíz (/). Se emite alerta al llegar al 90%."
                    accent: Theme.sageMuted
                }
                ArcGauge {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 240
                    value: sysMon.batteryPercent >= 0 ? sysMon.batteryPercent : 100
                    valueText: sysMon.batteryPercent >= 0 ? Math.round(sysMon.batteryPercent) + "%" : "AC"
                    label: sysMon.batteryPlugged ? "CARGANDO" : "BATERÍA"
                    subText: sysMon.gpuTemp > 0 ? "GPU " + Math.round(sysMon.gpuTemp) + "°C" : ""
                    tip: "Nivel de batería y conexión eléctrica del equipo (y temperatura GPU amdgpu)."
                    accent: Theme.ok
                    invertWarning: true
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 118
                spacing: 10

                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    values: sysMon.cpuHistory
                    label: "CPU %"
                    rightText: Math.round(sysMon.cpuPercent) + "%"
                    tip: "Curva reciente de carga de CPU en porcentaje."
                    lineColor: Theme.jadeGlow
                }
                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    values: sysMon.ramHistory
                    label: "RAM %"
                    rightText: sysMon.ramUsedGb.toFixed(1) + "G"
                    tip: "Curva reciente de consumo de memoria RAM."
                    lineColor: Theme.jadeSoft
                }
                Sparkline {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    values: sysMon.netHistory
                    autoScale: true
                    label: "RED K/S"
                    rightText: "↓" + sysMon.netDownKbps.toFixed(0) + " ↑" + sysMon.netUpKbps.toFixed(0)
                    tip: "Tráfico de red en vivo (descarga ↓ y subida ↑ en KB/s)."
                    lineColor: Theme.ok
                }
                Rectangle {
                    Layout.preferredWidth: 204
                    Layout.fillHeight: true
                    color: Theme.voidBg
                    border.width: 1
                    border.color: Theme.border
                    HoverHandler { id: thermHover }
                    HudTip { visible: thermHover.hovered; text: "Lecturas térmicas hwmon actuales para CPU, GPU y almacenamiento NVMe." }
                    GridLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 12
                        Text { text: "CPU TMP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                        Text { text: sysMon.cpuTemp > 0 ? sysMon.cpuTemp.toFixed(1) + " °C" : "N/D"; color: sysMon.cpuTemp >= 82 ? Theme.err : (sysMon.cpuTemp >= 70 ? Theme.warn : Theme.jadeGlow); font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        Text { text: "GPU TMP"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                        Text { text: sysMon.gpuTemp > 0 ? sysMon.gpuTemp.toFixed(1) + " °C" : "N/D"; color: sysMon.gpuTemp >= 80 ? Theme.err : Theme.jadeSoft; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        Text { text: "NVME"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 }
                        Text { text: sysMon.nvmeTemp > 0 ? sysMon.nvmeTemp.toFixed(1) + " °C" : "N/D"; color: sysMon.nvmeTemp >= 70 ? Theme.warn : Theme.ok; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                    }
                }
            }
        }
    }

    // ---------- 01-B: Favorites Launcher (Real System Icons) ----------
    Component {
        id: compFavorites
        HudPanel {
            code: "01-B"
            title: "Aplicaciones Favoritas"
            subtitle: appLauncher.favoriteCount + " fijadas · config/apps.json"
            tip: "01-B Favoritas: lanzador de tus aplicaciones frecuentes con íconos reales de GothZen."
            accent: Theme.warn
            pad: 14

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: favGrid.implicitHeight
                clip: true

                GridLayout {
                    id: favGrid
                    width: parent.width
                    columns: 4
                    rowSpacing: 10
                    columnSpacing: 10

                    Repeater {
                        model: appLauncher.apps
                        delegate: Rectangle {
                            required property var modelData
                            readonly property color appCol: Theme.calmAccent(modelData.accent)
                            Layout.fillWidth: true
                            implicitHeight: 74
                            radius: 0
                            opacity: modelData.available ? 1.0 : 0.38
                            color: favMouse.pressed
                                   ? Qt.rgba(appCol.r, appCol.g, appCol.b, 0.20)
                                   : (favMouse.containsMouse ? Theme.surfaceAlt : Theme.voidBg)
                            border.width: 1
                            border.color: favMouse.containsMouse ? appCol : Theme.border

                            Behavior on color { ColorAnimation { duration: 100 } }
                            Behavior on border.color { ColorAnimation { duration: 100 } }

                            Rectangle {
                                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 3
                                color: favMouse.containsMouse ? appCol : Theme.borderStrong
                            }

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 12
                                Image {
                                    Layout.preferredWidth: 40; Layout.preferredHeight: 40
                                    sourceSize: Qt.size(40, 40)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    source: "image://sysicon/" + encodeURIComponent(modelData.icon || "application-x-executable")
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name; color: Theme.textBright; font.family: Theme.fontDisplay; font.pixelSize: 13; font.weight: Font.DemiBold }
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.subtitle; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                                    Text { text: modelData.category; color: appCol; font.family: Theme.fontMono; font.pixelSize: 8; font.letterSpacing: 1.0 }
                                }
                            }

                            MouseArea {
                                id: favMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: modelData.available ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: if (modelData.available) appLauncher.launchApp(modelData.id)
                            }

                            HudTip {
                                visible: favMouse.containsMouse
                                text: modelData.available
                                      ? ("Abrir " + modelData.name + (modelData.subtitle ? " — " + modelData.subtitle : "") + " (proceso independiente via systemd-run).")
                                      : (modelData.name + " no está disponible en este equipo.")
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: "Usa «01-C Todas» para buscar y fijar nuevas apps con ★"
                    color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9
                }
                Item { Layout.fillWidth: true }
                ActionButton {
                    iconName: "apps"
                    text: "Explorar todas (" + appLauncher.systemAppsCount + ")"
                    tip: "Ir al catálogo completo de aplicaciones instaladas (01-C Todas)."
                    accent: Theme.jadeGlow
                    implicitHeight: 28; fontSize: 10
                    onClicked: root.activeModule = 2
                }
                ActionButton {
                    iconName: "edit"
                    text: "Editar JSON"
                    tip: "Abrir config/apps.json en el editor para personalizar favoritas manualmente."
                    implicitHeight: 28; fontSize: 10
                    onClicked: appLauncher.systemAction("edit_apps")
                }
                ActionButton {
                    iconName: "sync"
                    iconOnly: true
                    tip: "Recargar favoritas y reescanear aplicaciones del sistema."
                    implicitWidth: 32; implicitHeight: 28
                    onClicked: {
                        appLauncher.reload()
                        appLauncher.refreshSystemApps()
                    }
                }
            }
        }
    }

    // ---------- 01-C: Full Categorized System Launcher ----------
    Component {
        id: compAllApps
        HudPanel {
            code: "01-C"
            title: "Todas las Aplicaciones"
            subtitle: root.filteredApps.length + " de " + appLauncher.systemAppsCount + " instaladas"
            tip: "01-C Todas: reemplazo del lanzador del sistema con búsqueda instantánea, categorías y botón ★ para fijar en Favoritas."
            accent: Theme.jadeSoft
            pad: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    color: Theme.voidBg
                    border.width: 1
                    border.color: searchBox.activeFocus ? Theme.jadeGlow : Theme.borderStrong

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                        HudIcon { name: "search"; width: 15; height: 15; color: searchBox.activeFocus ? Theme.jadeGlow : Theme.textMuted }
                        TextInput {
                            id: searchBox
                            Layout.fillWidth: true
                            color: Theme.textBright; font.family: Theme.fontDisplay; font.pixelSize: 13
                            verticalAlignment: TextInput.AlignVCenter; clip: true
                            text: root.appQuery
                            onTextChanged: { root.appQuery = text; root.refreshFilteredApps() }
                            Keys.onReturnPressed: {
                                if (root.filteredApps.length > 0) {
                                    appLauncher.launchDesktopApp(root.filteredApps[0].desktopId)
                                }
                            }
                            Text {
                                anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                visible: !searchBox.text && !searchBox.activeFocus
                                text: "Buscar aplicación, categoría o comando (Enter abre la primera)..."
                                color: Theme.textDim; font.family: Theme.fontBody; font.pixelSize: 12
                            }
                        }
                        ActionButton {
                            visible: searchBox.text.length > 0
                            iconName: "close"
                            iconOnly: true
                            iconSize: 11
                            tip: "Limpiar búsqueda."
                            implicitWidth: 24; implicitHeight: 24
                            onClicked: searchBox.text = ""
                        }
                    }
                }

                ActionButton {
                    iconName: "sync"
                    text: "Reescanear"
                    tip: "Volver a leer todos los archivos .desktop instalados en el sistema."
                    implicitHeight: 36; fontSize: 10
                    onClicked: {
                        appLauncher.refreshSystemApps()
                        root.refreshFilteredApps()
                    }
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                contentWidth: catRow.implicitWidth
                contentHeight: 30
                clip: true

                Row {
                    id: catRow
                    spacing: 5
                    Repeater {
                        model: appLauncher.systemCategories
                        delegate: ActionButton {
                            required property string modelData
                            text: modelData
                            tip: "Filtrar aplicaciones por categoría: " + modelData + "."
                            accent: Theme.jadeGlow
                            active: root.selectedCategory === modelData
                            invertedActive: root.selectedCategory === modelData
                            implicitHeight: 26; fontSize: 9
                            onClicked: { root.selectedCategory = modelData; root.refreshFilteredApps() }
                        }
                    }
                }
            }

            GridView {
                id: allGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.max(220, Math.floor(width / Math.max(3, Math.floor(width / 250))))
                cellHeight: 62
                model: root.filteredApps
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Item {
                    required property var modelData
                    width: allGrid.cellWidth
                    height: allGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        color: itemMouse.containsMouse ? Theme.surfaceAlt : Theme.voidBg
                        border.width: 1
                        border.color: itemMouse.containsMouse ? Theme.jadeGlow : Theme.border

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: appLauncher.launchDesktopApp(modelData.desktopId)
                        }

                        HudTip {
                            visible: itemMouse.containsMouse && !starMouse.containsMouse
                            text: "Abrir " + modelData.name + " (" + modelData.category + ")" + (modelData.comment ? " — " + modelData.comment : "")
                        }

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 6; spacing: 10

                            Image {
                                Layout.preferredWidth: 34; Layout.preferredHeight: 34
                                sourceSize: Qt.size(34, 34)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true; smooth: true
                                source: "image://sysicon/" + encodeURIComponent(modelData.icon || "application-x-executable")
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name; color: Theme.textBright; font.family: Theme.fontDisplay; font.pixelSize: 12; font.weight: Font.DemiBold }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.subtitle ? (modelData.category + " · " + modelData.subtitle) : modelData.category; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                            }

                            Rectangle {
                                z: 5; width: 26; height: 26
                                color: starMouse.containsMouse ? Theme.surface : "transparent"
                                border.width: starMouse.containsMouse ? 1 : 0
                                border.color: Theme.warn
                                HudIcon {
                                    anchors.centerIn: parent
                                    name: modelData.isFavorite ? "star-fill" : "star"
                                    width: 14; height: 14
                                    color: modelData.isFavorite ? Theme.warn : Theme.textDim
                                }
                                MouseArea {
                                    id: starMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: appLauncher.toggleFavorite(modelData.desktopId)
                                }
                                HudTip {
                                    visible: starMouse.containsMouse
                                    text: modelData.isFavorite ? "Quitar «" + modelData.name + "» de Favoritas." : "Fijar «" + modelData.name + "» en Favoritas (01-B)."
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------- 01-D: Visual Mission Modes Editor & Automations ----------
    Component {
        id: compMissions
        HudPanel {
            id: mPanel
            code: "01-D"
            title: "Modos de Misión & Automatizaciones"
            subtitle: "config/missions.json · " + deviceCtrl.missions.length + " modos"
            tip: "01-D Misiones: crea, edita o elimina modos de entorno y configura reglas automáticas locales."
            accent: Theme.ok
            pad: 14

            property string editId: ""
            property string editPower: "balanced"
            property bool editPause: false
            property bool editMuteMic: false
            property bool editMuteSpk: false

            function loadMission(m) {
                if (!m) {
                    editId = ""; mName.text = ""; mSub.text = ""; mAccent.text = "#64B496"
                    editPower = "balanced"; mBright.text = "75"; mVol.text = ""
                    editPause = false; editMuteMic = false; editMuteSpk = false; mApps.text = ""
                    return
                }
                editId = m.id || ""
                mName.text = m.name || ""
                mSub.text = m.subtitle || ""
                mAccent.text = m.accent || "#64B496"
                editPower = m.powerProfile || "balanced"
                mBright.text = (m.brightness !== undefined) ? String(m.brightness) : ""
                mVol.text = (m.volume !== undefined) ? String(m.volume) : ""
                editPause = Boolean(m.pauseMedia)
                editMuteMic = Boolean(m.muteMic)
                editMuteSpk = Boolean(m.muteSpeaker)
                mApps.text = (m.launchApps || []).join(", ")
            }

            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 14

                // Left list + automations
                ColumnLayout {
                    Layout.preferredWidth: 300; Layout.fillHeight: true; spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "MODOS GUARDADOS"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 1.2 }
                        Item { Layout.fillWidth: true }
                        ActionButton { iconName: "plus"; text: "Nuevo"; tip: "Limpiar el formulario para crear un nuevo modo."; accent: Theme.ok; implicitHeight: 24; fontSize: 9; onClicked: mPanel.loadMission(null) }
                    }
                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                        model: deviceCtrl.missions
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isSel: mPanel.editId === modelData.id
                            readonly property color mCol: Theme.calmAccent(modelData.accent || "#64B496")
                            width: ListView.view.width; height: 50
                            color: isSel ? Theme.surfaceAlt : Theme.voidBg
                            border.width: 1; border.color: isSel ? mCol : Theme.border
                            Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 3; color: mCol }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name + (deviceCtrl.activeMission === modelData.id ? "  ●" : ""); color: Theme.textBright; font.family: Theme.fontDisplay; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: (modelData.subtitle || modelData.id) + (modelData.powerProfile ? " · " + modelData.powerProfile : ""); color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                                }
                                ActionButton { iconName: "play"; iconOnly: true; iconSize: 12; tip: "Activar modo «" + modelData.name + "» ahora."; accent: mCol; implicitWidth: 26; implicitHeight: 26; onClicked: deviceCtrl.activateMission(modelData.id) }
                            }
                            MouseArea { anchors.fill: parent; anchors.rightMargin: 36; cursorShape: Qt.PointingHandCursor; onClicked: mPanel.loadMission(modelData) }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderStrong }
                    Text { text: "AUTOMATIZACIONES"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 1.2 }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        ActionButton {
                            Layout.fillWidth: true; iconName: "eco"
                            text: deviceCtrl.lowBatteryAutoEco ? "AUTO-ECO ≤" + deviceCtrl.lowBatteryThreshold + "%: ON" : "AUTO-ECO: OFF"
                            tip: "Cambiar automáticamente a perfil ECO cuando la batería baje del umbral sin cargador."
                            accent: deviceCtrl.lowBatteryAutoEco ? Theme.ok : Theme.textDim
                            active: deviceCtrl.lowBatteryAutoEco
                            implicitHeight: 30; fontSize: 9
                            onClicked: deviceCtrl.setLowBatteryAutomation(!deviceCtrl.lowBatteryAutoEco, deviceCtrl.lowBatteryThreshold)
                        }
                        ActionButton {
                            text: "-5"; tip: "Bajar umbral de batería."; implicitWidth: 32; implicitHeight: 30; fontSize: 9
                            onClicked: deviceCtrl.setLowBatteryAutomation(deviceCtrl.lowBatteryAutoEco, deviceCtrl.lowBatteryThreshold - 5)
                        }
                        ActionButton {
                            text: "+5"; tip: "Subir umbral de batería."; implicitWidth: 32; implicitHeight: 30; fontSize: 9
                            onClicked: deviceCtrl.setLowBatteryAutomation(deviceCtrl.lowBatteryAutoEco, deviceCtrl.lowBatteryThreshold + 5)
                        }
                    }
                    ActionButton {
                        Layout.fillWidth: true; iconName: "power"
                        text: deviceCtrl.autostartEnabled ? "AUTOSTART SESIÓN KDE: ON" : "AUTOSTART SESIÓN KDE: OFF"
                        tip: "Crear o quitar ~/.config/autostart/agy-bridge-hud.desktop para iniciar el HUD al entrar a Plasma."
                        accent: deviceCtrl.autostartEnabled ? Theme.jadeGlow : Theme.textDim
                        active: deviceCtrl.autostartEnabled
                        implicitHeight: 30; fontSize: 9
                        onClicked: deviceCtrl.setAutostartEnabled(!deviceCtrl.autostartEnabled)
                    }
                }

                Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Theme.border }

                // Right mission editor form
                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10
                    Text { text: mPanel.editId ? ("EDITANDO: " + mPanel.editId.toUpperCase()) : "NUEVO MODO DE MISIÓN"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 11; font.weight: Font.Bold }
                    GridLayout {
                        Layout.fillWidth: true; columns: 2; rowSpacing: 10; columnSpacing: 14
                        Text { text: "NOMBRE"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 10; font.letterSpacing: 1.0 }
                        Rectangle { Layout.fillWidth: true; implicitHeight: 32; color: Theme.voidBg; border.width: 1; border.color: mName.activeFocus ? Theme.jadeGlow : Theme.borderStrong; TextInput { id: mName; anchors.fill: parent; anchors.margins: 8; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: TextInput.AlignVCenter; clip: true } }

                        Text { text: "SUBTÍTULO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 10; font.letterSpacing: 1.0 }
                        Rectangle { Layout.fillWidth: true; implicitHeight: 32; color: Theme.voidBg; border.width: 1; border.color: mSub.activeFocus ? Theme.jadeGlow : Theme.borderStrong; TextInput { id: mSub; anchors.fill: parent; anchors.margins: 8; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: TextInput.AlignVCenter; clip: true } }

                        Text { text: "ENERGÍA"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 10; font.letterSpacing: 1.0 }
                        RowLayout {
                            spacing: 6
                            Repeater {
                                model: ["power-saver", "balanced", "performance"]
                                delegate: ActionButton {
                                    required property string modelData
                                    text: modelData === "power-saver" ? "ECO" : (modelData === "balanced" ? "BAL" : "MAX")
                                    tip: "Perfil PowerDevil al activar este modo."
                                    accent: modelData === "power-saver" ? Theme.ok : (modelData === "balanced" ? Theme.jadeGlow : Theme.warn)
                                    active: mPanel.editPower === modelData; invertedActive: mPanel.editPower === modelData
                                    implicitWidth: 68; implicitHeight: 30; fontSize: 10
                                    onClicked: mPanel.editPower = modelData
                                }
                            }
                            Rectangle { Layout.preferredWidth: 84; implicitHeight: 30; color: Theme.voidBg; border.width: 1; border.color: mAccent.activeFocus ? Theme.jadeGlow : Theme.borderStrong; TextInput { id: mAccent; anchors.fill: parent; anchors.margins: 6; text: "#64B496"; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 10; verticalAlignment: TextInput.AlignVCenter; clip: true } }
                        }

                        Text { text: "BRILLO / VOL"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 10; font.letterSpacing: 1.0 }
                        RowLayout {
                            spacing: 8
                            Rectangle { Layout.preferredWidth: 90; implicitHeight: 32; color: Theme.voidBg; border.width: 1; border.color: mBright.activeFocus ? Theme.jadeGlow : Theme.borderStrong; TextInput { id: mBright; anchors.fill: parent; anchors.margins: 8; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: TextInput.AlignVCenter; Text { anchors.fill: parent; visible: !mBright.text; verticalAlignment: Text.AlignVCenter; text: "10-100"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 } } }
                            Text { text: "% brillo"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                            Rectangle { Layout.preferredWidth: 90; implicitHeight: 32; color: Theme.voidBg; border.width: 1; border.color: mVol.activeFocus ? Theme.jadeGlow : Theme.borderStrong; TextInput { id: mVol; anchors.fill: parent; anchors.margins: 8; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: TextInput.AlignVCenter; Text { anchors.fill: parent; visible: !mVol.text; verticalAlignment: Text.AlignVCenter; text: "0-100"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 } } }
                            Text { text: "% vol (opcional)"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9 }
                        }

                        Text { text: "AUDIO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 10; font.letterSpacing: 1.0 }
                        RowLayout {
                            spacing: 6
                            ActionButton { text: mPanel.editPause ? "PAUSAR: SÍ" : "PAUSAR: NO"; tip: "Pausar reproducción multimedia al activar la misión."; active: mPanel.editPause; accent: Theme.warn; implicitHeight: 30; fontSize: 9; onClicked: mPanel.editPause = !mPanel.editPause }
                            ActionButton { text: mPanel.editMuteMic ? "MIC MUTE: SÍ" : "MIC MUTE: NO"; tip: "Silenciar micrófono al activar la misión."; active: mPanel.editMuteMic; accent: Theme.warn; implicitHeight: 30; fontSize: 9; onClicked: mPanel.editMuteMic = !mPanel.editMuteMic }
                            ActionButton { text: mPanel.editMuteSpk ? "AUDIO MUTE: SÍ" : "AUDIO MUTE: NO"; tip: "Silenciar altavoces al activar la misión."; active: mPanel.editMuteSpk; accent: Theme.err; implicitHeight: 30; fontSize: 9; onClicked: mPanel.editMuteSpk = !mPanel.editMuteSpk }
                        }

                        Text { text: "APPS (IDs CSV)"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 10; font.letterSpacing: 1.0 }
                        Rectangle { Layout.fillWidth: true; implicitHeight: 32; color: Theme.voidBg; border.width: 1; border.color: mApps.activeFocus ? Theme.jadeGlow : Theme.borderStrong; TextInput { id: mApps; anchors.fill: parent; anchors.margins: 8; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 11; verticalAlignment: TextInput.AlignVCenter; clip: true; Text { anchors.fill: parent; visible: !mApps.text; verticalAlignment: Text.AlignVCenter; text: "ej. vscode, obsidian"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10 } } }
                    }

                    Item { Layout.fillHeight: true }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ActionButton {
                            visible: mPanel.editId !== ""
                            iconName: "trash"; text: "Eliminar"
                            tip: "Eliminar definitivamente este modo de config/missions.json."
                            danger: true; implicitHeight: 34; fontSize: 10
                            onClicked: { if (deviceCtrl.deleteMission(mPanel.editId)) mPanel.loadMission(null) }
                        }
                        Item { Layout.fillWidth: true }
                        ActionButton {
                            iconName: "check"; text: "Guardar misión"
                            tip: "Guardar los cambios en config/missions.json."
                            accent: Theme.jadeGlow; active: true; invertedActive: true
                            implicitWidth: 150; implicitHeight: 34; fontSize: 10
                            onClicked: {
                                var ok = deviceCtrl.saveMission({
                                    id: mPanel.editId,
                                    name: mName.text,
                                    subtitle: mSub.text,
                                    accent: mAccent.text,
                                    powerProfile: mPanel.editPower,
                                    brightness: mBright.text,
                                    volume: mVol.text,
                                    pauseMedia: mPanel.editPause,
                                    muteMic: mPanel.editMuteMic,
                                    muteSpeaker: mPanel.editMuteSpk,
                                    launchApps: mApps.text
                                })
                                if (ok && !mPanel.editId) mPanel.loadMission(null)
                            }
                        }
                    }
                }
            }
            Component.onCompleted: { if (deviceCtrl.missions.length > 0) loadMission(deviceCtrl.missions[0]) }
        }
    }

    // ---------- 01-E: Native KDE Plasma Integration ----------
    Component {
        id: compKde
        HudPanel {
            code: "01-E"
            title: "Integración KDE Plasma (Wayland)"
            subtitle: "Spectacle · KWin · KDE Connect"
            tip: "01-E KDE: capturas directas hacia Consola AGY, control de escritorios KWin y dispositivos KDE Connect."
            accent: Theme.sageMuted
            pad: 16

            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 18

                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10
                    Text { text: "SPECTACLE · CAPTURA & ANÁLISIS IA"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                    GridLayout {
                        Layout.fillWidth: true; columns: 2; rowSpacing: 8; columnSpacing: 8
                        ActionButton { Layout.fillWidth: true; implicitHeight: 46; iconName: "camera"; text: "Región → Consola AGY"; tip: "Capturar un área, copiarla al portapapeles y enviarla a AG-02 · 02-B Consola para análisis."; accent: Theme.warn; active: !kdeCtrl.captureBusy; onClicked: kdeCtrl.captureScreenshot("region", true) }
                        ActionButton { Layout.fillWidth: true; implicitHeight: 46; iconName: "camera"; text: "Ventana → Consola AGY"; tip: "Capturar la ventana activa y enviarla directamente a AGY."; accent: Theme.jadeGlow; active: !kdeCtrl.captureBusy; onClicked: kdeCtrl.captureScreenshot("active", true) }
                        ActionButton { Layout.fillWidth: true; implicitHeight: 40; iconName: "clipboard"; text: "Región → Portapapeles"; tip: "Copiar un recorte de pantalla al portapapeles sin abrir ventanas."; accent: Theme.sageMuted; onClicked: kdeCtrl.captureScreenshot("region", false) }
                        ActionButton { Layout.fillWidth: true; implicitHeight: 40; iconName: "send"; text: "Reenviar última captura"; tip: "Enviar la captura más reciente guardada a 02-B Consola."; accent: Theme.ok; muted: !kdeCtrl.lastCapturePath; onClicked: kdeCtrl.sendLastCaptureToAgy() }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderStrong }
                    Text { text: "KWIN · ESCRITORIOS VIRTUALES"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Text { text: "ACTUAL: " + kdeCtrl.desktopCurrent + " / " + kdeCtrl.desktopCount; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                        Item { Layout.fillWidth: true }
                        ActionButton { iconName: "prev"; text: "Anterior"; tip: "Cambiar al escritorio virtual anterior."; implicitHeight: 34; onClicked: kdeCtrl.prevDesktop() }
                        ActionButton { iconName: "next"; text: "Siguiente"; tip: "Cambiar al escritorio virtual siguiente."; implicitHeight: 34; onClicked: kdeCtrl.nextDesktop() }
                        ActionButton { iconName: "win-max"; text: kdeCtrl.showingDesktop ? "Restaurar" : "Mostrar Escritorio"; tip: "Alternar minimizar/restaurar todas las ventanas (KWin showDesktop)."; active: kdeCtrl.showingDesktop; accent: Theme.warn; implicitHeight: 34; onClicked: kdeCtrl.toggleShowDesktop() }
                    }
                    Text {
                        visible: kdeCtrl.lastCapturePath !== ""
                        Layout.fillWidth: true; elide: Text.ElideLeft
                        text: "Última captura: " + kdeCtrl.lastCapturePath
                        color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9
                    }
                    Item { Layout.fillHeight: true }
                }

                Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: Theme.border }

                ColumnLayout {
                    Layout.preferredWidth: 380; Layout.fillHeight: true; spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "KDE CONNECT (" + kdeCtrl.kdeConnectDevices.length + ")"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.4 }
                        Item { Layout.fillWidth: true }
                        ActionButton { iconName: "sync"; text: "Refrescar"; tip: "Reescanear dispositivos KDE Connect y estado de KWin."; implicitHeight: 26; fontSize: 9; onClicked: kdeCtrl.refresh() }
                    }
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; color: Theme.voidBg; border.width: 1; border.color: Theme.border
                        Text {
                            anchors.centerIn: parent; visible: kdeCtrl.kdeConnectDevices.length === 0
                            width: parent.width - 28; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter
                            text: kdeCtrl.kdeConnectAvailable ? "Sin dispositivos emparejados en línea.\nConecta tu celular a la misma red con KDE Connect." : "kdeconnect-cli no está instalado."
                            color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10
                        }
                        ListView {
                            anchors.fill: parent; anchors.margins: 8; spacing: 6; clip: true
                            model: kdeCtrl.kdeConnectDevices
                            delegate: Rectangle {
                                required property var modelData
                                width: ListView.view.width; height: 54
                                color: Theme.panelBg; border.width: 1; border.color: Theme.borderStrong
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 10; spacing: 6
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 1
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name; color: Theme.textBright; font.family: Theme.fontDisplay; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.id; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8 }
                                    }
                                    ActionButton { text: "Ping"; tip: "Enviar notificación ping al dispositivo."; accent: Theme.jadeGlow; implicitHeight: 28; fontSize: 9; onClicked: kdeCtrl.pingDevice(modelData.id) }
                                    ActionButton { text: "Timbre"; tip: "Hacer sonar el teléfono para ubicarlo."; accent: Theme.warn; implicitHeight: 28; fontSize: 9; onClicked: kdeCtrl.ringDevice(modelData.id) }
                                    ActionButton { iconName: "clipboard"; iconOnly: true; tip: "Enviar portapapeles actual al dispositivo."; accent: Theme.ok; implicitWidth: 28; implicitHeight: 28; onClicked: kdeCtrl.sendClipboardToDevice(modelData.id) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------- Persistent Icon-Driven Device Control Strip ----------
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 42
        radius: 0
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.border

        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 0; anchors.rightMargin: 10; spacing: 7

            Rectangle {
                Layout.fillHeight: true; Layout.preferredWidth: 40; color: Theme.surface
                Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.borderStrong }
                HudIcon { anchors.centerIn: parent; name: "sliders"; width: 15; height: 15; color: Theme.jadeGlow }
                HoverHandler { id: ioHover }
                HudTip { visible: ioHover.hovered; text: "Controles rápidos del dispositivo: Wi-Fi, Bluetooth, brillo, energía y modos de misión." }
            }

            ActionButton {
                iconName: deviceCtrl.wifiEnabled ? "wifi" : "wifi-off"
                text: deviceCtrl.wifiEnabled ? deviceCtrl.wifiSsid : "OFF"
                tip: deviceCtrl.wifiEnabled ? "Wi-Fi conectado a «" + deviceCtrl.wifiSsid + "». Clic para desconectar radio." : "Wi-Fi desactivado. Clic para activar."
                accent: deviceCtrl.wifiEnabled ? Theme.jadeGlow : Theme.textDim
                active: deviceCtrl.wifiEnabled
                implicitWidth: Math.min(160, Math.max(92, deviceCtrl.wifiSsid.length * 7 + 44))
                implicitHeight: 28; fontSize: 9
                onClicked: deviceCtrl.setWifi(!deviceCtrl.wifiEnabled)
            }

            ActionButton {
                iconName: deviceCtrl.btEnabled ? "bt" : "bt-off"
                iconOnly: true; iconSize: 15
                tip: deviceCtrl.btEnabled ? "Bluetooth encendido. Clic para apagar." : "Bluetooth apagado. Clic para encender."
                accent: deviceCtrl.btEnabled ? Theme.jadeSoft : Theme.textDim
                active: deviceCtrl.btEnabled
                muted: !deviceCtrl.btAvailable
                implicitWidth: 32; implicitHeight: 28
                onClicked: deviceCtrl.setBluetooth(!deviceCtrl.btEnabled)
            }

            Rectangle { width: 1; height: 20; color: Theme.borderStrong }

            HudIcon { name: "sun"; width: 14; height: 14; color: Theme.warn }

            Slider {
                id: brSlider
                from: 10; to: 100; stepSize: 5
                value: deviceCtrl.brightnessPercent
                enabled: deviceCtrl.brightnessAvailable
                Layout.preferredWidth: 88
                onMoved: deviceCtrl.setBrightness(Math.round(value))
                background: Rectangle {
                    x: brSlider.leftPadding; y: brSlider.topPadding + brSlider.availableHeight / 2 - height / 2
                    width: brSlider.availableWidth; height: 3; radius: 0; color: Theme.borderStrong
                    Rectangle { width: brSlider.visualPosition * parent.width; height: parent.height; radius: 0; color: Theme.warn }
                }
                handle: Rectangle {
                    x: brSlider.leftPadding + brSlider.visualPosition * (brSlider.availableWidth - width)
                    y: brSlider.topPadding + brSlider.availableHeight / 2 - height / 2
                    width: 8; height: 14; radius: 0; color: Theme.textBright; border.color: Theme.warn; border.width: 1
                }
                HoverHandler { id: brHover }
                HudTip { visible: brHover.hovered; text: "Ajustar brillo de pantalla mediante PowerDevil (" + deviceCtrl.brightnessPercent + "%)." }
            }

            Text { Layout.preferredWidth: 30; text: deviceCtrl.brightnessPercent + "%"; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: 9 }

            Rectangle { width: 1; height: 20; color: Theme.borderStrong }

            Repeater {
                model: [
                    { id: "power-saver", icon: "eco", col: Theme.ok,       tip: "Perfil energía ECO (power-saver): menor consumo y temperatura." },
                    { id: "balanced",    icon: "bal", col: Theme.jadeGlow, tip: "Perfil energía Balanceado (balanced): equilibrio diario." },
                    { id: "performance", icon: "max", col: Theme.warn,     tip: "Perfil energía Máximo (performance): máxima potencia." }
                ]
                delegate: ActionButton {
                    required property var modelData
                    iconName: modelData.icon
                    iconOnly: true; iconSize: 14
                    tip: modelData.tip
                    accent: modelData.col
                    active: deviceCtrl.powerProfile === modelData.id
                    invertedActive: deviceCtrl.powerProfile === modelData.id
                    implicitWidth: 32; implicitHeight: 28
                    onClicked: deviceCtrl.setPowerProfile(modelData.id)
                }
            }

            Item { Layout.fillWidth: true }

            HudIcon { name: "focus"; width: 13; height: 13; color: Theme.textMuted }

            Repeater {
                model: deviceCtrl.missions
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.name
                    tip: "Modo de Misión «" + modelData.name + "»: ajusta brillo, energía y audio según config/missions.json."
                    accent: Theme.calmAccent(modelData.accent || "#64B496")
                    active: deviceCtrl.activeMission === modelData.id
                    invertedActive: deviceCtrl.activeMission === modelData.id
                    implicitWidth: 68; implicitHeight: 28; fontSize: 9
                    onClicked: deviceCtrl.activateMission(modelData.id)
                }
            }
        }
    }

    MediaBar {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 50
        Layout.minimumHeight: 50
    }
}
