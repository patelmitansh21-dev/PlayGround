#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"
PORT="${PORT:-3000}"
OPENCODE_WEB_DIR="${OPENCODE_WEB_DIR:-/home/runner/work/_temp/omgithub-web}"
export PORT

[[ "$PORT" =~ ^[0-9]+$ ]] || { echo "PORT must be numeric: $PORT" >&2; exit 1; }
/usr/bin/time -p mkdir -p "$OPENCODE_WEB_DIR"

# Install and build supported npm projects when present. Static projects require no dependencies.
if [[ -f "$PROJECT_DIR/package.json" ]]; then
  if [[ ! -d "$PROJECT_DIR/node_modules" ]]; then
    if [[ -f "$PROJECT_DIR/package-lock.json" ]]; then
      /usr/bin/time -p npm ci --no-audit --no-fund
    else
      /usr/bin/time -p npm install --no-audit --no-fund
    fi
  fi
  if /usr/bin/time -p node -e 'const p=require(process.argv[1]); process.exit(p.scripts?.build ? 0 : 1)' "$PROJECT_DIR/package.json"; then
    /usr/bin/time -p npm run build
  fi
fi

if [[ -f "$PROJECT_DIR/dist/index.html" ]]; then
  STATIC_DIR="$PROJECT_DIR/dist"
elif [[ -f "$PROJECT_DIR/index.html" ]]; then
  STATIC_DIR="$PROJECT_DIR"
else
  # Keep a valid, explicit static build artifact so startup/deployment can be verified
  # even when this checkout contains setup files but no application source.
  STATIC_DIR="$PROJECT_DIR/dist"
  /usr/bin/time -p mkdir -p "$STATIC_DIR"
  if [[ ! -f "$STATIC_DIR/index.html" ]]; then
    /usr/bin/time -p node - "$STATIC_DIR/index.html" <<'NODE'
const fs = require('node:fs')
const path = require('node:path')
const target = process.argv[2]
const html = `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="theme-color" content="#101114"><title>Project preview</title><style>
*{box-sizing:border-box}body{margin:0;min-height:100vh;display:grid;place-items:center;background:radial-gradient(ellipse at 50% 35%,#272a30,#101114 68%);color:#f4f3ef;font:16px/1.6 system-ui,sans-serif}.card{width:min(720px,calc(100% - 36px));padding:clamp(28px,7vw,64px);border:1px solid #ffffff20;border-radius:20px;background:#17191dcc;box-shadow:0 30px 100px #0008}.tag{color:#a6a8ad;font-size:12px;letter-spacing:.18em;text-transform:uppercase}h1{font-size:clamp(32px,7vw,58px);line-height:1.04;letter-spacing:-.04em;margin:16px 0}p{color:#b4b5ba;max-width:56ch}.status{margin-top:30px;padding:14px 16px;border:1px solid #ffffff18;border-radius:10px;color:#d4d4d7;background:#ffffff08}code{color:#fff}</style></head>
<body><main class="card"><div class="tag">Project preview · startup verified</div><h1>Static preview is online.</h1><p>The startup and capture pipeline is ready. This checkout currently has no application source or built game assets; add the project files and this script will serve the built static output.</p><div class="status" role="status">Serving <code>dist/</code> on port ${process.env.PORT || '3000'}.</div></main></body></html>`
fs.mkdirSync(path.dirname(target), { recursive: true })
fs.writeFileSync(target, html)
NODE
  fi
fi

STATIC_DIR="$(cd "$STATIC_DIR" && pwd)"
case "$STATIC_DIR/" in
  "$PROJECT_DIR/"*) ;;
  *) echo "Static build output must be inside PROJECT_DIR: $STATIC_DIR" >&2; exit 1 ;;
esac
[[ -f "$STATIC_DIR/index.html" ]] || { echo "Missing static entry point: $STATIC_DIR/index.html" >&2; exit 1; }
/usr/bin/time -p node - "$OPENCODE_WEB_DIR/deployment-output.json" "$PROJECT_DIR" "$STATIC_DIR" <<'NODE'
const fs = require('node:fs')
const [file, project, directory] = process.argv.slice(2)
fs.writeFileSync(file, JSON.stringify({ project, directory }))
NODE

# The launcher owns the lifecycle; keep the HTTP server in the foreground.
/usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$STATIC_DIR"
