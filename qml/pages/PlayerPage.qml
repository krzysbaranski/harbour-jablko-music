import QtQuick 2.2
import Qt5Mozilla 1.0
import Sailfish.Silica 1.0
import "../components"
import "../js/apple_music.js" as AppleMusic

Page {
    id: playerPage

    allowedOrientations: Orientation.All

    property alias webViewItem: mozView
    property bool viewReady: false
    property string pendingUrl: ""
    property bool inAppleAuthFlow: AppleMusic.isAppleAuthUrl(mozView.url)

    function setOptProp(obj, propName, value) {
        try {
            if (obj && typeof obj[propName] !== "undefined") {
                obj[propName] = value;
            }
        } catch (e) {
            console.log("AppleMusic optional prop skipped:", propName, e);
        }
    }

    function applyViewOptions() {
        setOptProp(mozView, "javascriptEnabled", true);
        setOptProp(mozView, "chromeGestureEnabled", false);
        setOptProp(mozView, "backgroundMediaEnabled", !!app.keepActiveInBackground);
        setOptProp(mozView, "desktopMode", app.userAgentMode === "desktop_firefox");
        setOptProp(mozView, "httpUserAgent", AppleMusic.userAgentForMode(app.userAgentMode));
    }

    function loadUrlSafe(urlStr) {
        var s = String(urlStr || "");
        if (!s) {
            return;
        }
        try {
            mozView.load(s, false);
        } catch (e) {
            mozView.url = s;
        }
    }

    function navigateTo(urlStr) {
        if (!urlStr) {
            return;
        }
        if (viewReady) {
            loadUrlSafe(urlStr);
        } else {
            pendingUrl = String(urlStr);
        }
    }

    function reloadPage() {
        if (!viewReady) {
            return;
        }
        if (mozView.loading) {
            mozView.stop();
        } else {
            mozView.reload();
        }
    }

    function applyUserAgent() {
        applyViewOptions();
    }

    function onEngineReady() {
        applyViewOptions();
        if (!viewReady) {
            try {
                if (typeof mozView.processViewInitialization === "function") {
                    mozView.processViewInitialization();
                }
                if (typeof mozView.setIsActive === "function") {
                    mozView.setIsActive(true);
                }
            } catch (e) {
                console.log("AppleMusic onEngineReady warning:", e);
            }
        }
    }

    function probePlaybackState() {
        if (!viewReady || !mozView.loaded || inAppleAuthFlow) {
            return;
        }
        try {
            mozView.sendAsyncMessage("applemusic:probe", {});
        } catch (e) {
            console.log("AppleMusic probe message warning:", e);
        }
    }

    function sendPlaybackAction(action) {
        if (!viewReady) {
            return;
        }
        try {
            mozView.sendAsyncMessage("applemusic:control", { "action": String(action) });
            probeDebounceTimer.restart();
        } catch (e) {
            console.log("AppleMusic control message warning:", e);
        }
    }

    function triggerSignIn() {
        var current = String(mozView.url || "");
        if (!viewReady || !AppleMusic.isAppleMusicUrl(current)) {
            navigateTo(AppleMusic.sectionUrl("home", app.storefront));
            return;
        }
        try {
            mozView.sendAsyncMessage("applemusic:signin", {});
        } catch (e) {
            navigateTo(AppleMusic.sectionUrl("signin", app.storefront));
        }
    }

    function clearWebStorage() {
        if (!viewReady) {
            return;
        }
        try {
            mozView.sendAsyncMessage("applemusic:clearStorage", {});
        } catch (e) {
            console.log("AppleMusic clearWebStorage warning:", e);
        }
    }

    // Subtle banner shown during Apple ID sign-in flow
    Rectangle {
        id: authBanner
        visible: playerPage.inAppleAuthFlow
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: visible ? Math.max(40, Theme.fontSizeSmall * 2.4) : 0
        color: "#F01C1C22"
        z: 10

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
                color: "#4CD964"
            }

            Label {
                width: parent.width - backFromAuthBtn.width - 24
                anchors.verticalCenter: parent.verticalCenter
                text: "Logowanie Apple ID — sesja zostanie zapamietana"
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.primaryColor
                truncationMode: TruncationMode.Fade
            }

            MouseArea {
                id: backFromAuthBtn
                width: 72
                height: parent.height
                onClicked: playerPage.navigateTo(AppleMusic.sectionUrl("home", app.storefront))

                Label {
                    anchors.centerIn: parent
                    text: "Powrot"
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: "#FA233B"
                }
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: "#33FFFFFF"
        }
    }

    QmlMozNativeView {
        id: mozView

        anchors.top: authBanner.visible ? authBanner.bottom : parent.top
        anchors.bottom: navBar.top
        anchors.left: parent.left
        anchors.right: parent.right

        focus: true
        surfaceColor: "#141418"

        // Render onto the dedicated native QWindow created in C++ (NativeWindowHost)
        // to avoid EGL_BAD_ACCESS (0x3002) with QQuickView.
        Binding {
            target: (typeof nativeHost !== "undefined" && nativeHost && nativeHost.nativeWindow) ? mozView : null
            property: "presentationWindow"
            value: (typeof nativeHost !== "undefined" && nativeHost) ? nativeHost.nativeWindow : null
        }

        // Release native surface when SettingsPage covers PlayerPage without suspending audio
        visible: playerPage.status === PageStatus.Active

        // Persistent Sailjail profile + continuous background playback (never suspendView on flip close)
        privateMode: false
        active: app.keepActiveInBackground
                ? true
                : (Qt.application.active && playerPage.status === PageStatus.Active)

        onTouched: {
            mozView.focus = true;
        }

        onViewInitialized: {
            console.log("AppleMusic: viewInitialized");
            playerPage.viewReady = true;
            playerPage.applyViewOptions();
            try {
                if (typeof mozView.setIsActive === "function") {
                    mozView.setIsActive(true);
                }
                if (typeof mozView.resumeRendering === "function") {
                    mozView.resumeRendering();
                }
                mozView.loadFrameScript(Qt.resolvedUrl("../js/framescript.js"));
                mozView.addMessageListener("applemusic:state");
                mozView.addMessageListener("applemusic:actionResult");
            } catch (e) {
                console.log("AppleMusic framescript setup warning:", e);
            }
            var initialTarget = playerPage.pendingUrl ? playerPage.pendingUrl : app.startupUrl();
            playerPage.pendingUrl = "";
            console.log("AppleMusic: loading " + initialTarget);
            playerPage.loadUrlSafe(initialTarget);
        }

        onRecvAsyncMessage: {
            if (message === "applemusic:state") {
                var parsed = AppleMusic.parseProbeResult(data);
                app.updateProbeState(parsed);
            } else if (message === "applemusic:actionResult") {
                if (data && data.action === "signin" && data.result === "none") {
                    playerPage.navigateTo(AppleMusic.sectionUrl("signin", app.storefront));
                }
            }
        }

        onUrlChanged: {
            app.recordVisitedUrl(url);
        }

        onTitleChanged: {
            app.pageTitle = title ? String(title) : "Apple Music";
        }

        onLoadingChanged: {
            app.isLoading = loading;
        }

        onLoadProgressChanged: {
            app.loadProgress = loadProgress;
        }

        onLoadedChanged: {
            if (loaded) {
                console.log("AppleMusic: loaded " + url);
                try {
                    if (typeof mozView.resumeRendering === "function") {
                        mozView.resumeRendering();
                    }
                } catch (e) {}
                probeDebounceTimer.restart();
            }
        }
    }

    // Thin crimson top loading progress indicator
    Rectangle {
        id: progressTrack
        visible: mozView.loading && mozView.loadProgress > 0 && mozView.loadProgress < 100
        anchors.top: authBanner.visible ? authBanner.bottom : parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 3
        color: "#22FFFFFF"
        z: 15

        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: parent.width * Math.max(0.05, Math.min(1.0, mozView.loadProgress / 100.0))
            color: "#FA233B"
        }
    }

    NavBar {
        id: navBar
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        z: 20

        compact: app.compactToolbar
        canGoBack: mozView.canGoBack
        loading: mozView.loading
        isPlaying: app.isPlaying
        isSignedIn: app.isSignedIn
        trackTitle: app.nowPlayingTitle
        trackArtist: app.nowPlayingArtist

        onBackClicked: mozView.goBack()
        onReloadClicked: playerPage.reloadPage()
        onHomeClicked: app.openSection("home")
        onLibraryClicked: app.openSection("library")
        onSearchClicked: app.openSection("search")
        onPlayPauseClicked: playerPage.sendPlaybackAction("toggle")
        onNextClicked: playerPage.sendPlaybackAction("next")
        onSettingsClicked: pageStack.push(Qt.resolvedUrl("SettingsPage.qml"), { appRef: app })
    }

    Connections {
        target: app
        onKeepActiveInBackgroundChanged: playerPage.applyViewOptions()
        onUserAgentModeChanged: playerPage.applyViewOptions()
    }

    // Short debounce after page load or control tap
    Timer {
        id: probeDebounceTimer
        interval: 900
        repeat: false
        onTriggered: playerPage.probePlaybackState()
    }

    // Periodic lightweight probe to keep Cover & Now Playing bar updated
    Timer {
        id: probeTimer
        interval: 4000
        repeat: true
        running: playerPage.viewReady && mozView.loaded && !playerPage.inAppleAuthFlow && (Qt.application.active || app.isPlaying)
        onTriggered: playerPage.probePlaybackState()
    }

    Component.onCompleted: {
        applyViewOptions();
        pendingUrl = app.startupUrl();
    }
}
