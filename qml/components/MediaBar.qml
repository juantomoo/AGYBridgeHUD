import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#09121E"
    border.width: 1
    border.color: "#1B314C"
    radius: 8
    implicitHeight: 62

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 14

        // Status dot & track metadata
        Rectangle {
            width: 8
            height: 8
            radius: 4
            color: mediaCtrl.status === "Playing" ? "#10B981" : (mediaCtrl.hasPlayer ? "#F59E0B" : "#475569")
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 160
            spacing: 1

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: mediaCtrl.title
                color: "#E8F3FF"
                font.family: "Noto Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: mediaCtrl.activePlayer + " · " + mediaCtrl.artist
                color: "#6E8EAD"
                font.family: "JetBrains Mono"
                font.pixelSize: 10
            }
        }

        // Transport controls
        RowLayout {
            spacing: 6
            ActionButton {
                visible: mediaCtrl.players.length > 1
                text: "⇄"
                accent: "#818CF8"
                implicitWidth: 32
                implicitHeight: 30
                fontSize: 11
                onClicked: mediaCtrl.cyclePlayer()
            }
            ActionButton {
                text: "◀◀"
                implicitWidth: 40
                implicitHeight: 30
                fontSize: 11
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.prevTrack()
            }
            ActionButton {
                text: mediaCtrl.status === "Playing" ? "PAUSA" : "PLAY"
                accent: mediaCtrl.status === "Playing" ? "#10B981" : "#22D3EE"
                active: mediaCtrl.status === "Playing"
                implicitWidth: 70
                implicitHeight: 30
                fontSize: 10
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.playPause()
            }
            ActionButton {
                text: "▶▶"
                implicitWidth: 40
                implicitHeight: 30
                fontSize: 11
                muted: !mediaCtrl.hasPlayer
                onClicked: mediaCtrl.nextTrack()
            }
        }

        Rectangle {
            width: 1
            height: 28
            color: "#1B314C"
        }

        // Speaker volume
        RowLayout {
            spacing: 8
            ActionButton {
                text: mediaCtrl.muted ? "MUTE" : "VOL"
                accent: mediaCtrl.muted ? "#F43F5E" : "#22D3EE"
                danger: mediaCtrl.muted
                implicitWidth: 52
                implicitHeight: 28
                fontSize: 10
                onClicked: mediaCtrl.toggleMute()
            }

            Slider {
                id: volSlider
                from: 0
                to: 100
                stepSize: 1
                value: mediaCtrl.volumePercent
                Layout.preferredWidth: 110
                onMoved: mediaCtrl.setVolume(Math.round(value))

                background: Rectangle {
                    x: volSlider.leftPadding
                    y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                    width: volSlider.availableWidth
                    height: 5
                    radius: 3
                    color: "#172A40"
                    Rectangle {
                        width: volSlider.visualPosition * parent.width
                        height: parent.height
                        radius: 3
                        color: mediaCtrl.muted ? "#F43F5E" : "#22D3EE"
                    }
                }
                handle: Rectangle {
                    x: volSlider.leftPadding + volSlider.visualPosition * (volSlider.availableWidth - width)
                    y: volSlider.topPadding + volSlider.availableHeight / 2 - height / 2
                    width: 14
                    height: 14
                    radius: 7
                    color: "#EAF4FF"
                    border.color: mediaCtrl.muted ? "#F43F5E" : "#22D3EE"
                    border.width: 2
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
                color: "#CBE4F9"
                font.family: "JetBrains Mono"
                font.pixelSize: 10
                horizontalAlignment: Text.AlignRight
            }
        }

        // Mic quick mute
        ActionButton {
            text: mediaCtrl.micMuted ? "MIC OFF" : "MIC " + mediaCtrl.micPercent + "%"
            accent: mediaCtrl.micMuted ? "#F59E0B" : "#10B981"
            active: !mediaCtrl.micMuted
            implicitWidth: 78
            implicitHeight: 28
            fontSize: 10
            onClicked: mediaCtrl.toggleMicMute()
        }
    }
}
