import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// VZ-05 VOZ: Enlace de voz offline Xisqua (Vosk wake + Whisper ES + Piper neural).
FocusStage {
    id: root
    property int activeModule: 0

    function stateColor() {
        if (voiceCtrl.state === "awake") return Theme.warn
        if (voiceCtrl.state === "processing") return Theme.jadeSoft
        if (voiceCtrl.state === "listening") return Theme.jadeGlow
        if (voiceCtrl.state === "speaking") return Theme.sageMuted
        if (voiceCtrl.state === "loading") return Theme.jadeGlow
        if (voiceCtrl.state === "error") return Theme.err
        return Theme.textDim
    }

    function stateLabel() {
        if (voiceCtrl.state === "awake") return "ESCUCHANDO ORDEN"
        if (voiceCtrl.state === "processing") return "TRANSCRIBIENDO..."
        if (voiceCtrl.state === "listening") return "EN GUARDIA («HOLA " + voiceCtrl.assistantName.toUpperCase() + "»)"
        if (voiceCtrl.state === "speaking") return "RESPONDIENDO"
        if (voiceCtrl.state === "loading") return "CARGANDO MODELO..."
        if (voiceCtrl.state === "error") return "ERROR DE VOZ"
        return "DESACTIVADA (0% CPU)"
    }

    currentIndex: root.activeModule
    onModuleChanged: (idx) => { root.activeModule = idx }
    modules: [
        { code: "05-A", title: "Enlace de Voz",   icon: "voice",    metric: voiceCtrl.running ? "ON" : "OFF", accent: root.stateColor(), comp: compLive, tip: "05-A Enlace de Voz: retícula en vivo, nivel de micrófono, activación manual y prueba de comandos." },
        { code: "05-B", title: "Personalización", icon: "settings", metric: voiceCtrl.assistantName.toUpperCase(), accent: Theme.sageMuted, comp: compConfig, tip: "05-B Personalización: nombre, pronunciación, frases wake, sensibilidad VAD y voz neural Piper." }
    ]

    Component {
        id: compLive
        HudPanel {
            code: "05-A"
            title: "Asistente de Voz · " + voiceCtrl.assistantName + " (" + voiceCtrl.pronunciation + ")"
            subtitle: voiceCtrl.modelReady ? "Vosk wake + Whisper ES + Piper neural" : "Modelo no encontrado"
            tip: "05-A Enlace de Voz: escucha ligera local que ejecuta acciones PC al instante y delega consultas complejas a AGY."
            accent: root.stateColor(); pad: 16

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 34; visible: mediaCtrl.micMuted
                color: Theme.warnWell; border.width: 1; border.color: Theme.warn
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                    HudIcon { name: "mic-off"; width: 15; height: 15; color: Theme.warn }
                    Text { Layout.fillWidth: true; text: "MICRÓFONO SILENCIADO — ACTÍVALO PARA USAR «HOLA " + voiceCtrl.assistantName.toUpperCase() + "»."; color: Theme.warnBright; font.family: Theme.fontMono; font.pixelSize: 10 }
                    ActionButton { iconName: "mic"; text: "Activar"; tip: "Desmutear micrófono del sistema (PipeWire)."; accent: Theme.warn; active: true; invertedActive: true; implicitHeight: 24; fontSize: 9; onClicked: mediaCtrl.toggleMicMute() }
                }
            }

            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 22

                Item {
                    Layout.preferredWidth: 230; Layout.preferredHeight: 230; Layout.alignment: Qt.AlignVCenter
                    Canvas {
                        id: reticle; anchors.fill: parent
                        readonly property color col: root.stateColor()
                        onColChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d"); ctx.reset()
                            var cx = width / 2; var cy = height / 2; var r = 92
                            ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.strokeStyle = Theme.borderStrong; ctx.lineWidth = 1.2; ctx.stroke()
                            ctx.beginPath(); ctx.setLineDash([3, 7]); ctx.arc(cx, cy, r + 10, 0, Math.PI * 2); ctx.strokeStyle = col; ctx.globalAlpha = 0.4; ctx.lineWidth = 1; ctx.stroke(); ctx.setLineDash([]); ctx.globalAlpha = 1.0
                            ctx.strokeStyle = col; ctx.lineWidth = 1.8
                            ctx.beginPath()
                            ctx.moveTo(cx - r - 14, cy); ctx.lineTo(cx - r + 14, cy)
                            ctx.moveTo(cx + r - 14, cy); ctx.lineTo(cx + r + 14, cy)
                            ctx.moveTo(cx, cy - r - 14); ctx.lineTo(cx, cy - r + 14)
                            ctx.moveTo(cx, cy + r - 14); ctx.lineTo(cx, cy + r + 14)
                            ctx.stroke()
                            ctx.beginPath()
                            for (var i = 0; i < 6; i++) {
                                var ang = (Math.PI / 3) * i - Math.PI / 2
                                var hx = cx + 66 * Math.cos(ang); var hy = cy + 66 * Math.sin(ang)
                                if (i === 0) ctx.moveTo(hx, hy); else ctx.lineTo(hx, hy)
                            }
                            ctx.closePath()
                            ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, 0.12); ctx.fill()
                            ctx.lineWidth = 1.6; ctx.strokeStyle = col; ctx.stroke()
                            ctx.strokeStyle = Theme.text; ctx.globalAlpha = 0.55; ctx.lineWidth = 1.2
                            var b = 18
                            ctx.beginPath()
                            ctx.moveTo(4, b); ctx.lineTo(4, 4); ctx.lineTo(b, 4)
                            ctx.moveTo(width - b, 4); ctx.lineTo(width - 4, 4); ctx.lineTo(width - 4, b)
                            ctx.moveTo(width - 4, height - b); ctx.lineTo(width - 4, height - 4); ctx.lineTo(width - b, height - 4)
                            ctx.moveTo(b, height - 4); ctx.lineTo(4, height - 4); ctx.lineTo(4, height - b)
                            ctx.stroke()
                        }
                        Component.onCompleted: requestPaint()
                    }
                    Column {
                        anchors.centerIn: parent; spacing: 6
                        HudIcon { anchors.horizontalCenter: parent.horizontalCenter; name: "voice"; width: 22; height: 22; color: root.stateColor() }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: voiceCtrl.assistantName.toUpperCase(); color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 16; font.weight: Font.Bold; font.letterSpacing: 2.0 }
                    }
                    MouseArea { id: orbMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: voiceCtrl.triggerNow() }
                    HudTip { visible: orbMouse.containsMouse; text: "Haz clic en la retícula para hablar una orden directamente sin decir «Hola " + voiceCtrl.assistantName + "»." }
                }

                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 12
                    Text { text: root.stateLabel(); color: root.stateColor(); font.family: Theme.fontDisplay; font.pixelSize: 20; font.weight: Font.Bold; font.letterSpacing: 1.5 }
                    Text { Layout.fillWidth: true; elide: Text.ElideRight; text: voiceCtrl.livePartial ? ("OIGO: «" + voiceCtrl.livePartial + "»") : voiceCtrl.statusDetail; color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 12 }

                    Rectangle {
                        Layout.fillWidth: true; height: 12; color: Theme.voidBg; border.width: 1; border.color: Theme.border
                        Rectangle {
                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 1
                            width: Math.max(0, (parent.width - 2) * Math.max(0, Math.min(1, voiceCtrl.audioLevel / 3000)))
                            color: voiceCtrl.audioLevel >= voiceCtrl.vadThreshold ? Theme.okBright : Theme.jadeGlow
                            Behavior on width { NumberAnimation { duration: 100 } }
                        }
                        Rectangle { x: parent.width * Math.max(0, Math.min(1, voiceCtrl.vadThreshold / 3000)); width: 2; height: parent.height + 6; y: -3; color: Theme.warn }
                        HoverHandler { id: vuHover }
                        HudTip { visible: vuHover.hovered; text: "Energía actual del micrófono (RMS=" + voiceCtrl.audioLevel + "). La marca ámbar indica el umbral VAD (" + voiceCtrl.vadThreshold + ")." }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ActionButton {
                            iconName: voiceCtrl.running ? "stop" : "mic"
                            text: voiceCtrl.running ? "DETENER ESCUCHA" : "ACTIVAR «HOLA " + voiceCtrl.assistantName.toUpperCase() + "»"
                            tip: voiceCtrl.running ? "Detener el worker de voz (pasa a 0% CPU / 0 MB RAM)." : "Iniciar escucha continua en segundo plano para la frase wake."
                            accent: voiceCtrl.running ? Theme.err : Theme.ok; active: voiceCtrl.running
                            implicitHeight: 36; fontSize: 10
                            onClicked: voiceCtrl.toggleListening()
                        }
                        ActionButton { iconName: "voice"; text: "Hablar"; tip: "Activar escucha de comando ahora mismo (salta wake-word e interrumpe TTS)."; accent: Theme.warn; implicitHeight: 36; fontSize: 10; onClicked: voiceCtrl.triggerNow() }
                        ActionButton { iconName: "vol-mute"; text: "Callar"; tip: "Detener inmediatamente la lectura en voz alta (barge-in manual)."; accent: Theme.err; implicitHeight: 36; fontSize: 10; onClicked: voiceCtrl.stopSpeaking() }
                        ActionButton { iconName: "music"; text: "Alerta"; tip: "Reproducir el tono de activación sintetizado."; accent: Theme.jadeGlow; implicitHeight: 36; fontSize: 10; onClicked: voiceCtrl.testChime() }
                        ActionButton { iconName: "vol"; text: "Probar voz"; tip: "Reproducir un saludo con la voz neural Piper seleccionada."; accent: Theme.sageMuted; implicitHeight: 36; fontSize: 10; onClicked: voiceCtrl.testSpeech() }
                    }

                    RowLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10
                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true; color: Theme.voidBg; border.width: 1; border.color: Theme.border
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 12; spacing: 4
                                Text { text: "ÚLTIMA ORDEN"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9; font.letterSpacing: 1.1 }
                                Text { Layout.fillWidth: true; Layout.fillHeight: true; wrapMode: Text.Wrap; text: voiceCtrl.lastHeard || "Aún sin órdenes registradas."; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 13 }
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true; color: Theme.voidBg; border.width: 1; border.color: Theme.border
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 12; spacing: 4
                                Text { text: "RESPUESTA"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9; font.letterSpacing: 1.1 }
                                Text { Layout.fillWidth: true; Layout.fillHeight: true; wrapMode: Text.Wrap; text: voiceCtrl.lastReply || "—"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 13 }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: "Rápidas: «reproduce la música» · «pausa» · «abre Strawberry» · «cierra Strawberry» · «abre calculadora» · «brillo al 70» · «modo enfoque»"
                        color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 9
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 40; color: Theme.voidBg; border.width: 1; border.color: simInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                            TextInput {
                                id: simInput; anchors.fill: parent; anchors.margins: 10
                                color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12
                                verticalAlignment: TextInput.AlignVCenter; clip: true
                                Keys.onReturnPressed: { if (simInput.text.trim()) { voiceCtrl.simulateCommand(simInput.text); simInput.text = "" } }
                                Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !simInput.text && !simInput.activeFocus; text: "> Simular orden de voz (ej. «reproduce la música»)..."; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 11 }
                            }
                        }
                        ActionButton {
                            iconName: "send"; text: "Probar"
                            tip: "Enviar el texto escrito por el mismo enrutador que las órdenes de voz."
                            accent: Theme.jadeGlow; active: true; invertedActive: true
                            implicitWidth: 96; implicitHeight: 40; fontSize: 10
                            onClicked: { if (simInput.text.trim()) { voiceCtrl.simulateCommand(simInput.text); simInput.text = "" } }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: compConfig
        HudPanel {
            code: "05-B"; title: "Personalización de Voz"; subtitle: "config/voice.json · Piper TTS neural offline"
            tip: "05-B Personalización: ajusta la identidad, detección wake y síntesis de voz de tu asistente."
            accent: Theme.sageMuted; pad: 20

            GridLayout {
                Layout.fillWidth: true; Layout.maximumWidth: 920
                columns: 2; rowSpacing: 14; columnSpacing: 20

                Text { text: "NOMBRE IA"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.3 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36; color: Theme.voidBg; border.width: 1; border.color: nameInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextInput { id: nameInput; anchors.fill: parent; anchors.margins: 9; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12; verticalAlignment: TextInput.AlignVCenter; clip: true; text: voiceCtrl.assistantName }
                    HoverHandler { id: nh }
                    HudTip { visible: nh.hovered; text: "Nombre visible del asistente en la interfaz y en las instrucciones enviadas a AGY." }
                }

                Text { text: "PRONUNCIACIÓN"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.3 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 36; color: Theme.voidBg; border.width: 1; border.color: pronInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextInput { id: pronInput; anchors.fill: parent; anchors.margins: 9; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12; verticalAlignment: TextInput.AlignVCenter; clip: true; text: voiceCtrl.pronunciation }
                    HoverHandler { id: prh }
                    HudTip { visible: prh.hovered; text: "Cómo se escribe fonéticamente el nombre para que el sintetizador lo pronuncie bien (ej. Shiscua)." }
                }

                Text { text: "FRASES WAKE"; Layout.alignment: Qt.AlignTop; Layout.topMargin: 8; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.3 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 126; color: Theme.voidBg; border.width: 1; border.color: phrasesInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextEdit { id: phrasesInput; anchors.fill: parent; anchors.margins: 10; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: 11; wrapMode: TextEdit.Wrap; clip: true; text: voiceCtrl.wakePhrasesText }
                    HoverHandler { id: fh }
                    HudTip { visible: fh.hovered; text: "Variantes separadas por coma reconocidas por Vosk en modo gramática para despertar al asistente." }
                }

                Text { text: "SENSIBILIDAD VAD"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.3 }
                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    Slider {
                        id: vadSlider; from: 100; to: 1500; stepSize: 20
                        value: voiceCtrl.vadThreshold; Layout.fillWidth: true
                        onMoved: voiceCtrl.setVadThreshold(Math.round(value))
                        background: Rectangle {
                            x: vadSlider.leftPadding; y: vadSlider.topPadding + vadSlider.availableHeight / 2 - height / 2
                            width: vadSlider.availableWidth; height: 4; color: Theme.borderStrong
                            Rectangle { width: vadSlider.visualPosition * parent.width; height: parent.height; color: Theme.warn }
                        }
                        handle: Rectangle {
                            x: vadSlider.leftPadding + vadSlider.visualPosition * (vadSlider.availableWidth - width)
                            y: vadSlider.topPadding + vadSlider.availableHeight / 2 - height / 2
                            width: 10; height: 18; color: Theme.textBright; border.color: Theme.warn; border.width: 1
                        }
                        HoverHandler { id: vh }
                        HudTip { visible: vh.hovered; text: "Umbral mínimo de volumen (RMS) para detectar voz. Más bajo = más sensible; más alto = ignora ruido de fondo." }
                    }
                    Text { Layout.preferredWidth: 46; text: voiceCtrl.vadThreshold; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12; font.weight: Font.Bold }
                }

                Text { text: "VOZ NEURAL"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.3 }
                Flow {
                    Layout.fillWidth: true; spacing: 8
                    Repeater {
                        model: voiceCtrl.availableVoices
                        delegate: ActionButton {
                            required property var modelData
                            iconName: "vol"; text: modelData.label
                            tip: "Usar la voz neural offline «" + modelData.label + "» y escuchar una prueba."
                            accent: Theme.jadeGlow; active: voiceCtrl.speakVoice === modelData.id
                            invertedActive: voiceCtrl.speakVoice === modelData.id
                            implicitWidth: 140; implicitHeight: 36; fontSize: 11
                            onClicked: { voiceCtrl.setSpeakVoice(modelData.id); voiceCtrl.testSpeech() }
                        }
                    }
                }

                Text { text: "CIUDAD CLIMA"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.3 }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 34; color: Theme.voidBg; border.width: 1; border.color: cityInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                        TextInput {
                            id: cityInput; anchors.fill: parent; anchors.margins: 8; color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 12; verticalAlignment: TextInput.AlignVCenter; clip: true; text: voiceCtrl.defaultCity
                            Keys.onReturnPressed: voiceCtrl.setDefaultCity(cityInput.text)
                            Text { anchors.fill: parent; visible: !cityInput.text && !cityInput.activeFocus; verticalAlignment: Text.AlignVCenter; text: "ej. Cúcuta, Bucaramanga, Bogotá..."; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 11 }
                        }
                    }
                    ActionButton { text: "Fijar"; tip: "Guardar ciudad por defecto para consultas locales de clima sin gastar cuota AGY."; accent: Theme.jadeGlow; implicitWidth: 74; implicitHeight: 34; fontSize: 10; onClicked: voiceCtrl.setDefaultCity(cityInput.text) }
                }

                Text { text: "TTL WHISPER / SEGUIMIENTO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.3 }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text { text: "RAM " + voiceCtrl.whisperKeepAliveSec + "s"; color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 74 }
                    Repeater {
                        model: [{ label: "0s", v: 0 }, { label: "60s", v: 60 }, { label: "180s", v: 180 }, { label: "300s", v: 300 }]
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label; tip: "Mantener Whisper cargado en RAM durante " + modelData.label + " tras cada orden."
                            active: voiceCtrl.whisperKeepAliveSec === modelData.v; accent: Theme.jadeGlow
                            implicitWidth: 52; implicitHeight: 28; fontSize: 9
                            onClicked: voiceCtrl.setWhisperKeepAliveSec(modelData.v)
                        }
                    }
                    Item { Layout.preferredWidth: 10 }
                    Text { text: "SEG. " + voiceCtrl.followUpSec + "s"; color: Theme.warn; font.family: Theme.fontMono; font.pixelSize: 11; Layout.preferredWidth: 68 }
                    Repeater {
                        model: [{ label: "0s", v: 0 }, { label: "6s", v: 6 }, { label: "10s", v: 10 }]
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label; tip: "Ventana de seguimiento sin repetir «Hola " + voiceCtrl.assistantName + "» tras una respuesta."
                            active: voiceCtrl.followUpSec === modelData.v; accent: Theme.warn
                            implicitWidth: 44; implicitHeight: 28; fontSize: 9
                            onClicked: voiceCtrl.setFollowUpSec(modelData.v)
                        }
                    }
                }

                Text { text: "ALMACENAMIENTO"; color: Theme.textMuted; font.family: Theme.fontDisplay; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.3 }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: "Total: " + (voiceCtrl.storageStats.totalMb || 0) + " MB  ·  Whisper: " + (voiceCtrl.storageStats.whisperMb || 0) + " MB  ·  Caché TTS: " + (voiceCtrl.storageStats.ttsCacheMb || 0) + " MB (" + (voiceCtrl.storageStats.ttsCacheFiles || 0) + ")"
                        color: Theme.textSoft; font.family: Theme.fontMono; font.pixelSize: 10
                    }
                    ActionButton {
                        iconName: "trash"; text: "Limpiar TTS"
                        tip: "Eliminar audios sintetizados en caché (~/.local/share/agy-bridge-hud/tts_cache)."
                        accent: Theme.warn; implicitHeight: 28; fontSize: 9
                        onClicked: voiceCtrl.clearTtsCacheAction()
                    }
                    ActionButton {
                        iconName: "trash"; text: "Whisper inactivos (" + (voiceCtrl.storageStats.unusedWhisperCount || 0) + ")"
                        tip: "Borrar modelos Whisper descargados que no están en uso (conserva el modelo activo)."
                        danger: (voiceCtrl.storageStats.unusedWhisperCount || 0) > 0
                        muted: (voiceCtrl.storageStats.unusedWhisperCount || 0) === 0
                        implicitHeight: 28; fontSize: 9
                        onClicked: voiceCtrl.clearUnusedWhisperModelsAction()
                    }
                    ActionButton {
                        iconName: "sync"; iconOnly: true; tip: "Recalcular espacio en disco."
                        implicitWidth: 28; implicitHeight: 28
                        onClicked: voiceCtrl.refreshStorageStats()
                    }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true; spacing: 10
                ActionButton {
                    iconName: "music"; text: voiceCtrl.chimeEnabled ? "ALERTA: ON" : "ALERTA: OFF"
                    tip: "Activar o silenciar los sonidos cortos de activación, confirmación y cancelación."
                    accent: voiceCtrl.chimeEnabled ? Theme.ok : Theme.textDim; active: voiceCtrl.chimeEnabled
                    implicitHeight: 36; fontSize: 10
                    onClicked: voiceCtrl.setChimeEnabled(!voiceCtrl.chimeEnabled)
                }
                ActionButton {
                    iconName: "vol"; text: voiceCtrl.speakReplies ? "RESPUESTA VOZ: ON" : "RESPUESTA VOZ: OFF"
                    tip: "Leer en voz alta las confirmaciones locales y las respuestas finales de AGY."
                    accent: voiceCtrl.speakReplies ? Theme.jadeGlow : Theme.textDim; active: voiceCtrl.speakReplies
                    implicitHeight: 36; fontSize: 10
                    onClicked: voiceCtrl.setSpeakReplies(!voiceCtrl.speakReplies)
                }
                ActionButton {
                    iconName: "mic"; text: voiceCtrl.bargeInEnabled ? "BARGE-IN: ON" : "BARGE-IN: OFF"
                    tip: "Permitir interrumpir a " + voiceCtrl.assistantName + " al hablar fuerte mientras responde (recomendado con audífonos)."
                    accent: voiceCtrl.bargeInEnabled ? Theme.warn : Theme.textDim; active: voiceCtrl.bargeInEnabled
                    implicitHeight: 36; fontSize: 10
                    onClicked: voiceCtrl.setBargeInEnabled(!voiceCtrl.bargeInEnabled)
                }
                Item { Layout.fillWidth: true }
                ActionButton {
                    iconName: "check"; text: "Guardar cambios"
                    tip: "Guardar nombre, pronunciación, ciudad y frases wake en config/voice.json."
                    accent: Theme.jadeGlow; active: true; invertedActive: true
                    implicitWidth: 164; implicitHeight: 36; fontSize: 11
                    onClicked: { voiceCtrl.setDefaultCity(cityInput.text); voiceCtrl.saveVoiceSettings(nameInput.text, pronInput.text, phrasesInput.text) }
                }
            }
        }
    }
}
