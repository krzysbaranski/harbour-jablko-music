/*
 * Gecko EmbedLite frame script for harbour-applemusic (ES5 compatible).
 */

(function() {
    "use strict";

    function safeContentWindow() {
        try {
            return (typeof content !== "undefined" && content) ? content : null;
        } catch (e) {
            return null;
        }
    }

    function patchWindowOpen(win) {
        if (!win) {
            return;
        }
        try {
            if (win.__harbourAppleMusicPatched) {
                return;
            }
            win.__harbourAppleMusicPatched = true;
            var origOpen = win.open;
            win.open = function(u) {
                var res = null;
                try {
                    if (origOpen) {
                        res = origOpen.apply(win, arguments);
                    }
                } catch (e) {}
                if (!res && u && typeof u === "string") {
                    if (u.indexOf("apple.com") !== -1 || u.indexOf("/") === 0) {
                        win.location.href = u;
                    }
                }
                return res;
            };
        } catch (e) {}
    }

    function collectState() {
        var out = {
            title: "",
            artist: "",
            album: "",
            playing: false,
            signedIn: false,
            hasAudio: false,
            url: ""
        };
        var win = safeContentWindow();
        if (!win) {
            return out;
        }
        try {
            out.url = String(win.location && win.location.href ? win.location.href : "");
        } catch (e0) {}

        var unwrapped = win;
        try {
            if (win.wrappedJSObject) {
                unwrapped = win.wrappedJSObject;
            }
        } catch (ew) {}

        try {
            if (unwrapped.MusicKit && typeof unwrapped.MusicKit.getInstance === "function") {
                var mk = unwrapped.MusicKit.getInstance();
                if (mk) {
                    if (mk.isAuthorized) {
                        out.signedIn = true;
                    }
                    if (mk.isPlaying) {
                        out.playing = true;
                    }
                    var item = mk.nowPlayingItem;
                    if (item && item.attributes) {
                        out.title = String(item.attributes.name || "");
                        out.artist = String(item.attributes.artistName || "");
                        out.album = String(item.attributes.albumName || "");
                    }
                }
            }
        } catch (e1) {}

        try {
            if (win.navigator && win.navigator.mediaSession) {
                var ms = win.navigator.mediaSession;
                if (ms.metadata) {
                    if (!out.title && ms.metadata.title) {
                        out.title = String(ms.metadata.title);
                    }
                    if (!out.artist && ms.metadata.artist) {
                        out.artist = String(ms.metadata.artist);
                    }
                    if (!out.album && ms.metadata.album) {
                        out.album = String(ms.metadata.album);
                    }
                }
                if (ms.playbackState === "playing") {
                    out.playing = true;
                }
            }
        } catch (e2) {}

        try {
            var doc = win.document;
            if (doc) {
                var medias = doc.querySelectorAll("audio,video");
                var i;
                for (i = 0; i < medias.length; i++) {
                    out.hasAudio = true;
                    if (!medias[i].paused && !medias[i].ended) {
                        out.playing = true;
                    }
                }

                if (!out.signedIn && doc.cookie && doc.cookie.indexOf("media-user-token=") !== -1) {
                    out.signedIn = true;
                }

                if (!out.title && doc.title) {
                    var dt = String(doc.title)
                        .replace(/\s*[-–—]\s*(Apple Music|Web Player).*$/i, "")
                        .trim();
                    var dtl = dt.toLowerCase();
                    if (dt && dtl !== "apple music" && dtl !== "web player" && dtl !== "apple music - web player") {
                        out.title = dt;
                    }
                }
            }
        } catch (e3) {}

        try {
            if (!out.signedIn && win.localStorage) {
                var keys = Object.keys(win.localStorage);
                var k;
                for (k = 0; k < keys.length; k++) {
                    var kl = String(keys[k]).toLowerCase();
                    if ((kl.indexOf("music-user-token") !== -1
                            || kl.indexOf("media-user-token") !== -1
                            || kl.indexOf("music.ampwebplay") !== -1)
                            && win.localStorage.getItem(keys[k])) {
                        out.signedIn = true;
                        break;
                    }
                }
            }
        } catch (e4) {}

        return out;
    }

    function runPlaybackControl(action) {
        var win = safeContentWindow();
        if (!win) {
            return "none";
        }
        var unwrapped = win;
        try {
            if (win.wrappedJSObject) {
                unwrapped = win.wrappedJSObject;
            }
        } catch (ew) {}

        try {
            if (unwrapped.MusicKit && typeof unwrapped.MusicKit.getInstance === "function") {
                var mk = unwrapped.MusicKit.getInstance();
                if (mk) {
                    if (action === "next" && mk.skipToNextItem) {
                        mk.skipToNextItem();
                        return "mk";
                    }
                    if (action === "previous" && mk.skipToPreviousItem) {
                        mk.skipToPreviousItem();
                        return "mk";
                    }
                    if (action === "play" && mk.play) {
                        mk.play();
                        return "mk";
                    }
                    if (action === "pause" && mk.pause) {
                        mk.pause();
                        return "mk";
                    }
                    if (action === "toggle") {
                        if (mk.isPlaying && mk.pause) {
                            mk.pause();
                            return "mk";
                        }
                        if (!mk.isPlaying && mk.play) {
                            mk.play();
                            return "mk";
                        }
                    }
                }
            }
        } catch (emk) {}

        try {
            var doc = win.document;
            if (doc) {
                var sel = "";
                if (action === "next") {
                    sel = 'button[aria-label*="Next"],button[aria-label*="Nastep"],button[aria-label*="Dalej"],.playback-controls__next';
                } else if (action === "previous") {
                    sel = 'button[aria-label*="Previous"],button[aria-label*="Poprzed"],button[aria-label*="Wstecz"],.playback-controls__previous';
                } else if (action === "pause") {
                    sel = 'button[aria-label*="Pause"],button[aria-label*="Wstrzymaj"]';
                } else if (action === "play") {
                    sel = 'button[aria-label*="Play"],button[aria-label*="Odtw"]';
                } else if (action === "toggle") {
                    sel = 'button[aria-label*="Pause"],button[aria-label*="Play"],button[aria-label*="Wstrzymaj"],button[aria-label*="Odtw"],.playback-controls__play-pause';
                }
                if (sel) {
                    var btn = doc.querySelector(sel);
                    if (btn) {
                        btn.click();
                        return "dom";
                    }
                }
                var aud = doc.querySelector("audio");
                if (aud && (action === "play" || action === "pause" || action === "toggle")) {
                    if (action === "pause" || (action === "toggle" && !aud.paused)) {
                        aud.pause();
                        return "audio";
                    }
                    aud.play();
                    return "audio";
                }
            }
        } catch (edom) {}

        return "none";
    }

    function runSignIn() {
        var win = safeContentWindow();
        if (!win) {
            return "none";
        }
        var unwrapped = win;
        try {
            if (win.wrappedJSObject) {
                unwrapped = win.wrappedJSObject;
            }
        } catch (ew) {}

        try {
            if (unwrapped.MusicKit && typeof unwrapped.MusicKit.getInstance === "function") {
                var mk = unwrapped.MusicKit.getInstance();
                if (mk && !mk.isAuthorized && typeof mk.authorize === "function") {
                    mk.authorize();
                    return "mk";
                }
            }
        } catch (e1) {}

        try {
            var doc = win.document;
            if (doc) {
                var btns = doc.querySelectorAll("button,a");
                var i;
                for (i = 0; i < btns.length; i++) {
                    var txt = String(btns[i].textContent || "").trim().toLowerCase();
                    if (txt === "sign in" || txt === "zaloguj sie" || txt === "zaloguj się" || txt === "zaloguj") {
                        btns[i].click();
                        return "dom";
                    }
                }
            }
        } catch (e2) {}

        return "none";
    }

    function runClearStorage() {
        var win = safeContentWindow();
        if (!win) {
            return "none";
        }
        var unwrapped = win;
        try {
            if (win.wrappedJSObject) {
                unwrapped = win.wrappedJSObject;
            }
        } catch (ew) {}

        try {
            if (unwrapped.MusicKit && typeof unwrapped.MusicKit.getInstance === "function") {
                var mk = unwrapped.MusicKit.getInstance();
                if (mk && typeof mk.unauthorize === "function") {
                    mk.unauthorize();
                }
            }
        } catch (e1) {}

        try {
            if (win.localStorage) {
                win.localStorage.clear();
            }
        } catch (e2) {}

        try {
            if (win.sessionStorage) {
                win.sessionStorage.clear();
            }
        } catch (e3) {}

        return "cleared";
    }

    if (typeof addEventListener === "function") {
        addEventListener("DOMContentLoaded", function() {
            patchWindowOpen(safeContentWindow());
            if (typeof sendAsyncMessage === "function") {
                sendAsyncMessage("applemusic:state", collectState());
            }
        }, false);
    }

    if (typeof addMessageListener === "function") {
        addMessageListener("applemusic:probe", function() {
            patchWindowOpen(safeContentWindow());
            sendAsyncMessage("applemusic:state", collectState());
        });

        addMessageListener("applemusic:control", function(msg) {
            var action = (msg && msg.data && msg.data.action) ? String(msg.data.action) : "";
            var result = runPlaybackControl(action);
            sendAsyncMessage("applemusic:actionResult", { action: action, result: result });
        });

        addMessageListener("applemusic:signin", function() {
            var result = runSignIn();
            sendAsyncMessage("applemusic:actionResult", { action: "signin", result: result });
        });

        addMessageListener("applemusic:clearStorage", function() {
            var result = runClearStorage();
            sendAsyncMessage("applemusic:actionResult", { action: "clearStorage", result: result });
        });
    }
})();
