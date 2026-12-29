import QtQuick 2.0
import Sailfish.Silica 1.0
import "../js/apple_music.js" as AppleMusic

Page {
    id: settingsPage

    allowedOrientations: Orientation.All

    property var appRef: null

    property string editStorefront: appRef ? appRef.storefront : "pl"
    property string editUserAgentMode: appRef ? appRef.userAgentMode : "mobile_firefox"
    property bool editRememberLastUrl: appRef ? appRef.rememberLastUrl : true
    property bool editKeepActiveInBackground: appRef ? appRef.keepActiveInBackground : true
    property bool editCompactToolbar: appRef ? appRef.compactToolbar : true

    // Solid dark background needed because ApplicationWindow has _backgroundVisible: false
    Rectangle {
        anchors.fill: parent
        color: "#141418"
    }

    function cycleUserAgentMode() {
        if (editUserAgentMode === "mobile_firefox") {
            editUserAgentMode = "desktop_firefox";
        } else if (editUserAgentMode === "desktop_firefox") {
            editUserAgentMode = "sailfish_default";
        } else {
            editUserAgentMode = "mobile_firefox";
        }
    }

    function cycleStorefront() {
        var list = AppleMusic.STOREFRONTS;
        var idx = -1;
        var i;
        for (i = 0; i < list.length; i++) {
            if (list[i].code === editStorefront) {
                idx = i;
                break;
            }
        }
        var nextIdx = (idx + 1) % list.length;
        editStorefront = list[nextIdx].code;
    }

    function storefrontLabel(code) {
        var list = AppleMusic.STOREFRONTS;
        var i;
        for (i = 0; i < list.length; i++) {
            if (list[i].code === code) {
                return list[i].label;
            }
        }
        return code;
    }

    function saveAndReturn(reloadAfter) {
        if (appRef) {
            appRef.applySettings({
                storefront: editStorefront,
                userAgentMode: editUserAgentMode,
                rememberLastUrl: editRememberLastUrl,
                keepActiveInBackground: editKeepActiveInBackground,
                compactToolbar: editCompactToolbar
            }, !!reloadAfter);
        }
        pageStack.pop();
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: contentColumn.height + Theme.paddingLarge * 2

        PullDownMenu {
            MenuItem {
                text: "Zaloguj sie przez Apple ID"
                onClicked: {
                    pageStack.pop();
                    if (settingsPage.appRef) {
                        settingsPage.appRef.openSignIn();
                    }
                }
            }
            MenuItem {
                text: "Przeladuj Apple Music"
                onClicked: {
                    pageStack.pop();
                    if (settingsPage.appRef) {
                        settingsPage.appRef.reloadPlayer();
                    }
                }
            }
            MenuItem {
                text: "Wyloguj i wyczysc sesje"
                onClicked: {
                    if (settingsPage.appRef) {
                        settingsPage.appRef.clearSessionData();
                    }
                    pageStack.pop();
                }
            }
        }

        Column {
            id: contentColumn
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader {
                title: "Apple Music — Menu"
            }

            SectionHeader {
                text: "Sesja Apple ID"
            }

            DetailItem {
                label: "Status sesji"
                value: (settingsPage.appRef && settingsPage.appRef.isSignedIn)
                       ? "Zalogowano (sesja zapamietana)"
                       : (AppleMusic.isAppleAuthUrl(settingsPage.appRef ? settingsPage.appRef.currentUrl : "")
                          ? "Trwa logowanie..."
                          : "Niezalogowano lub brak tokenu")
            }

            DetailItem {
                label: "Aktualny adres"
                value: AppleMusic.formatHostBadge(settingsPage.appRef ? settingsPage.appRef.currentUrl : "")
            }

            DetailItem {
                label: "Odtwarzanie w tle"
                value: (settingsPage.appRef && settingsPage.appRef.keepActiveInBackground)
                       ? "Aktywne (AudioPlayback + brak suspendView)"
                       : "Wylaczone"
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingSmall

                Button {
                    text: "Zaloguj Apple ID"
                    onClicked: {
                        pageStack.pop();
                        if (settingsPage.appRef) {
                            settingsPage.appRef.openSignIn();
                        }
                    }
                }

                Button {
                    text: "Przeladuj"
                    onClicked: {
                        pageStack.pop();
                        if (settingsPage.appRef) {
                            settingsPage.appRef.reloadPlayer();
                        }
                    }
                }
            }

            SectionHeader {
                text: "Szybka nawigacja"
            }

            Grid {
                anchors.horizontalCenter: parent.horizontalCenter
                columns: 2
                spacing: Theme.paddingSmall

                Button {
                    text: "Start"
                    onClicked: {
                        if (settingsPage.appRef) {
                            settingsPage.appRef.openSection("home");
                        }
                        pageStack.pop();
                    }
                }

                Button {
                    text: "Nowosci"
                    onClicked: {
                        if (settingsPage.appRef) {
                            settingsPage.appRef.openSection("new");
                        }
                        pageStack.pop();
                    }
                }

                Button {
                    text: "Biblioteka"
                    onClicked: {
                        if (settingsPage.appRef) {
                            settingsPage.appRef.openSection("library");
                        }
                        pageStack.pop();
                    }
                }

                Button {
                    text: "Playlisty"
                    onClicked: {
                        if (settingsPage.appRef) {
                            settingsPage.appRef.openSection("playlists");
                        }
                        pageStack.pop();
                    }
                }

                Button {
                    text: "Radio"
                    onClicked: {
                        if (settingsPage.appRef) {
                            settingsPage.appRef.openSection("radio");
                        }
                        pageStack.pop();
                    }
                }

                Button {
                    text: "Szukaj"
                    onClicked: {
                        if (settingsPage.appRef) {
                            settingsPage.appRef.openSection("search");
                        }
                        pageStack.pop();
                    }
                }
            }

            SectionHeader {
                text: "Ustawienia"
            }

            DetailItem {
                label: "Region Apple Music"
                value: settingsPage.storefrontLabel(settingsPage.editStorefront)
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Zmien region (" + settingsPage.editStorefront.toUpperCase() + ")"
                onClicked: settingsPage.cycleStorefront()
            }

            DetailItem {
                label: "Profil User-Agent"
                value: AppleMusic.userAgentLabel(settingsPage.editUserAgentMode)
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Zmien User-Agent"
                onClicked: settingsPage.cycleUserAgentMode()
            }

            TextSwitch {
                text: "Pamietaj ostatnia strone"
                description: "Po ponownym otwarciu wraca do ostatniej sekcji Apple Music"
                checked: settingsPage.editRememberLastUrl
                onCheckedChanged: settingsPage.editRememberLastUrl = checked
            }

            TextSwitch {
                text: "Odtwarzanie w tle (zamknieta klapka)"
                description: "Utrzymuje Gecko i zasob AudioPlayback aktywne po zamknieciu klapki"
                checked: settingsPage.editKeepActiveInBackground
                onCheckedChanged: settingsPage.editKeepActiveInBackground = checked
            }

            TextSwitch {
                text: "Kompaktowy pasek na dole"
                description: "Wiecej miejsca na odtwarzacz (zalecane dla 480x640)"
                checked: settingsPage.editCompactToolbar
                onCheckedChanged: settingsPage.editCompactToolbar = checked
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingMedium

                Button {
                    text: "Zapisz"
                    onClicked: settingsPage.saveAndReturn(false)
                }

                Button {
                    text: "Wyloguj"
                    onClicked: {
                        if (settingsPage.appRef) {
                            settingsPage.appRef.clearSessionData();
                        }
                        pageStack.pop();
                    }
                }
            }

            SectionHeader {
                text: "Profil sesji"
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - Theme.horizontalPageMargin * 2
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: "Cookies, localStorage i sesja Apple ID sa zapisywane w izolowanym profilu Sailjail: "
                      + "~/.local/share/harbour-applemusic/harbour-applemusic/.mozilla/."
            }
        }
    }
}
