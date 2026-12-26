import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

Rectangle {
    id: root
    color: Theme.panelBg
    border.width: 1
    border.color: Theme.border
    radius: 0
    implicitHeight: 50

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 0
        anchors.rightMargin: 10
        spacing: 10

        // Left graphic badge
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 40
            color: Theme.surface
            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: Theme.borderStrong
            }
            HudIcon {
                anchors.centerIn: parent
                name: "music"
                width: 16
                height: 16
                color: mediaCtrl.status === "Playing" ? Theme.jadeGlow : Theme.textMuted
            }
        }

        Rectangle {
            width: 6
            height: 6
            radius: 0
            color: mediaCtrl.status === "Playing" ? Theme.okBright : (mediaCtrl.hasPlayer ? Theme.warn : Theme.borderStrong)
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 140
            spacing: 1

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: mediaCtrl.title
                color: Theme.textBright
                font.family: Theme.fontBody
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: (mediaCtrl.activePlayer + " · " + mediaCtrl.artist).toUpperCase()
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 9
            }
        }

        // Icon-driven transport controls
        RowLayout {
            spacing: 4
            ActionButton {
                visible: mediaCtrl.players.length > 1
                iconName: "swap"
                iconOnly: true
                tip: "Cambiar reproductor multimedia activo (MPRIS)."
                accent: Theme.sageMuted
                implicitWidth: 30
                implicitHeight: 28
                onClicked: mediaCtrl.cyclePlayer()
            }
            ActionButton {
                iconName: "prev"
                iconOnly: true
                tip: "Pista anterior."
                implicitWidth: 32
                implicitHeight: 28
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.prevTrack()
            }
            ActionButton {
                iconName: mediaCtrl.status === "Playing" ? "pause" : "play"
                iconOnly: true
                tip: mediaCtrl.status === "Playing" ? "Pausar reproducción." : "Iniciar / reanudar reproducción."
                accent: mediaCtrl.status === "Playing" ? Theme.ok : Theme.jadeGlow
                active: mediaCtrl.status === "Playing"
                invertedActive: mediaCtrl.status === "Playing"
                implicitWidth: 40
                implicitHeight: 28
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.playPause()
            }
            ActionButton {
                iconName: "next"
                iconOnly: true
                tip: "Siguiente pista."
                implicitWidth: 32
                implicitHeight: 28
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.nextTrack()
            }
        }

        Rectangle { width: 1; height: 22; color: Theme.borderStrong }

        // Speaker icon + precision slider
        RowLayout {
            spacing: 7
            ActionButton {
                iconName: mediaCtrl.muted ? "vol-mute" : (mediaCtrl.volumePercent < 40 ? "vol-low" : "vol")
                iconOnly: true
                tip: mediaCtrl.muted ? "Activar audio del sistema." : "Silenciar audio del sistema."
                accent: mediaCtrl.muted ? Theme.err : Theme.jadeGlow
                danger: mediaCtrl.muted
                implicitWidth: 30
                implicitHeight: 28
                onClicked: mediaCtrl.toggleMute()
            }

            Slider {
                id: volSlider
                from: 0
                to: 100
                stepSize: 1
                value: mediaCtrl.volumePercent
                Layout.preferredWidth: 106
                onMoved: mediaCtrl.setVolume(Math.round(value))

                background: Rectangle {
                    x: volSlider.leftPadding
                    y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                    width: volSlider.availableWidth
                    height: 3
                    radius: 0
                    color: Theme.borderStrong
                    Rectangle {
                        width: volSlider.visualPosition * parent.width
                        height: parent.height
                        radius: 0
                        color: mediaCtrl.muted ? Theme.err : Theme.jadeGlow
                    }
                }
                handle: Rectangle {
                    x: volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width)
                    y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                    width: 8
                    height: 14
                    radius: 0
                    color: Theme.textBright
                    border.color: mediaCtrl.muted ? Theme.err : Theme.jadeGlow
                    border.width: 1
                }

                WheelHandler {
                    onWheel: (event) => {
                        mediaCtrl.adjustVolume(event.angleDelta.y > 0 ? 5 : -5)
                    }
                }
            }

            Text {
                Layout.preferredWidth: 34
                text: mediaCtrl.volumePercent + "%"
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 10
                horizontalAlignment: Text.AlignRight
            }
        }

        // Mic icon + compact level
        ActionButton {
            iconName: mediaCtrl.micMuted ? "mic-off" : "mic"
            text: mediaCtrl.micMuted ? "OFF" : mediaCtrl.micPercent + "%"
            tip: mediaCtrl.micMuted ? "Activar micrófono del sistema (PipeWire)." : "Silenciar micrófono del sistema (PipeWire)."
            accent: mediaCtrl.micMuted ? Theme.warn : Theme.jadeGlow
            active: !mediaCtrl.micMuted
            implicitWidth: 68
            implicitHeight: 28
            fontSize: 9
            onClicked: mediaCtrl.toggleMicMute()
        }
    }

    HoverHandler { id: mediaHover }
    HudTip {
        visible: mediaHover.hovered && !mediaCtrl.hasPlayer
        text: "Barra Multimedia MPRIS: sin reproductor activo. Abre Strawberry o VLC para controlar pistas."
    }
}
