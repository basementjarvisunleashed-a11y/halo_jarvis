#!/usr/bin/env bash
# Halo Jarvis turnkey gateway installer for macOS.
# Idempotent: re-running preserves your bridge token, refreshes the one-time
# pairing code, and restarts only the gateway process this script manages.
set -euo pipefail

MOCK=0
NO_START=0
NO_SERVE=0
ROTATE_TOKEN=0
CHECK_ONLY=0
PORT="${HALO_GATEWAY_PORT:-8765}"
UNSLOTH_URL="${UNSLOTH_BASE_URL:-http://127.0.0.1:8888/v1}"

usage() {
  cat <<'EOF'
Usage: install-macos.sh [options]
  --mock            Run with a mock model (proves wiring, no Unsloth needed)
  --no-start        Install/configure only, do not start the gateway
  --no-serve        Skip Tailscale Serve setup
  --rotate-token    Generate a new bridge token (phones must re-pair)
  --check-only      Check prerequisites and exit
  --port N          Gateway port (default 8765)
  --unsloth-url URL Unsloth base URL (default http://127.0.0.1:8888/v1)
  -h, --help        Show this help
Environment: UNSLOTH_API_KEY may be set before running; otherwise you are
prompted (hidden input) when a terminal is available. Never commit it.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --mock) MOCK=1 ;;
    --no-start) NO_START=1 ;;
    --no-serve) NO_SERVE=1 ;;
    --rotate-token) ROTATE_TOKEN=1 ;;
    --check-only) CHECK_ONLY=1 ;;
    --port) PORT="$2"; shift ;;
    --unsloth-url) UNSLOTH_URL="$2"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
GATEWAY_DIR="$REPO_ROOT/services/acer-gateway"
STATE_DIR="${HALO_JARVIS_HOME:-$HOME/.halo-jarvis}"
ENV_FILE="$STATE_DIR/gateway.env"
PID_FILE="$STATE_DIR/gateway.pid"
LOG_FILE="$STATE_DIR/gateway.log"

say() { printf '%s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[ -f "$GATEWAY_DIR/run_gateway.py" ] || die "Gateway not found at $GATEWAY_DIR. Run this from a cloned halo_jarvis repo."

PYTHON_BIN=""
for candidate in python3 python; do
  if command -v "$candidate" >/dev/null 2>&1; then
    if "$candidate" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null; then
      PYTHON_BIN="$(command -v "$candidate")"
      break
    fi
  fi
done
[ -n "$PYTHON_BIN" ] || die "Python 3.10+ not found. Install it (brew install python@3.12, or python.org) and re-run."
say "Python: $PYTHON_BIN ($("$PYTHON_BIN" --version 2>&1))"

TAILSCALE_BIN=""
if command -v tailscale >/dev/null 2>&1; then
  TAILSCALE_BIN="$(command -v tailscale)"
elif [ -x "/Applications/Tailscale.app/Contents/MacOS/Tailscale" ]; then
  TAILSCALE_BIN="/Applications/Tailscale.app/Contents/MacOS/Tailscale"
fi
if [ -n "$TAILSCALE_BIN" ]; then
  say "Tailscale: $TAILSCALE_BIN"
else
  warn "Tailscale not found. Install it from https://tailscale.com/download (or the Mac App Store) and sign in on this Mac and your phone. The gateway still runs on loopback."
fi

# Unsloth reachability is a warning, not a blocker: mock mode and later
# Unsloth startup are both valid day-one paths.
if [ "$MOCK" -eq 0 ]; then
  if "$PYTHON_BIN" - "$UNSLOTH_URL" <<'PY' 2>/dev/null
import sys, urllib.request
url = sys.argv[1].rstrip("/") + "/models"
try:
    urllib.request.urlopen(url, timeout=3)
except urllib.error.HTTPError:
    pass  # 401/403 still proves the server is up; key may be required.
except Exception:
    raise SystemExit(1)
PY
  then
    say "Unsloth: reachable at $UNSLOTH_URL"
  else
    warn "Unsloth not reachable at $UNSLOTH_URL. Start Unsloth, load a model, create an API key (Settings -> API), or re-run with --mock to prove wiring first."
  fi
fi

if [ "$CHECK_ONLY" -eq 1 ]; then
  say "Prerequisite check complete."
  exit 0
fi

mkdir -p "$STATE_DIR"
chmod 700 "$STATE_DIR" 2>/dev/null || true
touch "$ENV_FILE"
chmod 600 "$ENV_FILE" 2>/dev/null || true

get_env() {
  # Print value of KEY from ENV_FILE, or nothing.
  sed -n "s/^$1=//p" "$ENV_FILE" | tail -n 1
}

set_env() {
  # set_env KEY VALUE -- replace or append, preserving other lines.
  local key="$1" value="$2" tmp
  tmp="$(mktemp "$STATE_DIR/.env.XXXXXX")"
  grep -v "^${key}=" "$ENV_FILE" > "$tmp" || true
  printf '%s=%s\n' "$key" "$value" >> "$tmp"
  chmod 600 "$tmp" 2>/dev/null || true
  mv "$tmp" "$ENV_FILE"
}

BRIDGE_TOKEN="$(get_env HALO_BRIDGE_TOKEN)"
if [ -z "$BRIDGE_TOKEN" ] || [ "$ROTATE_TOKEN" -eq 1 ]; then
  BRIDGE_TOKEN="$("$PYTHON_BIN" -c 'import secrets; print(secrets.token_urlsafe(32))')"
  set_env HALO_BRIDGE_TOKEN "$BRIDGE_TOKEN"
  say "Bridge token: generated and stored in $ENV_FILE (never printed)."
else
  say "Bridge token: preserved from $ENV_FILE."
fi

# Pairing codes are single-use per gateway start, so mint a fresh one on
# every installer run and restart the managed gateway below.
PAIRING_CODE="$("$PYTHON_BIN" -c 'import secrets; print(f"{secrets.randbelow(100000000):08d}")')"
set_env HALO_PAIRING_CODE "$PAIRING_CODE"

UNSLOTH_KEY="${UNSLOTH_API_KEY:-$(get_env UNSLOTH_API_KEY)}"
if [ "$MOCK" -eq 0 ] && [ -z "$UNSLOTH_KEY" ] && [ -t 0 ]; then
  printf 'Unsloth API key (Settings -> API; hidden, Enter to skip): '
  read -r -s UNSLOTH_KEY || UNSLOTH_KEY=""
  printf '\n'
fi
set_env UNSLOTH_API_KEY "$UNSLOTH_KEY"
set_env UNSLOTH_BASE_URL "$UNSLOTH_URL"
set_env HALO_GATEWAY_HOST "127.0.0.1"
set_env HALO_GATEWAY_PORT "$PORT"
set_env HALO_MOCK_MODEL "$MOCK"

if [ "$NO_START" -eq 1 ]; then
  say "Configured. Start later with:"
  say "  set -a; . \"$ENV_FILE\"; set +a; \"$PYTHON_BIN\" \"$GATEWAY_DIR/run_gateway.py\""
  say "Pairing code (valid for the next gateway start): $PAIRING_CODE"
  exit 0
fi

# Stop only a gateway this script previously started.
if [ -f "$PID_FILE" ]; then
  OLD_PID="$(cat "$PID_FILE" 2>/dev/null || true)"
  if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null; then
    kill "$OLD_PID" 2>/dev/null || true
    sleep 1
  fi
  rm -f "$PID_FILE"
fi

say "Starting gateway on 127.0.0.1:$PORT (log: $LOG_FILE) ..."
(
  set -a
  # shellcheck disable=SC1090
  . "$ENV_FILE"
  set +a
  cd "$GATEWAY_DIR"
  nohup "$PYTHON_BIN" run_gateway.py >> "$LOG_FILE" 2>&1 &
  echo "$!" > "$PID_FILE"
)

HEALTHY=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if "$PYTHON_BIN" - "$PORT" <<'PY' 2>/dev/null
import sys, urllib.request
urllib.request.urlopen(f"http://127.0.0.1:{sys.argv[1]}/health", timeout=2)
PY
  then
    HEALTHY=1
    break
  fi
  sleep 1
done
[ "$HEALTHY" -eq 1 ] || die "Gateway did not become healthy. Check $LOG_FILE"
say "Gateway healthy: http://127.0.0.1:$PORT/health"

GATEWAY_URL="http://127.0.0.1:$PORT"
if [ "$NO_SERVE" -eq 0 ] && [ -n "$TAILSCALE_BIN" ]; then
  say "Configuring Tailscale Serve (tailnet only, never Funnel) ..."
  if "$TAILSCALE_BIN" serve --bg --https=8443 "http://127.0.0.1:$PORT" >/dev/null 2>&1; then
    DNS_NAME="$("$TAILSCALE_BIN" status --json 2>/dev/null | "$PYTHON_BIN" -c 'import json,sys; print(json.load(sys.stdin).get("Self",{}).get("DNSName","").rstrip("."))' 2>/dev/null || true)"
    if [ -n "$DNS_NAME" ]; then
      GATEWAY_URL="https://$DNS_NAME:8443"
    fi
    say "Tailscale Serve: $GATEWAY_URL"
  else
    warn "Tailscale Serve setup failed (are you signed in? run: tailscale up). Then run:"
    warn "  "$TAILSCALE_BIN" serve --bg --https=8443 http://127.0.0.1:$PORT"
  fi
fi

cat <<EOF

Jarvis gateway is ready.

  Gateway URL (enter in phone app): $GATEWAY_URL
  Pairing code (one-time):          $PAIRING_CODE

Next steps:
  1. Install Tailscale on your phone, sign in to the same tailnet.
  2. Build/install the phone bridge: see apps/phone_bridge/README.md
     (iPhone needs Apple signing/TestFlight; Android can sideload.)
  3. In the app Settings, enter the gateway URL, tap Pair, enter the code.
  4. Pair your Halo glasses in the app, then ask by voice, text, or
     long-click the Halo button for a photo ask.
  5. No Unsloth key yet? Create one in Unsloth Settings -> API, then
     re-run this installer. Mock mode (--mock) proves wiring meanwhile.

Re-running this installer is safe: token preserved, fresh pairing code.
EOF
