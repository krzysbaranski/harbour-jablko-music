import QtQuick 2.0
import Sailfish.Silica 1.0

Item {
    id: navBar

    property bool compact: true
    property bool canGoBack: false
    property bool loading: false
    property bool isPlaying: false
    property bool isSignedIn: false
    property string trackTitle: ""
    property string trackArtist: ""

    signal backClicked()
    signal reloadClicked()
    signal homeClicked()
    signal libraryClicked()
    signal searchClicked()
    signal playPauseClicked()
    signal nextClicked()
    signal settingsClicked()

    readonly property bool hasTrackInfo: trackTitle.length > 0
    readonly property int stripHeight: hasTrackInfo ? Math.round(Theme.fontSizeExtraSmall * 2.1) : 0
    readonly property int barHeight: compact ? Math.max(46, Math.round(Theme.itemSizeExtraSmall * 0.92)) : Theme.itemSizeSmall

    width: parent ? parent.width : 480
    height: stripHeight + barHeight

    Rectangle {
        anchors.fill: parent
        color: "#F2141418"
    }

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: "#33FA233B"
    }

    Item {
        id: nowPlayingStrip
        visible: navBar.hasTrackInfo
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: navBar.stripHeight

        Row {
            anchors.fill: parent
            anchors.leftMargin: Theme.paddingMedium
            anchors.rightMargin: Theme.paddingSmall
            spacing: Theme.paddingSmall

            Rectangle {
                width: 8
                height: 8
                radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: navBar.isPlaying ? "#FA233B" : "#88FFFFFF"
            }

            Label {
                width: parent.width - 8 - nextMiniBtn.width - Theme.paddingSmall * 3
                anchors.verticalCenter: parent.verticalCenter
                text: navBar.trackArtist.length > 0
                      ? (navBar.trackTitle + " — " + navBar.trackArtist)
                      : navBar.trackTitle
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.primaryColor
                truncationMode: TruncationMode.Fade
            }

            MouseArea {
                id: nextMiniBtn
                width: Math.max(42, Theme.iconSizeSmall + Theme.paddingMedium)
                height: parent.height
                onClicked: navBar.nextClicked()

                Label {
                    anchors.centerIn: parent
                    text: ">>"
                    font.pixelSize: Theme.fontSizeExtraSmall
                    font.bold: true
                    color: parent.pressed ? "#FA233B" : Theme.secondaryColor
                }
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: "#18FFFFFF"
        }
    }

    Row {
        id: buttonRow
        anchors.top: nowPlayingStrip.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right

        readonly property real cellWidth: width / 6

        MouseArea {
            width: buttonRow.cellWidth
            height: parent.height
            onClicked: {
                if (navBar.canGoBack) {
                    navBar.backClicked();
                } else {
                    navBar.reloadClicked();
                }
            }
            onPressAndHold: navBar.reloadClicked()

            Label {
                anchors.centerIn: parent
                text: navBar.canGoBack ? "<" : (navBar.loading ? "X" : "R")
                font.pixelSize: Theme.fontSizeSmall
                font.bold: true
                color: parent.pressed ? "#FA233B" : Theme.primaryColor
            }
        }

        MouseArea {
            width: buttonRow.cellWidth
            height: parent.height
            onClicked: navBar.homeClicked()

            Label {
                anchors.centerIn: parent
                text: "Start"
                font.pixelSize: Theme.fontSizeExtraSmall
                color: parent.pressed ? "#FA233B" : Theme.primaryColor
            }
        }

        MouseArea {
            width: buttonRow.cellWidth
            height: parent.height
            onClicked: navBar.libraryClicked()

            Label {
                anchors.centerIn: parent
                text: "Bibl."
                font.pixelSize: Theme.fontSizeExtraSmall
                color: parent.pressed ? "#FA233B" : Theme.primaryColor
            }
        }

        MouseArea {
            width: buttonRow.cellWidth
            height: parent.height
            onClicked: navBar.searchClicked()

            Label {
                anchors.centerIn: parent
                text: "Szukaj"
                font.pixelSize: Theme.fontSizeExtraSmall
                color: parent.pressed ? "#FA233B" : Theme.primaryColor
            }
        }

        MouseArea {
            width: buttonRow.cellWidth
            height: parent.height
            onClicked: navBar.playPauseClicked()

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width - 10, 44)
                height: Math.min(parent.height - 10, 32)
                radius: height / 2
                color: parent.pressed ? "#D91B30" : (navBar.isPlaying ? "#FA233B" : "#33FA233B")
                border.width: 1
                border.color: "#FA233B"

                Label {
                    anchors.centerIn: parent
                    text: navBar.isPlaying ? "||" : ">"
                    font.pixelSize: Theme.fontSizeExtraSmall
                    font.bold: true
                    color: "#FFFFFF"
                }
            }
        }

        MouseArea {
            width: buttonRow.cellWidth
            height: parent.height
            onClicked: navBar.settingsClicked()

            Row {
                anchors.centerIn: parent
                spacing: 4

                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: navBar.isSignedIn ? "#4CD964" : "#FFB340"
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Menu"
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: parent.pressed ? "#FA233B" : Theme.primaryColor
                }
            }
        }
    }
}
