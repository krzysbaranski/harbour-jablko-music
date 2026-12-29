.pragma library
.import QtQuick.LocalStorage 2.0 as Sql

var DB_NAME = "harbour_applemusic_db";
var DB_VERSION = "1.0";
var DB_DESC = "Apple Music Sailfish Settings";
var DB_SIZE = 100000;

var DEFAULTS = {
    storefront: "pl",
    userAgentMode: "mobile_firefox",
    rememberLastUrl: true,
    lastUrl: "",
    keepActiveInBackground: true,
    compactToolbar: true,
    lastSignedIn: false
};

function openDb() {
    var db = Sql.LocalStorage.openDatabaseSync(DB_NAME, DB_VERSION, DB_DESC, DB_SIZE);
    db.transaction(function(tx) {
        tx.executeSql(
            "CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT)"
        );
    });
    return db;
}

function getDefaultsCopy() {
    return {
        storefront: DEFAULTS.storefront,
        userAgentMode: DEFAULTS.userAgentMode,
        rememberLastUrl: DEFAULTS.rememberLastUrl,
        lastUrl: DEFAULTS.lastUrl,
        keepActiveInBackground: DEFAULTS.keepActiveInBackground,
        compactToolbar: DEFAULTS.compactToolbar,
        lastSignedIn: DEFAULTS.lastSignedIn
    };
}

function parseBool(raw, fallback) {
    if (raw === "true" || raw === "1") {
        return true;
    }
    if (raw === "false" || raw === "0") {
        return false;
    }
    return fallback;
}

function sanitizeStorefront(code) {
    var cleaned = String(code || "").toLowerCase().replace(/[^a-z]/g, "");
    if (cleaned.length === 2) {
        return cleaned;
    }
    return DEFAULTS.storefront;
}

function sanitizeUserAgentMode(mode) {
    if (mode === "mobile_firefox" || mode === "desktop_firefox" || mode === "sailfish_default") {
        return mode;
    }
    return DEFAULTS.userAgentMode;
}

function loadSettings() {
    var result = getDefaultsCopy();
    try {
        var db = openDb();
        db.readTransaction(function(tx) {
            var rs = tx.executeSql("SELECT key, value FROM settings");
            var i;
            for (i = 0; i < rs.rows.length; i++) {
                var row = rs.rows.item(i);
                if (row.key === "storefront" && row.value) {
                    result.storefront = sanitizeStorefront(row.value);
                } else if (row.key === "userAgentMode" && row.value) {
                    result.userAgentMode = sanitizeUserAgentMode(String(row.value));
                } else if (row.key === "rememberLastUrl") {
                    result.rememberLastUrl = parseBool(String(row.value), DEFAULTS.rememberLastUrl);
                } else if (row.key === "lastUrl") {
                    result.lastUrl = String(row.value || "");
                } else if (row.key === "keepActiveInBackground") {
                    result.keepActiveInBackground = parseBool(String(row.value), DEFAULTS.keepActiveInBackground);
                } else if (row.key === "compactToolbar") {
                    result.compactToolbar = parseBool(String(row.value), DEFAULTS.compactToolbar);
                } else if (row.key === "lastSignedIn") {
                    result.lastSignedIn = parseBool(String(row.value), DEFAULTS.lastSignedIn);
                }
            }
        });
    } catch (e) {
        console.log("AppleMusic storage loadSettings fallback:", e);
    }
    return result;
}

function saveSettings(settings) {
    if (!settings) {
        return false;
    }
    try {
        var db = openDb();
        db.transaction(function(tx) {
            var pairs = [
                ["storefront", sanitizeStorefront(settings.storefront)],
                ["userAgentMode", sanitizeUserAgentMode(settings.userAgentMode)],
                ["rememberLastUrl", settings.rememberLastUrl ? "true" : "false"],
                ["lastUrl", String(settings.lastUrl || "")],
                ["keepActiveInBackground", settings.keepActiveInBackground ? "true" : "false"],
                ["compactToolbar", settings.compactToolbar ? "true" : "false"],
                ["lastSignedIn", settings.lastSignedIn ? "true" : "false"]
            ];
            var i;
            for (i = 0; i < pairs.length; i++) {
                tx.executeSql(
                    "INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)",
                    [pairs[i][0], pairs[i][1]]
                );
            }
        });
        return true;
    } catch (e) {
        console.log("AppleMusic storage saveSettings failed:", e);
        return false;
    }
}

function saveKey(key, value) {
    if (!key) {
        return false;
    }
    try {
        var db = openDb();
        db.transaction(function(tx) {
            tx.executeSql(
                "INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)",
                [String(key), String(value)]
            );
        });
        return true;
    } catch (e) {
        console.log("AppleMusic storage saveKey failed:", e);
        return false;
    }
}
