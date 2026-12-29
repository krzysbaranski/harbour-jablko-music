# Apple Music (`harbour-applemusic`) — Sailfish OS App

Dedykowana aplikacja dla **Sailfish OS 5 / Commodore Callback 8020** uruchamiająca **Apple Music** (`music.apple.com`) na natywnym silniku Gecko 153 (`sailfish-captiveportal -sparse`) z trwałym zapamiętywaniem sesji Apple ID i własną ikoną w menu aplikacji.

## Funkcje

- **Natywny renderer Gecko 153 (bez błędów EGL)**: Wykorzystuje wbudowany w Callback 8020 natywny renderer `sailfish-captiveportal -sparse` (z pełną obsługą ekranu 480×640, dotyku, klawiatury i dźwięku).
- **Trwałe zapamiętywanie sesji Apple ID**: Sesja, cookies i `localStorage` zapisują się w trwałym profilu Gecko (`~/.local/share/org.sailfishos/browser-sparse/.mozilla/cookies.sqlite`).
- **Opcjonalna konfiguracja** w `~/.local/share/harbour-applemusic/config.env`:
  ```sh
  STOREFRONT="pl"          # np. pl, us, gb, de
  START_PATH="home"        # np. home, library/recently-added, library/all-playlists, search
  ISOLATE_PROFILE="0"      # ustaw "1", aby użyć osobnego profilu wyłącznie dla Apple Music
  ```

## Instalacja na Commodore Callback 8020 / Sailfish OS

1. Prześlij `dist/harbour-applemusic-0.2.0-1.noarch.rpm` na telefon.
2. Zainstaluj pakiet:
   ```bash
   devel-su pkcon install-local harbour-applemusic-0.2.0-1.noarch.rpm
   ```
3. Uruchom **Apple Music** bezpośrednio z ekranu aplikacji (lub z terminala: `harbour-applemusic`).

## Budowanie i testy lokalne

```bash
python3 harbour-applemusic/scripts/generate_icons.py
python3 harbour-applemusic/scripts/build_rpm.py
python3 harbour-applemusic/tests/test_launcher.py
python3 harbour-applemusic/tests/test_rpm.py
```
