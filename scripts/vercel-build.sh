#!/usr/bin/env bash
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.3}"
FLUTTER_HOME="${FLUTTER_HOME:-${HOME}/.cache/flutter-sdk-${FLUTTER_VERSION}}"
CACHE_DIR="${HOME}/.cache"
ARCHIVE="${CACHE_DIR}/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"

if [[ ! -x "${FLUTTER_HOME}/bin/flutter" ]]; then
  mkdir -p "${CACHE_DIR}" "${FLUTTER_HOME}"
  curl --fail --location --retry 3 \
    "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
    --output "${ARCHIVE}"
  tar -xf "${ARCHIVE}" --directory "${FLUTTER_HOME}" --strip-components=1
  rm -f "${ARCHIVE}"
fi

export PATH="${FLUTTER_HOME}/bin:${PATH}"
export CI="${CI:-true}"
export FLUTTER_SUPPRESS_ANALYTICS=true

git config --global --add safe.directory "${FLUTTER_HOME}"

flutter --version
flutter pub get --enforce-lockfile
flutter build web --release --no-wasm-dry-run --base-href /

test -f build/web/index.html
