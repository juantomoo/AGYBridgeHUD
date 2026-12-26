import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

ColumnLayout {
    id: root
    spacing: 10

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

    // Mic muted warning strip
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 34
        visible: mediaCtrl.micMuted
        radius: 0
        color: Theme.warnWell
        border.width: 1
        border.color: Theme.warn

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10
            Rectangle { width: 6; height: 6; color: Theme.warn }
            Text {
                Layout.fillWidth: true
                text: "MICRÓFONO SILENCIADO (MUTED) — ACTÍVALO PARA USAR «HOLA " + voiceCtrl.assistantName.toUpperCase() + "»."
                color: Theme.warnBright
                font.family: Theme.fontMono
                font.pixelSize: 9
            }
            ActionButton {
                text: "Activar micrófono"
                accent: Theme.warn
                active: true
                invertedActive: true
                implicitWidth: 132
                implicitHeight: 22
                fontSize: 8
                onClicked: mediaCtrl.toggleMicMute()
            }
        }
    }

    // Row 1: Silo/3BP Geometric Reticle & Voice Controls
    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 164
        Layout.minimumHeight: 156
        code: "06-A"
        title: "Asistente de Voz · " + voiceCtrl.assistantName + " (" + voiceCtrl.pronunciation + ")"
        subtitle: voiceCtrl.modelReady ? "Vosk wake + Whisper ES + Piper neural" : "Modelo no encontrado"
        accent: root.stateColor()
        pad: 12

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 16

            // Silo S3 targeting reticle + 3BP hex lock (static calm geometry)
            Item {
                Layout.preferredWidth: 112
                Layout.preferredHeight: 112
                Layout.alignment: Qt.AlignVCenter

                Canvas {
                    id: reticle
                    anchors.fill: parent
                    readonly property color col: root.stateColor()
                    onColChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        var cx = width / 2
                        var cy = height / 2
                        var r = 46

                        // Outer concentric hairline ring
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
                        ctx.strokeStyle = Theme.borderStrong
                        ctx.lineWidth = 1
                        ctx.stroke()

                        // Crosshair ticks
                        ctx.strokeStyle = col
                        ctx.lineWidth = 1.2
                        ctx.beginPath()
                        ctx.moveTo(cx - r - 6, cy); ctx.lineTo(cx - r + 8, cy)
                        ctx.moveTo(cx + r - 8, cy); ctx.lineTo(cx + r + 6, cy)
                        ctx.moveTo(cx, cy - r - 6); ctx.lineTo(cx, cy - r + 8)
                        ctx.moveTo(cx, cy + r - 8); ctx.lineTo(cx, cy + r + 6)
                        ctx.stroke()

                        // Inner hexagon lock (homage to 3BP brain scan reticle)
                        ctx.beginPath()
                        for (var i = 0; i < 6; i++) {
                            var ang = (Math.PI / 3) * i - Math.PI / 2
                            var hx = cx + 34 * Math.cos(ang)
                            var hy = cy + 34 * Math.sin(ang)
                            if (i === 0) ctx.moveTo(hx, hy)
                            else ctx.lineTo(hx, hy)
                        }
                        ctx.closePath()
                        ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, 0.10)
                        ctx.fill()
                        ctx.lineWidth = 1.3
                        ctx.strokeStyle = col
                        ctx.stroke()

                        // Silo diagonal corner brackets
                        ctx.strokeStyle = Theme.text
                        ctx.globalAlpha = 0.6
                        ctx.lineWidth = 1
                        var b = 10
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
                    anchors.centerIn: parent
                    spacing: 2
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 6; height: 6; radius: 0
                        color: root.stateColor()
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: voiceCtrl.assistantName.toUpperCase()
                        color: Theme.textBright
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 1.2
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: voiceCtrl.triggerNow()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 8

                Text {
                    text: root.stateLabel()
                    color: root.stateColor()
                    font.family: Theme.fontDisplay
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    font.letterSpacing: 1.4
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: voiceCtrl.livePartial ? ("OIGO: «" + voiceCtrl.livePartial + "»") : voiceCtrl.statusDetail
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                }

                // Precision linear audio energy bar + VAD marker
                Rectangle {
                    Layout.fillWidth: true
                    height: 8
                    radius: 0
                    color: Theme.voidBg
                    border.width: 1
                    border.color: Theme.border
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: 1
                        width: Math.max(0, (parent.width - 2) * Math.max(0, Math.min(1, voiceCtrl.audioLevel / 3000)))
                        color: voiceCtrl.audioLevel >= voiceCtrl.vadThreshold ? Theme.okBright : Theme.jadeGlow
                        Behavior on width { NumberAnimation { duration: 100 } }
                    }
                    Rectangle {
                        x: parent.width * Math.max(0, Math.min(1, voiceCtrl.vadThreshold / 3000))
                        width: 2
                        height: parent.height + 4
                        y: -2
                        color: Theme.warn
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    ActionButton {
                        text: voiceCtrl.running ? "DETENER ESCUCHA" : "ACTIVAR «HOLA " + voiceCtrl.assistantName.toUpperCase() + "»"
                        accent: voiceCtrl.running ? Theme.err : Theme.ok
                        active: voiceCtrl.running
                        implicitWidth: 204
                        implicitHeight: 30
                        fontSize: 9
                        onClicked: voiceCtrl.toggleListening()
                    }
                    ActionButton {
                        text: "Hablar ahora"
                        accent: Theme.warn
                        implicitWidth: 108
                        implicitHeight: 30
                        fontSize: 9
                        onClicked: voiceCtrl.triggerNow()
                    }
                    ActionButton {
                        text: "Probar alerta"
                        accent: Theme.jadeGlow
                        implicitWidth: 102
                        implicitHeight: 30
                        fontSize: 9
                        onClicked: voiceCtrl.testChime()
                    }
                    ActionButton {
                        text: "Probar voz"
                        accent: Theme.sageMuted
                        implicitWidth: 94
                        implicitHeight: 30
                        fontSize: 9
                        onClicked: voiceCtrl.testSpeech()
                    }
                }
            }
        }
    }

    // Row 2: Persona Config & Activity/Test
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        HudPanel {
            Layout.fillWidth: true
            Layout.preferredWidth: 56
            Layout.fillHeight: true
            code: "06-B"
            title: "Personalización"
            subtitle: "config/voice.json"
            accent: Theme.sageMuted
            pad: 12

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 8
                columnSpacing: 10

                Text { text: "NOMBRE IA"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 28; radius: 0
                    color: Theme.voidBg; border.width: 1; border.color: nameInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextInput {
                        id: nameInput
                        anchors.fill: parent; anchors.margins: 7
                        color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 10
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        text: voiceCtrl.assistantName
                    }
                }

                Text { text: "PRONUNCIACIÓN"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 28; radius: 0
                    color: Theme.voidBg; border.width: 1; border.color: pronInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextInput {
                        id: pronInput
                        anchors.fill: parent; anchors.margins: 7
                        color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 10
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        text: voiceCtrl.pronunciation
                    }
                }

                Text {
                    text: "FRASES WAKE"
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 6
                    color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 112; radius: 0
                    color: Theme.voidBg; border.width: 1; border.color: phrasesInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextEdit {
                        id: phrasesInput
                        anchors.fill: parent; anchors.margins: 7
                        color: Theme.text; font.family: Theme.fontMono; font.pixelSize: 9
                        wrapMode: TextEdit.Wrap; clip: true
                        text: voiceCtrl.wakePhrasesText
                    }
                }

                Text { text: "SENSIBILIDAD"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Slider {
                        id: vadSlider
                        from: 100; to: 1500; stepSize: 20
                        value: voiceCtrl.vadThreshold
                        Layout.fillWidth: true
                        onMoved: voiceCtrl.setVadThreshold(Math.round(value))
                        background: Rectangle {
                            x: vadSlider.leftPadding
                            y: vadSlider.topPadding + vadSlider.availableHeight / 2 - height / 2
                            width: vadSlider.availableWidth; height: 3; radius: 0; color: Theme.borderStrong
                            Rectangle { width: vadSlider.visualPosition * parent.width; height: parent.height; radius: 0; color: Theme.warn }
                        }
                        handle: Rectangle {
                            x: vadSlider.leftPadding + vadSlider.visualPosition * (vadSlider.availableWidth - width)
                            y: vadSlider.topPadding + vadSlider.availableHeight / 2 - height / 2
                            width: 8; height: 14; radius: 0; color: Theme.textBright; border.color: Theme.warn; border.width: 1
                        }
                    }
                    Text { Layout.preferredWidth: 36; text: voiceCtrl.vadThreshold; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: 9 }
                }

                Text { text: "VOZ NEURAL"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                Flow {
                    Layout.fillWidth: true
                    spacing: 5
                    Repeater {
                        model: voiceCtrl.availableVoices
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label
                            accent: Theme.jadeGlow
                            active: voiceCtrl.speakVoice === modelData.id
                            invertedActive: voiceCtrl.speakVoice === modelData.id
                            implicitWidth: 104
                            implicitHeight: 26
                            fontSize: 9
                            onClicked: {
                                voiceCtrl.setSpeakVoice(modelData.id)
                                voiceCtrl.testSpeech()
                            }
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    text: voiceCtrl.chimeEnabled ? "ALERTA: ON" : "ALERTA: OFF"
                    accent: voiceCtrl.chimeEnabled ? Theme.ok : Theme.textDim
                    active: voiceCtrl.chimeEnabled
                    Layout.fillWidth: true
                    implicitHeight: 28
                    fontSize: 9
                    onClicked: voiceCtrl.setChimeEnabled(!voiceCtrl.chimeEnabled)
                }
                ActionButton {
                    text: voiceCtrl.speakReplies ? "RESPUESTA VOZ: ON" : "RESPUESTA VOZ: OFF"
                    accent: voiceCtrl.speakReplies ? Theme.jadeGlow : Theme.textDim
                    active: voiceCtrl.speakReplies
                    Layout.fillWidth: true
                    implicitHeight: 28
                    fontSize: 9
                    onClicked: voiceCtrl.setSpeakReplies(!voiceCtrl.speakReplies)
                }
                ActionButton {
                    text: "Guardar"
                    accent: Theme.jadeGlow
                    active: true
                    invertedActive: true
                    implicitWidth: 88
                    implicitHeight: 28
                    fontSize: 9
                    onClicked: voiceCtrl.saveVoiceSettings(nameInput.text, pronInput.text, phrasesInput.text)
                }
            }
        }

        HudPanel {
            Layout.fillWidth: true
            Layout.preferredWidth: 44
            Layout.fillHeight: true
            code: "06-C"
            title: "Actividad y Prueba"
            subtitle: "PC LOCAL (0 CUOTA) + AGY"
            accent: Theme.jadeGlow
            pad: 12

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 0; color: Theme.voidBg; border.width: 1; border.color: Theme.border
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 2
                    Text { text: "ÚLTIMA ORDEN"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8; font.letterSpacing: 1.0 }
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: voiceCtrl.lastHeard || "Aún sin órdenes registradas."
                        color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 10
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 0; color: Theme.voidBg; border.width: 1; border.color: Theme.border
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 2
                    Text { text: "RESPUESTA"; color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 8; font.letterSpacing: 1.0 }
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: voiceCtrl.lastReply || "—"
                        color: Theme.jadeGlow; font.family: Theme.fontMono; font.pixelSize: 10
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Ejemplos instantáneos: «abre la calculadora», «abre Strawberry», «detener», «cierra Strawberry», «brillo al 70», «modo enfoque», «qué hora es». Cualquier otra consulta se envía a AGY y se lee al responder."
                color: Theme.textMuted
                font.family: Theme.fontBody
                font.pixelSize: 10
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 32; radius: 0
                    color: Theme.voidBg; border.width: 1; border.color: simInput.activeFocus ? Theme.jadeGlow : Theme.borderStrong
                    TextInput {
                        id: simInput
                        anchors.fill: parent; anchors.margins: 8
                        color: Theme.textBright; font.family: Theme.fontMono; font.pixelSize: 10
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        Keys.onReturnPressed: {
                            if (simInput.text.trim()) {
                                voiceCtrl.simulateCommand(simInput.text)
                                simInput.text = ""
                            }
                        }
                        Text {
                            anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                            visible: !simInput.text && !simInput.activeFocus
                            text: "> Simular orden de voz (Enter)..."
                            color: Theme.textDim; font.family: Theme.fontMono; font.pixelSize: 10
                        }
                    }
                }
                ActionButton {
                    text: "Probar"
                    accent: Theme.jadeGlow
                    active: true
                    invertedActive: true
                    implicitWidth: 72
                    implicitHeight: 32
                    fontSize: 9
                    onClicked: {
                        if (simInput.text.trim()) {
                            voiceCtrl.simulateCommand(simInput.text)
                            simInput.text = ""
                        }
                    }
                }
            }
        }
    }
}
