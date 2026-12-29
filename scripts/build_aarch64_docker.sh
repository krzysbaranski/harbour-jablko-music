#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SDK_IMAGE="${SFOS_SDK_IMAGE:-coderus/sailfishos-platform-sdk-aarch64:5.0.0.43}"

mkdir -p "$ROOT_DIR/dist"

docker run --rm --privileged \
  -v "$ROOT_DIR:/share" \
  "$SDK_IMAGE" \
  /bin/bash -lc '
    set -euo pipefail
    TARGET="SailfishOS-5.0.0.43-aarch64"
    echo "Using Sailfish OS target: $TARGET"
    rm -rf /home/mersdk/build && mkdir -p /home/mersdk/build
    cp -a /share/. /home/mersdk/build/
    cd /home/mersdk/build
    mb2 -t "$TARGET" -s rpm/harbour-applemusic.spec build
    sudo cp -v RPMS/harbour-applemusic-*.aarch64.rpm /share/dist/
  '
