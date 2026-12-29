import QtQuick 2.2
import Sailfish.Silica 1.0
import Sailfish.WebEngine 1.0
import Nemo.Policy 1.0
import "pages"
import "cover"
import "js/storage.js" as Storage
import "js/apple_music.js" as AppleMusic

ApplicationWindow {
    id: app

    property string storefront: "pl"
    property string userAgentMode: "mobile_firefox"
    property bool rememberLastUrl: true
    property string lastUrl: ""
    property bool keepActiveInBackground: true
    property bool compactToolbar: true

    property string currentUrl: ""
    property string pageTitle: "Apple Music"
    property bool isLoading: false
    property int loadProgress: 0
    property bool isPlaying: false
    property bool decoderPlaying: false
    property bool isSignedIn: false
    property string nowPlayingTitle: ""
    property string nowPlayingArtist: ""
    property string nowPlayingAlbum: ""
    property string lastActionNote: ""
    property bool engineConfigured: false

    property var playerPageRef: null

    _backgroundVisible: false
    _opaque: !(typeof nativeHost !== "undefined" && nativeHost && nativeHost.nativeWindow)

    Binding {
        target: (typeof nativeHost !== "undefined" && nativeHost && nativeHost.nativeWindow) ? app : null
        property: "_mainWindow"
        value: (typeof nativeHost !== "undefined" && nativeHost) ? nativeHost.nativeWindow : null
    }

    // Hold Sailfish audio playback resource so closing the flip / screen off
    // does NOT suspend audio playback.
    Permissions {
        enabled: app.keepActiveInBackground || app.isPlaying || app.decoderPlaying
        applicationClass: "player"
        autoRelease: false

        Resource {
            type: Resource.AudioPlayback
        }
    }

    function loadPersistedSettings() {
        var s = Storage.loadSettings();
        storefront = s.storefront;
        userAgentMode = s.userAgentMode;
        rememberLastUrl = s.rememberLastUrl;
        lastUrl = s.lastUrl;
        keepActiveInBackground = s.keepActiveInBackground;
        compactToolbar = s.compactToolbar;
        isSignedIn = s.lastSignedIn;
    }

    function persistSettings() {
        return Storage.saveSettings({
            storefront: storefront,
            userAgentMode: userAgentMode,
            rememberLastUrl: rememberLastUrl,
            lastUrl: lastUrl,
            keepActiveInBackground: keepActiveInBackground,
            compactToolbar: compactToolbar,
            lastSignedIn: isSignedIn
        });
    }

    function ensureWebEngineRunning() {
        try {
            var profileDir = "";
            if (typeof nativeHost !== "undefined" && nativeHost && nativeHost.profilePath) {
                profileDir = String(nativeHost.profilePath);
            } else if (typeof StandardPaths !== "undefined" && StandardPaths.data) {
                profileDir = String(StandardPaths.data);
            }

            if (profileDir && typeof WebEngine.setProfile === "function") {
                console.log("AppleMusic: setProfile=" + profileDir);
                WebEngine.setProfile(profileDir);
            }

            if (typeof WebEngine.addComponentManifest === "function") {
                WebEngine.addComponentManifest("/usr/lib64/mozembedlite/components/EmbedLiteJSComponents.manifest");
                WebEngine.addComponentManifest("/usr/lib64/mozembedlite/chrome/EmbedLiteJSScripts.manifest");
                WebEngine.addComponentManifest("/usr/lib64/mozembedlite/chrome/EmbedLiteOverrides.manifest");
            }

            if (typeof WebEngine.addObserver === "function") {
                WebEngine.addObserver("media-decoder-info");
            }

            if (typeof WebEngine.setIsAccelerated === "function") {
                WebEngine.setIsAccelerated(true);
            }

            if (typeof WebEngine.notifyFirstUIInitialized === "function") {
                WebEngine.notifyFirstUIInitialized();
            }

            if (typeof WebEngine.isInitialized === "function" && !WebEngine.isInitialized()) {
                if (typeof WebEngine.runEmbedding === "function") {
                    console.log("AppleMusic: calling WebEngine.runEmbedding(0)");
                    WebEngine.runEmbedding(0);
                }
            }
        } catch (e) {
            console.log("AppleMusic ensureWebEngineRunning warning:", e);
        }
    }

    function configureWebEngine() {
        try {
            // AcceptAll is required so Apple ID auth domains (idmsa.apple.com,
            // appleid.apple.com, authorize.music.apple.com) share persistent
            // session cookies with music.apple.com.
            WebEngineSettings.cookieBehavior = WebEngineSettings.AcceptAll;
            WebEngineSettings.javascriptEnabled = true;
            WebEngineSettings.autoLoadImages = true;
            WebEngineSettings.popupEnabled = true;

            if (typeof WebEngineSettings.setPreference === "function") {
                var boolPref = WebEngineSettings.BoolPref !== undefined ? WebEngineSettings.BoolPref : 128;
                var intPref = WebEngineSettings.IntPref !== undefined ? WebEngineSettings.IntPref : 64;

                WebEngineSettings.setPreference("network.cookie.lifetimePolicy", 0, intPref);
                WebEngineSettings.setPreference("privacy.clearOnShutdown.cookies", false, boolPref);
                WebEngineSettings.setPreference("privacy.clearOnShutdown.offlineApps", false, boolPref);
                WebEngineSettings.setPreference("privacy.clearOnShutdown.sessions", false, boolPref);
                WebEngineSettings.setPreference("dom.storage.enabled", true, boolPref);
                WebEngineSettings.setPreference("dom.disable_open_during_load", false, boolPref);

                WebEngineSettings.setPreference("media.autoplay.default", 0, intPref);
                WebEngineSettings.setPreference("media.block-autoplay-until-in-foreground", false, boolPref);
                WebEngineSettings.setPreference("media.eme.enabled", true, boolPref);
                WebEngineSettings.setPreference("media.gmp-widevinecdm.enabled", true, boolPref);
                WebEngineSettings.setPreference("media.gmp-widevinecdm.visible", true, boolPref);
                WebEngineSettings.setPreference("media.suspend-bkgnd-video.enabled", false, boolPref);
                WebEngineSettings.setPreference("dom.min_background_timeout_value", 1000, intPref);
                WebEngineSettings.setPreference("dom.timeout.enable_budget_timer_throttling", false, boolPref);
            }
            engineConfigured = true;
        } catch (e) {
            console.log("AppleMusic configureWebEngine warning:", e);
        }
    }

    function startupUrl() {
        return AppleMusic.resolveStartupUrl({
            storefront: storefront,
            rememberLastUrl: rememberLastUrl,
            lastUrl: lastUrl
        });
    }

    function recordVisitedUrl(urlStr) {
        var s = String(urlStr || "");
        currentUrl = s;
        if (rememberLastUrl && AppleMusic.isPersistableUrl(s) && s !== lastUrl) {
            lastUrl = s;
            Storage.saveKey("lastUrl", s);
        }
    }

    function updateProbeState(probe) {
        if (!probe) {
            return;
        }
        nowPlayingTitle = probe.title || "";
        nowPlayingArtist = probe.artist || "";
        nowPlayingAlbum = probe.album || "";
        isPlaying = !!probe.playing || decoderPlaying;

        if (probe.signedIn && !isSignedIn) {
            isSignedIn = true;
            Storage.saveKey("lastSignedIn", "true");
        }
    }

    function openSection(section) {
        var target = AppleMusic.sectionUrl(section, storefront);
        if (playerPageRef) {
            playerPageRef.navigateTo(target);
        }
    }

    function openSignIn() {
        if (playerPageRef) {
            playerPageRef.triggerSignIn();
        }
    }

    function reloadPlayer() {
        if (playerPageRef) {
            playerPageRef.reloadPage();
        }
    }

    function togglePlayPause() {
        if (playerPageRef) {
            playerPageRef.sendPlaybackAction("toggle");
        }
    }

    function nextTrack() {
        if (playerPageRef) {
            playerPageRef.sendPlaybackAction("next");
        }
    }

    function previousTrack() {
        if (playerPageRef) {
            playerPageRef.sendPlaybackAction("previous");
        }
    }

    function clearSessionData() {
        isSignedIn = false;
        isPlaying = false;
        decoderPlaying = false;
        nowPlayingTitle = "";
        nowPlayingArtist = "";
        nowPlayingAlbum = "";
        lastUrl = "";
        persistSettings();

        if (playerPageRef) {
            playerPageRef.clearWebStorage();
        }
        try {
            if (typeof WebEngine.notifyObservers === "function") {
                WebEngine.notifyObservers("clear-private-data", {
                    "cookies": true,
                    "cache": true,
                    "history": false,
                    "passwords": false
                });
            }
        } catch (e) {
            console.log("AppleMusic clearSessionData observer warning:", e);
        }

        lastActionNote = "Sesja zostala wyczyszczona";
        openSection("home");
    }

    function applySettings(nextSettings, reloadAfter) {
        if (!nextSettings) {
            return;
        }
        var uaChanged = (nextSettings.userAgentMode !== userAgentMode);
        var sfChanged = (nextSettings.storefront !== storefront);

        storefront = AppleMusic.normalizeStorefront(nextSettings.storefront);
        userAgentMode = nextSettings.userAgentMode;
        rememberLastUrl = !!nextSettings.rememberLastUrl;
        keepActiveInBackground = !!nextSettings.keepActiveInBackground;
        compactToolbar = !!nextSettings.compactToolbar;
        if (!rememberLastUrl) {
            lastUrl = "";
        }
        persistSettings();

        if (playerPageRef) {
            playerPageRef.applyUserAgent();
            if (sfChanged) {
                openSection("home");
            } else if (uaChanged || reloadAfter) {
                reloadPlayer();
            }
        }
    }

    Connections {
        target: WebEngine
        onInitialized: {
            console.log("AppleMusic: WebEngine initialized");
            app.configureWebEngine();
            if (app.playerPageRef && typeof app.playerPageRef.onEngineReady === "function") {
                app.playerPageRef.onEngineReady();
            }
        }
        onRecvObserve: {
            if (message === "media-decoder-info" && data) {
                if (data.state === "play") {
                    app.decoderPlaying = true;
                    app.isPlaying = true;
                } else if (data.state === "pause" || data.state === "ended") {
                    app.decoderPlaying = false;
                    app.isPlaying = false;
                }
            }
        }
    }

    Connections {
        target: WebEngineSettings
        onInitialized: {
            app.configureWebEngine();
        }
    }

    Connections {
        target: (typeof nativeHost !== "undefined" && nativeHost) ? nativeHost : null
        onClosing: {
            try {
                if (typeof WebEngine.stopEmbedding === "function") {
                    WebEngine.stopEmbedding();
                }
            } catch (e) {}
        }
    }

    Component.onCompleted: {
        loadPersistedSettings();
        ensureWebEngineRunning();
        configureWebEngine();
    }

    initialPage: Component {
        PlayerPage {
            Component.onCompleted: {
                app.playerPageRef = this;
            }
            Component.onDestruction: {
                if (app.playerPageRef === this) {
                    app.playerPageRef = null;
                }
            }
        }
    }

    cover: Component {
        CoverPage {}
    }

    allowedOrientations: defaultAllowedOrientations
}
