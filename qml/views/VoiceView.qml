import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: root
    spacing: 12

    function stateColor() {
        if (voiceCtrl.state === "awake") return "#F59E0B"
        if (voiceCtrl.state === "processing") return "#38BDF8"
        if (voiceCtrl.state === "listening") return "#10B981"
        if (voiceCtrl.state === "speaking") return "#818CF8"
        if (voiceCtrl.state === "loading") return "#38BDF8"
        if (voiceCtrl.state === "error") return "#F43F5E"
        return "#64748B"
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
        Layout.preferredHeight: 36
        visible: mediaCtrl.micMuted
        radius: 6
        color: "#22180A"
        border.width: 1
        border.color: "#F59E0B"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10
            Text { text: "⚠"; color: "#FBBF24"; font.pixelSize: 13 }
            Text {
                Layout.fillWidth: true
                text: "Tu micrófono del sistema está silenciado (MUTED). Actívalo para usar «Hola " + voiceCtrl.assistantName + "»."
                color: "#FEF3C7"
                font.family: "JetBrains Mono"
                font.pixelSize: 10
            }
            ActionButton {
                text: "Activar micrófono"
                accent: "#F59E0B"
                active: true
                implicitWidth: 136
                implicitHeight: 24
                fontSize: 9
                onClicked: mediaCtrl.toggleMicMute()
            }
        }
    }

    // Row 1: Live Status & Quick Voice Controls
    HudPanel {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 170
        Layout.minimumHeight: 162
        title: "Asistente de Voz · " + voiceCtrl.assistantName + " (" + voiceCtrl.pronunciation + ")"
        subtitle: voiceCtrl.modelReady ? "Vosk wake + Whisper ES + Piper neural" : "Modelo no encontrado"
        accent: root.stateColor()

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 16

            // Status Orb
            Rectangle {
                Layout.preferredWidth: 108
                Layout.preferredHeight: 108
                Layout.alignment: Qt.AlignVCenter
                radius: 54
                color: Qt.rgba(Qt.color(root.stateColor()).r, Qt.color(root.stateColor()).g, Qt.color(root.stateColor()).b, 0.14)
                border.width: 2
                border.color: root.stateColor()

                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: voiceCtrl.state === "awake" ? "●" : (voiceCtrl.running ? "◎" : "○")
                        color: root.stateColor()
                        font.pixelSize: 22
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: voiceCtrl.assistantName.toUpperCase()
                        color: "#EAF4FF"
                        font.family: "Exo 2"
                        font.pixelSize: 11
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
                    font.family: "Exo 2"
                    font.pixelSize: 14
                    font.weight: Font.Bold
                    font.letterSpacing: 1.1
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: voiceCtrl.livePartial ? ("Oigo: «" + voiceCtrl.livePartial + "»") : voiceCtrl.statusDetail
                    color: "#CBE4F9"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 11
                }

                // Live audio energy bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 8
                    radius: 4
                    color: "#142437"
                    Rectangle {
                        height: parent.height
                        radius: 4
                        width: parent.width * Math.max(0, Math.min(1, voiceCtrl.audioLevel / 3000))
                        color: voiceCtrl.audioLevel >= voiceCtrl.vadThreshold ? "#10B981" : "#38BDF8"
                        Behavior on width { NumberAnimation { duration: 100 } }
                    }
                    // VAD threshold marker
                    Rectangle {
                        x: parent.width * Math.max(0, Math.min(1, voiceCtrl.vadThreshold / 3000))
                        width: 2
                        height: parent.height + 4
                        y: -2
                        color: "#F59E0B"
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ActionButton {
                        text: voiceCtrl.running ? "DETENER ESCUCHA" : "ACTIVAR «HOLA " + voiceCtrl.assistantName.toUpperCase() + "»"
                        accent: voiceCtrl.running ? "#F43F5E" : "#10B981"
                        active: voiceCtrl.running
                        implicitWidth: 210
                        implicitHeight: 32
                        fontSize: 10
                        onClicked: voiceCtrl.toggleListening()
                    }
                    ActionButton {
                        text: "Hablar ahora"
                        accent: "#F59E0B"
                        implicitWidth: 112
                        implicitHeight: 32
                        fontSize: 10
                        onClicked: voiceCtrl.triggerNow()
                    }
                    ActionButton {
                        text: "Probar alerta"
                        accent: "#22D3EE"
                        implicitWidth: 106
                        implicitHeight: 32
                        fontSize: 10
                        onClicked: voiceCtrl.testChime()
                    }
                    ActionButton {
                        text: "Probar voz"
                        accent: "#818CF8"
                        implicitWidth: 96
                        implicitHeight: 32
                        fontSize: 10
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
        spacing: 12

        // Left: Personalization
        HudPanel {
            Layout.fillWidth: true
            Layout.preferredWidth: 55
            Layout.fillHeight: true
            title: "Personalización"
            subtitle: "config/voice.json"
            accent: "#818CF8"

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 8
                columnSpacing: 10

                Text { text: "Nombre IA"; color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 30; radius: 5
                    color: "#09111B"; border.width: 1; border.color: nameInput.activeFocus ? "#22D3EE" : "#1E3550"
                    TextInput {
                        id: nameInput
                        anchors.fill: parent; anchors.margins: 8
                        color: "#EAF4FF"; font.family: "JetBrains Mono"; font.pixelSize: 11
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        text: voiceCtrl.assistantName
                    }
                }

                Text { text: "Pronunciación"; color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 30; radius: 5
                    color: "#09111B"; border.width: 1; border.color: pronInput.activeFocus ? "#22D3EE" : "#1E3550"
                    TextInput {
                        id: pronInput
                        anchors.fill: parent; anchors.margins: 8
                        color: "#EAF4FF"; font.family: "JetBrains Mono"; font.pixelSize: 11
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        text: voiceCtrl.pronunciation
                    }
                }

                Text {
                    text: "Frases Wake"
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 6
                    color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 10
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 68; radius: 5
                    color: "#09111B"; border.width: 1; border.color: phrasesInput.activeFocus ? "#22D3EE" : "#1E3550"
                    TextEdit {
                        id: phrasesInput
                        anchors.fill: parent; anchors.margins: 8
                        color: "#CBE4F9"; font.family: "JetBrains Mono"; font.pixelSize: 10
                        wrapMode: TextEdit.Wrap; clip: true
                        text: voiceCtrl.wakePhrasesText
                    }
                }

                Text { text: "Sensibilidad"; color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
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
                            width: vadSlider.availableWidth; height: 4; radius: 2; color: "#172A40"
                            Rectangle { width: vadSlider.visualPosition * parent.width; height: parent.height; radius: 2; color: "#F59E0B" }
                        }
                        handle: Rectangle {
                            x: vadSlider.leftPadding + vadSlider.visualPosition * (vadSlider.availableWidth - width)
                            y: vadSlider.topPadding + vadSlider.availableHeight / 2 - height / 2
                            width: 12; height: 12; radius: 6; color: "#EAF4FF"; border.color: "#F59E0B"; border.width: 2
                        }
                    }
                    Text { Layout.preferredWidth: 40; text: voiceCtrl.vadThreshold; color: "#CBE4F9"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                }
                Text { text: "Voz neural"; color: "#6E8EAD"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: voiceCtrl.availableVoices
                        delegate: ActionButton {
                            required property var modelData
                            text: modelData.label
                            accent: "#818CF8"
                            active: voiceCtrl.speakVoice === modelData.id
                            implicitWidth: 108
                            implicitHeight: 26
                            fontSize: 10
                            onClicked: {
                                voiceCtrl.setSpeakVoice(modelData.id)
                                voiceCtrl.testSpeech()
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ActionButton {
                    text: voiceCtrl.chimeEnabled ? "ALERTA SONORA: ON" : "ALERTA SONORA: OFF"
                    accent: voiceCtrl.chimeEnabled ? "#10B981" : "#64748B"
                    active: voiceCtrl.chimeEnabled
                    Layout.fillWidth: true
                    implicitHeight: 28
                    fontSize: 9
                    onClicked: voiceCtrl.setChimeEnabled(!voiceCtrl.chimeEnabled)
                }
                ActionButton {
                    text: voiceCtrl.speakReplies ? "RESPUESTA VOZ: ON" : "RESPUESTA VOZ: OFF"
                    accent: voiceCtrl.speakReplies ? "#818CF8" : "#64748B"
                    active: voiceCtrl.speakReplies
                    Layout.fillWidth: true
                    implicitHeight: 28
                    fontSize: 9
                    onClicked: voiceCtrl.setSpeakReplies(!voiceCtrl.speakReplies)
                }
                ActionButton {
                    text: "Guardar"
                    accent: "#22D3EE"
                    active: true
                    implicitWidth: 96
                    implicitHeight: 28
                    fontSize: 10
                    onClicked: voiceCtrl.saveVoiceSettings(nameInput.text, pronInput.text, phrasesInput.text)
                }
            }
        }

        // Right: Last activity & quick command simulator
        HudPanel {
            Layout.fillWidth: true
            Layout.preferredWidth: 45
            Layout.fillHeight: true
            title: "Actividad y Prueba Rápida"
            subtitle: "PC local (0 cuota) + AGY"
            accent: "#10B981"

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 6; color: "#09111B"; border.width: 1; border.color: "#15283E"
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 2
                    Text { text: "ÚLTIMA ORDEN"; color: "#5E7B98"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 1.0 }
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: voiceCtrl.lastHeard || "Aún sin órdenes registradas."
                        color: "#EAF4FF"; font.family: "JetBrains Mono"; font.pixelSize: 11
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 6; color: "#09111B"; border.width: 1; border.color: "#15283E"
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 2
                    Text { text: "RESPUESTA"; color: "#5E7B98"; font.family: "Exo 2"; font.pixelSize: 9; font.letterSpacing: 1.0 }
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: voiceCtrl.lastReply || "—"
                        color: "#10B981"; font.family: "JetBrains Mono"; font.pixelSize: 11
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Ejemplos instantáneos: «abre firefox», «pausa la música», «sube el volumen», «brillo al 70», «modo enfoque», «qué hora es», «cómo está el sistema». Cualquier otra orden se envía a AGY."
                color: "#6E8EAD"
                font.family: "Noto Sans"
                font.pixelSize: 10
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 34; radius: 6
                    color: "#09111B"; border.width: 1; border.color: simInput.activeFocus ? "#10B981" : "#1E3550"
                    TextInput {
                        id: simInput
                        anchors.fill: parent; anchors.margins: 9
                        color: "#EAF4FF"; font.family: "Noto Sans"; font.pixelSize: 11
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
                            text: "Simular orden de voz (Enter)..."
                            color: "#4F6B88"; font.family: "Noto Sans"; font.pixelSize: 11
                        }
                    }
                }
                ActionButton {
                    text: "Probar"
                    accent: "#10B981"
                    implicitWidth: 74
                    implicitHeight: 34
                    fontSize: 10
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
