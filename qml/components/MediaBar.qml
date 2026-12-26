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
    implicitHeight: 54

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 0
        anchors.rightMargin: 12
        spacing: 12

        // Left vertical label badge
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 38
            color: Theme.surface
            border.width: 0
            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: Theme.borderStrong
            }
            Text {
                anchors.centerIn: parent
                text: "AV"
                color: mediaCtrl.status === "Playing" ? Theme.jadeGlow : Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1.0
            }
        }

        // Status square indicator
        Rectangle {
            width: 7
            height: 7
            radius: 0
            color: mediaCtrl.status === "Playing" ? Theme.okBright : (mediaCtrl.hasPlayer ? Theme.warn : Theme.borderStrong)
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 160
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
                text: (mediaCtrl.activePlayer + "  ·  " + mediaCtrl.artist).toUpperCase()
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 9
            }
        }

        // Transport controls
        RowLayout {
            spacing: 4
            ActionButton {
                visible: mediaCtrl.players.length > 1
                text: "⇄"
                accent: Theme.sageMuted
                implicitWidth: 30
                implicitHeight: 28
                fontSize: 10
                onClicked: mediaCtrl.cyclePlayer()
            }
            ActionButton {
                text: "◀◀"
                implicitWidth: 38
                implicitHeight: 28
                fontSize: 10
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.prevTrack()
            }
            ActionButton {
                text: mediaCtrl.status === "Playing" ? "PAUSA" : "PLAY"
                accent: mediaCtrl.status === "Playing" ? Theme.ok : Theme.jadeGlow
                active: mediaCtrl.status === "Playing"
                invertedActive: mediaCtrl.status === "Playing"
                implicitWidth: 68
                implicitHeight: 28
                fontSize: 9
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.playPause()
            }
            ActionButton {
                text: "▶▶"
                implicitWidth: 38
                implicitHeight: 28
                fontSize: 10
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.nextTrack()
            }
        }

        Rectangle { width: 1; height: 24; color: Theme.borderStrong }

        // Speaker volume precision slider
        RowLayout {
            spacing: 8
            ActionButton {
                text: mediaCtrl.muted ? "MUTE" : "VOL"
                accent: mediaCtrl.muted ? Theme.err : Theme.jadeGlow
                danger: mediaCtrl.muted
                implicitWidth: 50
                implicitHeight: 26
                fontSize: 9
                onClicked: mediaCtrl.toggleMute()
            }

            Slider {
                id: volSlider
                from: 0
                to: 100
                stepSize: 1
                value: mediaCtrl.volumePercent
                Layout.preferredWidth: 112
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
                Layout.preferredWidth: 36
                text: mediaCtrl.volumePercent + "%"
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 10
                horizontalAlignment: Text.AlignRight
            }
        }

        // Mic quick mute
        ActionButton {
            text: mediaCtrl.micMuted ? "MIC OFF" : "MIC " + mediaCtrl.micPercent + "%"
            accent: mediaCtrl.micMuted ? Theme.warn : Theme.jadeGlow
            active: !mediaCtrl.micMuted
            implicitWidth: 76
            implicitHeight: 26
            fontSize: 9
            onClicked: mediaCtrl.toggleMicMute()
        }
    }
}
