import QtQuick 2.0
import Sailfish.Silica 1.0

CoverBackground {
    id: coverPage

    Rectangle {
        anchors.fill: parent
        color: "#141418"
    }

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 6
        color: "#FA233B"
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - Theme.paddingLarge * 2
        spacing: Theme.paddingSmall

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 56
            height: 56
            radius: 14
            color: "#FA233B"

            Label {
                anchors.centerIn: parent
                text: "\u266B"
                font.pixelSize: Theme.fontSizeLarge
                font.bold: true
                color: "#FFFFFF"
            }
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: app.nowPlayingTitle.length > 0 ? app.nowPlayingTitle : "Apple Music"
            font.pixelSize: Theme.fontSizeSmall
            font.bold: true
            color: Theme.primaryColor
            truncationMode: TruncationMode.Fade
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: app.nowPlayingArtist.length > 0
                  ? app.nowPlayingArtist
                  : (app.isSignedIn ? "Sesja aktywna" : "Dotknij, aby zalogowac")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            truncationMode: TruncationMode.Fade
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: app.isPlaying ? "Odtwarzanie" : (app.isLoading ? "Ladowanie..." : "Wstrzymano")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: app.isPlaying ? "#FA233B" : Theme.secondaryHighlightColor
        }
    }

    CoverActionList {
        CoverAction {
            iconSource: app.isPlaying
                        ? "image://theme/icon-cover-pause"
                        : "image://theme/icon-cover-play"
            onTriggered: app.togglePlayPause()
        }

        CoverAction {
            iconSource: "image://theme/icon-cover-next"
            onTriggered: app.nextTrack()
        }
    }
}
