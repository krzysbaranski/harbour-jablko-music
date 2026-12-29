.pragma library

var BASE_HOST = "https://music.apple.com";

var USER_AGENTS = {
    mobile_firefox: "Mozilla/5.0 (Android 13; Mobile; rv:128.0) Gecko/128.0 Firefox/128.0",
    desktop_firefox: "Mozilla/5.0 (X11; Linux x86_64; rv:128.0) Gecko/20100101 Firefox/128.0",
    sailfish_default: ""
};

var STOREFRONTS = [
    { code: "pl", label: "Polska (pl)" },
    { code: "us", label: "United States (us)" },
    { code: "gb", label: "United Kingdom (gb)" },
    { code: "de", label: "Deutschland (de)" },
    { code: "fr", label: "France (fr)" },
    { code: "cz", label: "Cesko (cz)" },
    { code: "jp", label: "Japan (jp)" }
];

function normalizeStorefront(code) {
    var cleaned = String(code || "").toLowerCase().replace(/[^a-z]/g, "");
    return cleaned.length === 2 ? cleaned : "pl";
}

function sectionUrl(section, storefront) {
    var sf = normalizeStorefront(storefront);
    if (section === "home") {
        return BASE_HOST + "/" + sf + "/home";
    }
    if (section === "new") {
        return BASE_HOST + "/" + sf + "/new";
    }
    if (section === "radio") {
        return BASE_HOST + "/" + sf + "/radio";
    }
    if (section === "library") {
        return BASE_HOST + "/" + sf + "/library/recently-added";
    }
    if (section === "songs") {
        return BASE_HOST + "/" + sf + "/library/songs";
    }
    if (section === "playlists") {
        return BASE_HOST + "/" + sf + "/library/all-playlists";
    }
    if (section === "search") {
        return BASE_HOST + "/" + sf + "/search";
    }
    if (section === "signin") {
        return BASE_HOST + "/" + sf + "/login";
    }
    return BASE_HOST + "/" + sf + "/home";
}

function userAgentForMode(mode) {
    if (mode === "desktop_firefox") {
        return USER_AGENTS.desktop_firefox;
    }
    if (mode === "sailfish_default") {
        return USER_AGENTS.sailfish_default;
    }
    return USER_AGENTS.mobile_firefox;
}

function userAgentLabel(mode) {
    if (mode === "desktop_firefox") {
        return "Firefox Desktop";
    }
    if (mode === "sailfish_default") {
        return "Domyslny Sailfish";
    }
    return "Firefox Mobile";
}

function extractHost(urlStr) {
    var s = String(urlStr || "");
    var m = s.match(/^https?:\/\/([^\/:?#]+)/i);
    return m ? m[1].toLowerCase() : "";
}

function isAppleMusicUrl(urlStr) {
    var host = extractHost(urlStr);
    return host === "music.apple.com" || host === "beta.music.apple.com";
}

function isAppleAuthUrl(urlStr) {
    var host = extractHost(urlStr);
    if (!host) {
        return false;
    }
    return host === "idmsa.apple.com"
        || host === "appleid.apple.com"
        || host === "authorize.music.apple.com"
        || host === "account.apple.com"
        || host.indexOf(".appleid.apple.com") !== -1;
}

function isPersistableUrl(urlStr) {
    var s = String(urlStr || "");
    if (!isAppleMusicUrl(s)) {
        return false;
    }
    var lower = s.toLowerCase();
    if (lower.indexOf("/login") !== -1 || lower.indexOf("authorize") !== -1) {
        return false;
    }
    return true;
}

function resolveStartupUrl(settings) {
    var sf = normalizeStorefront(settings ? settings.storefront : "pl");
    if (settings && settings.rememberLastUrl && isPersistableUrl(settings.lastUrl)) {
        return String(settings.lastUrl);
    }
    return sectionUrl("home", sf);
}

function formatHostBadge(urlStr) {
    var host = extractHost(urlStr);
    if (!host) {
        return "Apple Music";
    }
    if (isAppleAuthUrl(urlStr)) {
        return "Apple ID (" + host + ")";
    }
    return host;
}

function parseProbeResult(raw) {
    var empty = {
        title: "",
        artist: "",
        album: "",
        playing: false,
        signedIn: false,
        hasAudio: false,
        url: ""
    };
    if (!raw) {
        return empty;
    }
    try {
        var obj = (typeof raw === "string") ? JSON.parse(raw) : raw;
        if (!obj || typeof obj !== "object") {
            return empty;
        }
        return {
            title: String(obj.title || ""),
            artist: String(obj.artist || ""),
            album: String(obj.album || ""),
            playing: !!obj.playing,
            signedIn: !!obj.signedIn,
            hasAudio: !!obj.hasAudio,
            url: String(obj.url || "")
        };
    } catch (e) {
        return empty;
    }
}
