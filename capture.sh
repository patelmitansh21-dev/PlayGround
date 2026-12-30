#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL to capture.}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to the evidence output directory.}"
[[ "$CAPTURE_URL" == http://* || "$CAPTURE_URL" == https://* ]] || { echo 'CAPTURE_URL must be an absolute HTTP(S) URL.' >&2; exit 1; }
/usr/bin/time -p mkdir -p "$CAPTURE_DIR"

# Runtime capture uses headed Chromium, waits for page rendering, saves desktop/mobile
# screenshots, and closes the browser it launched. Temporary navigation/browser errors
# are reported by the runtime with exit status 75.
export CAPTURE_STRICT=1
/usr/bin/time -p node "${RUNTIME_DIR:?}/scripts/default-capture.mjs"
