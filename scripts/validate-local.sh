#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/RoomWise_GitHub_Application_V1"
SITE_DIR="$APP_DIR/site"
PORT=8765
command -v node >/dev/null || { echo "Node.js is required."; exit 1; }
command -v python3 >/dev/null || { echo "Python 3 is required."; exit 1; }
command -v curl >/dev/null || { echo "curl is required."; exit 1; }
echo "== Unit tests =="
node --test "$APP_DIR/tests/logic.test.js"
echo "== JavaScript syntax checks =="
node --check "$SITE_DIR/logic.js"
node --check "$SITE_DIR/app.js"
echo "== Local HTTP smoke test =="
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$SITE_DIR" >/tmp/roomwise-http-smoke.log 2>&1 &
SERVER_PID=$!
cleanup() { kill "$SERVER_PID" >/dev/null 2>&1 || true; }
trap cleanup EXIT
READY=false
for attempt in $(seq 1 20); do
  if curl --fail --silent "http://127.0.0.1:$PORT/health.json" >/dev/null; then READY=true; break; fi
  sleep 1
done
if [[ "$READY" != "true" ]]; then cat /tmp/roomwise-http-smoke.log; echo "Local HTTP server did not become ready."; exit 1; fi
curl --fail --silent "http://127.0.0.1:$PORT/" >/dev/null
curl --fail --silent "http://127.0.0.1:$PORT/logic.js" | grep -q "RoomWise"
curl --fail --silent "http://127.0.0.1:$PORT/app.js" | grep -q "booking-form"
curl --fail --silent "http://127.0.0.1:$PORT/health.json" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d.get("status") == "ok" and d.get("application") == "RoomWise"'
curl --fail --silent "http://127.0.0.1:$PORT/version.json" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert "version" in d and "commit" in d'
echo "PASS: tests, syntax checks, homepage, health.json and version.json."
