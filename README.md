# Apple Music (`harbour-applemusic`) — Sailfish OS 5 / Commodore Callback 8020

Native **C++ + QML/Silica** Sailfish OS 5 (`aarch64`) Apple Music client built for **Commodore Callback 8020** (480×640 clamshell) and other Sailfish OS 5 Gecko 153 devices.

## Features (`v0.3.0` — Native `aarch64` C++ + QML)

- **Dedicated native `QWindow` host (`src/nativewindowhost.cpp`)**: Creates a separate OpenGL ES `QWindow` for `QmlMozNativeView` (`BACKGROUND_VISIBLE=false`, `HAS_CHILD_WINDOWS=true`, Wayland first-frame EGL bootstrap) with a transparent Silica `QQuickView` transient overlay — eliminating `EGL_BAD_ACCESS (0x3002)` while keeping full custom QML UI.
- **Background playback with flip closed**:
  - Holds `Nemo.Policy` `Permissions` (`applicationClass: "player"`, `Resource.AudioPlayback`, `autoRelease: false`),
  - Sets `backgroundMediaEnabled: true` on `QmlMozNativeView`, registers `WebEngine.addObserver("media-decoder-info")`, and **never** calls `suspendView()` when the flip closes,
  - Automatically writes Gecko background-playback preferences into `<profile>/.mozilla/user.js` before engine startup.
- **Persistent Sailjail Apple ID session**: Isolated Sailjail profile (`OrganizationName=harbour-applemusic`, `ApplicationName=harbour-applemusic`, `Permissions=Internet;WebView;Audio`) saving `cookies.sqlite`, `localStorage`, and `IndexedDB` under `~/.local/share/harbour-applemusic/harbour-applemusic/.mozilla/`, with clean `WebEngine.stopEmbedding()` on exit.
- **Custom Silica UI & Live Cover**: Compact bottom navigation/playback bar (`<`, `Start`, `Bibl.`, `Szukaj`, `Play/Pause`, `Menu`), Now Playing mini-strip via Gecko `framescript.js`, Settings page (region, User-Agent, background play, logout/clear session), and Sailfish Cover Play/Pause + Next actions.

## Known Limitations

- **DRM (Widevine EME)**: Full-track playback on `music.apple.com` requires Widevine EME (`com.widevine.alpha`). Because Sailfish OS's `gecko-embedlite-qt5` does not bundle Google's proprietary `libwidevinecdm.so` for Linux `aarch64`, `music.apple.com` falls back to unencrypted 30-second / 90-second track previews unless a Widevine CDM is available to Gecko.
- **Historical `v0.2.0` (`sailfish-captiveportal -sparse`) 5-second flip-close suspension**: Replaced in `v0.3.0` by our native C++ binary; see Section 9 of the Engineering Log below for the full root-cause analysis of `/usr/share/sailfish-captiveportal/shared/ResourceController.qml`.

## Installation (Commodore Callback 8020 / Sailfish OS 5 `aarch64`)

1. Download `harbour-applemusic-0.3.0-1.aarch64.rpm` from `dist/` or the GitHub Actions workflow artifact and transfer it to the phone.
2. Install the package:
   ```bash
   devel-su pkcon install-local harbour-applemusic-0.3.0-1.aarch64.rpm
   ```
3. Launch **Apple Music** from the app grid (or via terminal: `/usr/bin/harbour-applemusic`).

## Building Locally (Docker / Sailfish SDK)

```bash
python3 tests/check_es5.py
./scripts/build_aarch64_docker.sh
```
An identical automated `aarch64` build also runs in GitHub Actions (`.github/workflows/build-aarch64.yml`).

---

## Engineering Log: Issues Found, Resolution Attempts & Architecture Decisions

Below is the chronological record of every platform issue encountered on **Commodore Callback 8020 (Sailfish OS 5, Gecko EmbedLite 153.6.0, `qtmozembed-qt5-2.0.6`)**, how each was diagnosed and tested, and how those findings led to the final `v0.2.0` design.

### 0. Why a WebView / Browser Architecture Instead of a Pure REST Client
- **Constraint**: Apple Music does not provide an open audio streaming API. Full-track playback is DRM-protected (FairPlay on Apple platforms, Widevine EME in browsers) and requires either Apple's proprietary iOS/macOS/Android SDKs or the web player (`music.apple.com` / MusicKit JS). Even metadata API access requires a paid Apple Developer Program JWT.
- **Decision**: Build a dedicated Sailfish OS app wrapping `https://music.apple.com` with persistent Apple ID cookies/storage so the user signs in directly with Apple once and stays logged in.

### 1. `v0.1.0` → `v0.1.1`: `pkcon install-local` Failed (`This request will break your system!`)
- **What was tried (`v0.1.0`)**: Built a pure QML/Silica `noarch` app (`Exec=sailfish-qml harbour-applemusic`) using `Sailfish.WebView 1.0` (`WebViewPage`, `WebView`) and `Sailfish.WebEngine 1.0`, with RPM `Requires:` for `sailfish-components-webview-qt5`, `sailfish-components-webview-qt5-popups`, and `sailfish-components-webview-qt5-pickers`.
- **Issue**: `devel-su pkcon install-local` aborted with the generic PackageKit/libzypp error: `Krytyczny błąd: To żądanie uszkodzi system!` (*"This request will break your system!"*).
- **Attempted fix (`v0.1.1`)**: Removed the unused `-popups` and `-pickers` subpackages from `Requires:`. `pkcon` still returned the exact same error.
- **Diagnosis**:
  - `devel-su rpm -ivh --test` pinpointed the missing dependency: `sailfish-components-webview-qt5`.
  - `devel-su pkcon install sailfish-components-webview-qt5` also failed with the same `pkcon` error against the `jolla` repo on Callback 8020.
  - `rpm -qa` and inspecting `/usr/lib64/qt5/qml/` revealed what **is** preinstalled on Callback 8020:
    - `gecko-embedlite-qt5-153.6.0`
    - `qtmozembed-qt5-2.0.6` (`/usr/lib64/qt5/qml/Qt5Mozilla`)
    - `sailfish-components-webview-qt5-core-1.8.3` (`/usr/lib64/qt5/qml/Sailfish/WebEngine`, `Controls`)
    - `sailfish-components-webview-qt5-popups` & `-pickers`
    - `sailfish-browser-common-3.2.7` & `sailfish-browser-sparse-3.2.7`
    - Notably, `/usr/lib64/qt5/qml/Sailfish/WebView/qmldir` was absent.
- **Next decision**: Drop the uninstalled `sailfish-components-webview-qt5` wrapper and build directly on the preinstalled `Qt5Mozilla 1.0` + `Sailfish.WebEngine 1.0` plugins.

### 2. `v0.1.2` → `v0.1.3`: Blank White Screen (`QmlMozNativeView` & `onNewWindow`)
- **Discovery**: Inspecting `libqmlmozembedpluginqt5.so` and `libqt5embedwidget.so.2.0.6` Qt moc tables showed that Sailfish OS 5 / Gecko 153 replaced legacy `QmlMozView` with **`QmlMozNativeView`** (inheriting `QuickMozView`), using Gecko frame scripts (`loadFrameScript` + `sendAsyncMessage` / `recvAsyncMessage`) instead of `runJavaScript`, and that `Sailfish.WebEngine` exposes signal `initialized` (not `initializedChanged`).
- **What was tried (`v0.1.2`)**: Rewrote `PlayerPage.qml` around `QmlMozNativeView`, added `qml/js/framescript.js`, and changed RPM `Requires:` to preinstalled packages (`sailfish-components-webview-qt5-core`, `qtmozembed-qt5`).
- **Issue**: Installation succeeded, but launching showed a blank white screen. Running from terminal (`sailfish-qml harbour-applemusic`) printed:
  `PlayerPage.qml: Cannot assign to non-existent property "onNewWindow"`
  — `newWindow` in `QuickMozView` is a `Q_INVOKABLE` method, not a signal.
- **Attempted fix (`v0.1.3`)**: Removed `onNewWindow` (kept `window.open` fallback for Apple auth domains inside `framescript.js`) and called `WebEngine.notifyFirstUIInitialized()`.

### 3. `v0.1.3` → `v0.1.4`: Blank White Screen (`followItemGeometry`)
- **Issue**: `sailfish-qml` reported:
  `PlayerPage.qml: Cannot assign to non-existent property "followItemGeometry"`
  — although `followItemGeometryChanged` appeared in the `QuickMozView` moc string table, `followItemGeometry` was not a writable QML property.
- **Resolution (`v0.1.4`)**: Removed `followItemGeometry` and moved all optional Gecko tuning properties (`backgroundMediaEnabled`, `desktopMode`, `httpUserAgent`, `javascriptEnabled`, `chromeGestureEnabled`) into guarded runtime assignments (`typeof mozView[prop] !== "undefined"`).

### 4. `v0.1.4` → `v0.1.5`: `Unable to assign [undefined] to QWindow*` (`presentationWindow`)
- **Issue**: `PlayerPage.qml` now compiled and loaded, but logged:
  `PlayerPage.qml: Unable to assign [undefined] to QWindow*`
  on `presentationWindow: QuickWindow.Window.window` — the `Window.window` attached property was added in Qt 5.7, whereas Sailfish OS uses Qt 5.6.
- **Diagnosis**: Inspecting `/usr/share/sailfish-browser/shared/BrowserWindow.qml`, `CaptivePortalView.qml`, and `/usr/lib64/qt5/qml/Sailfish/Silica/ApplicationWindow.qml` showed that Silica's `ApplicationWindow` exposes the host `QWindow*` via `__quickWindow` / `_mainWindow`, and `BrowserWindow.qml` sets `_backgroundVisible: false` and `_opaque: false` when using a native window.
- **Resolution (`v0.1.5`)**: Bound `presentationWindow` via `Binding` to `app.__quickWindow` (with `_mainWindow` fallback) and configured `_backgroundVisible: false` and `_opaque: false`.

### 5. `v0.1.5` → `v0.1.6`: Black Screen Above NavBar (`viewInitialized` Never Fired)
- **Issue**: Zero QML errors — the Silica bottom NavBar and Settings page rendered properly, but the `QmlMozNativeView` area above it remained black and `onViewInitialized` never fired.
- **Diagnosis**:
  - Calling `WebEngine.runEmbedding()` without arguments defaults to `aDelay = -1` (blocking nested loop) instead of asynchronous startup `WebEngine.runEmbedding(0)`.
  - Without `Sailfish.WebView` performing C++ `WebEngine::initialize()`, EmbedLite also needed an explicit writable profile (`WebEngine.setProfile(StandardPaths.data)`) and the three EmbedLite component manifests registered (`/usr/lib64/mozembedlite/components/EmbedLiteJSComponents.manifest`, `chrome/EmbedLiteJSScripts.manifest`, `chrome/EmbedLiteOverrides.manifest`).
- **Resolution (`v0.1.6`)**: Configured `WebEngine.setProfile(StandardPaths.data)`, registered all three EmbedLite manifests, called `WebEngine.setIsAccelerated(true)` and `WebEngine.runEmbedding(0)`, and wired `WebEngine.onInitialized` to `mozView.processViewInitialization()`.

### 6. `v0.1.6` → `v0.1.7`: Stuck on `about:blank` (`load()` Argument Count)
- **Issue**: For the first time, `WebEngine initialized`, `EmbedLiteLayerManager`, `EmbedLiteWindowRenderer`, and `viewInitialized` all fired cleanly — but `mozView.load(initialTarget)` threw:
  `PlayerPage.qml: Error: Insufficient arguments`
  leaving the view on `about:blank`.
- **Diagnosis**: `QuickMozView::load(QString url, bool fromExternal)` requires two arguments.
- **Resolution (`v0.1.7`)**: Changed to `mozView.load(url, false)` with fallback to `mozView.url = url`.

### 7. `v0.1.7` → `v0.1.9`: Page Loaded in Memory, But Nothing Painted (`EGL_BAD_ACCESS 0x3002` vs. Transparent Viewport)
- **Observation in `v0.1.7`**:
  - Terminal logs confirmed `loaded https://music.apple.com/pl/home` and `https://idmsa.apple.com/appleauth/shld/v2/verify.js`.
  - `framescript.js` successfully read the DOM title (`"Apple Music - Web Player"`) and updated the QML bottom bar.
  - **However, the viewport above the bottom bar remained solid black**, while stderr flooded with hundreds of:
    `QWaylandGLContext::makeCurrent: eglError: 3002` (`EGL_BAD_ACCESS`).
- **Diagnosis**: `EGL_BAD_ACCESS (0x3002)` occurs when two threads try to make the same Wayland `EGLSurface` current simultaneously — Qt Quick's render thread (`QQuickView` / `__quickWindow`) and Gecko's `EmbedLiteWindowRenderer` compositor thread were both bound to `app.__quickWindow`.
- **Attempted fix (`v0.1.8` & `v0.1.9`)**:
  - Removed the `presentationWindow` binding (and restored standard opaque Silica window settings) to test if `QmlMozNativeView` would render via Qt Quick's SceneGraph texture instead.
  - Restored `WebEngine.setIsAccelerated(true)` in `v0.1.9` and cleared a stale profile lock left by an earlier `Ctrl+C`.
  - **Result**: `v0.1.9` booted with **zero `eglError: 3002`**, initialized `EmbedLiteLayerManager` and `EmbedLiteWindowRenderer`, loaded `https://music.apple.com/pl/home` and `idmsa.apple.com`, and updated the footer — **yet the `QmlMozNativeView` area remained completely transparent (nothing rendered on screen)**.
- **Root-cause conclusion**: In Sailfish OS 5 / Gecko 153 (`qtmozembed-qt5-2.0.6`), `QmlMozNativeView` does not paint into a Qt Quick SceneGraph texture at all; it **requires a dedicated native C++ `QWindow`** (`presentationWindow`) separate from Qt Quick's `QQuickView`. That separate native `QWindow` cannot be constructed from pure `sailfish-qml` (`noarch`) without compiling an `aarch64` C++ binary against `qtmozembed-qt5-devel` (and no Sailfish SDK / `aarch64` cross-toolchain was installed on the build machine).

### 8. `v0.2.0` (Final Working Architecture): Native `sailfish-captiveportal -sparse` Launcher
- **Discovery**: Inspecting `/usr/share/applications/sailfish-browser.desktop` on Callback 8020 revealed that the system's built-in Gecko 153 renderer is `/usr/bin/sailfish-captiveportal -sparse %U` — a native `aarch64` C++ binary that creates its own dedicated `nativeWindow` for `QmlMozNativeView` without any EGL conflict.
- **Verification**: Running `/usr/bin/sailfish-captiveportal -sparse https://music.apple.com/pl/home` on Callback 8020 immediately rendered Apple Music on screen with zero EGL errors and preserved the signed-in Apple ID session in `~/.local/share/org.sailfishos/browser-sparse/.mozilla/cookies.sqlite`.
- **Final decision (`v0.2.0`)**:
  - Replaced the `sailfish-qml` prototype with a clean `/usr/bin/harbour-applemusic` launcher invoking `/usr/bin/sailfish-captiveportal -sparse` (supporting optional `STOREFRONT`, `START_PATH`, `CUSTOM_URL`, and `ISOLATE_PROFILE` via `config.env`).
  - Declared `Sandboxing=Disabled` in `harbour-applemusic.desktop` so Sailjail does not block `/usr/share/sailfish-captiveportal` or persistent profile access, while keeping the app icon, desktop entry, and RPM dependencies (`sailfish-browser-sparse`, `sailfish-browser-common`, `qtmozembed-qt5`) 100% aligned with preinstalled Callback 8020 packages.
- **Future path for a custom Silica UI** → **Implemented in `v0.3.0` (Section 9 below)**.

### 9. `v0.2.0` → `v0.3.0`: Solving the 5-Second Flip-Close Suspension with a Native `aarch64` C++ + QML App
- **Issue in `v0.2.0`**: Closing the Callback 8020 clamshell flip stopped audio playback after **exactly 5 seconds**, even after adding Gecko `user.js` background-throttling prefs (`dom.timeout.enable_budget_timer_throttling = false`, `media.block-autoplay-until-in-foreground = false`).
- **Root-cause diagnosis**: Inspecting `/usr/share/sailfish-captiveportal/shared/ResourceController.qml` and `WebView.qml` revealed an upstream bug in `sailfish-captiveportal`:
  1. `screenBlanked` triggers `delayedSuspend` (`interval: 5000`) → `webPage.suspendView()` whenever `!audioActive`.
  2. `ResourceController.qml` checks `message === "media-decoder-info"` in `onRecvObserve`, but never calls `WebEngine.addObserver("media-decoder-info")` in `Component.onCompleted`.
  3. `ResourceController.qml` declares `property bool mediaPlaybackActive`, but nothing in `/usr/share/sailfish-captiveportal/` ever binds or sets it.
  4. `backgroundMediaEnabled` is never enabled anywhere in `/usr/share/sailfish-captiveportal/`.
  Because `audioActive` stayed `false` for HTML5/MSE/EME audio, `delayedSuspend` always called `suspendView()` 5 seconds after display blanking.
- **Resolution (`v0.3.0`)**: Built a true native **`aarch64` C++ + QML/Silica** application (`src/main.cpp`, `src/nativewindowhost.cpp`) mirroring `DeclarativeWebContainer`'s Wayland window setup (`QWindow` with `OpenGLSurface`, `BACKGROUND_VISIBLE=false`, `HAS_CHILD_WINDOWS=true`, first-frame EGL bootstrap, transparent transient `QQuickView`), combined with `Nemo.Policy` `Resource.AudioPlayback`, `WebEngine.addObserver("media-decoder-info")`, `backgroundMediaEnabled: true`, automatic `user.js` generation, and **no `suspendView()` on screen blank**. Cross-compiled for `aarch64` using `coderus/sailfishos-platform-sdk-aarch64:5.0.0.43` (`mb2`).
- **On-device verification (`v0.3.0` on Callback 8020)**: The native `aarch64` app renders Apple Music cleanly without `EGL_BAD_ACCESS (0x3002)` and resolves the 5-second flip-close suspension. However, playback on `music.apple.com` remains limited to unencrypted **30-second / 90-second previews** (e.g. 90 s on longer tracks) because `gecko-embedlite-qt5` on Sailfish OS does not ship Google's proprietary `libwidevinecdm.so` CDM for Linux `aarch64` required to decrypt full Widevine EME streams.
