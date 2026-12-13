#!/usr/bin/env bash
set -Eeuo pipefail

readonly FLUTTER_VERSION="3.47.4"
readonly APP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly FLUTTER_APP="${APP_ROOT}/frontend/flutter_app"
readonly FLUTTER_ROOT="${HOME}/.cache/flutter-${FLUTTER_VERSION}"

fail() {
  printf 'Flutter Web deployment build failed: %s\n' "$*" >&2
  exit 1
}

if [[ -z "${LEXI_API_BASE_URL:-}" ]]; then
  fail "LEXI_API_BASE_URL is required; set it to the public HTTPS backend URL in Vercel."
fi

if [[ ! "${LEXI_API_BASE_URL}" =~ ^https://[^/[:space:]]+(/[^[:space:]]*)?$ ]]; then
  fail "LEXI_API_BASE_URL must be an absolute HTTPS URL."
fi

for command in curl tar; do
  command -v "${command}" >/dev/null 2>&1 ||
    fail "Required command '${command}' is not installed."
done

if [[ ! -x "${FLUTTER_ROOT}/bin/flutter" ]]; then
  archive="$(mktemp)"
  trap 'rm -f "${archive}"' EXIT
  mkdir -p "${FLUTTER_ROOT}"
  printf 'Downloading Flutter %s SDK...\n' "${FLUTTER_VERSION}"
  curl --fail --location --retry 3 \
    "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
    --output "${archive}"
  tar -xJf "${archive}" --strip-components=1 -C "${FLUTTER_ROOT}"
fi

readonly FLUTTER="${FLUTTER_ROOT}/bin/flutter"
"${FLUTTER}" --version | grep -q "^Flutter ${FLUTTER_VERSION} " ||
  fail "The installed Flutter SDK does not match pinned version ${FLUTTER_VERSION}."

export CI=true
export FLUTTER_SUPPRESS_ANALYTICS=true
"${FLUTTER}" config --no-analytics
"${FLUTTER}" precache --web

for asset in sqflite_sw.js sqlite3.wasm sqlite-assets.json; do
  [[ -s "${FLUTTER_APP}/web/${asset}" ]] ||
    fail "Required SQLite Web asset is missing: frontend/flutter_app/web/${asset}"
done

cd "${FLUTTER_APP}"
"${FLUTTER}" pub get
"${FLUTTER}" build web --release \
  --dart-define="LEXI_API_BASE_URL=${LEXI_API_BASE_URL}"

for asset in index.html flutter_bootstrap.js sqflite_sw.js sqlite3.wasm sqlite-assets.json; do
  [[ -s "build/web/${asset}" ]] ||
    fail "Expected build output is missing: frontend/flutter_app/build/web/${asset}"
done

printf 'Flutter Web release output ready: %s\n' "${FLUTTER_APP}/build/web"
