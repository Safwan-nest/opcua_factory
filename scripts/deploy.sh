#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DEPLOY_DIR="$HOME/deploy/opcua_factory"
TARGET_BIN="$DEPLOY_DIR/factory_server"
TARGET_CFG="$DEPLOY_DIR/config.ini"
LOG_FILE="$DEPLOY_DIR/server.log"

stop_deployed_server() {
    if pgrep -f "^$TARGET_BIN" >/dev/null 2>&1; then
        echo "[DEPLOY] Stopping running deployed factory_server..."
        pkill -TERM -f "^$TARGET_BIN" || true
        for _ in $(seq 1 20); do
            if ! pgrep -f "^$TARGET_BIN" >/dev/null 2>&1; then
                return 0
            fi
            sleep 0.25
        done
        echo "[DEPLOY] Process did not exit on SIGTERM; sending SIGKILL..."
        pkill -KILL -f "^$TARGET_BIN" || true
        sleep 0.25
    fi
}

check_health() {
    sleep 2
    if ! pgrep -f "^$TARGET_BIN" >/dev/null 2>&1; then
        echo "[DEPLOY] Health check failed: factory_server process not running."
        return 1
    fi
    if command -v nc >/dev/null 2>&1; then
        if ! nc -zv -w 2 127.0.0.1 4840 >/dev/null 2>&1; then
            echo "[DEPLOY] Health check failed: port 4840 not accepting TCP connections."
            return 1
        fi
    else
        if ! (echo >/dev/tcp/127.0.0.1/4840) >/dev/null 2>&1; then
            echo "[DEPLOY] Health check failed: port 4840 not accepting TCP connections."
            return 1
        fi
    fi
    return 0
}

cd "$REPO_DIR"
mkdir -p "$DEPLOY_DIR"

echo "[DEPLOY] Building project..."
cmake -B build
cmake --build build

if [ -f "$TARGET_BIN" ]; then
    echo "[DEPLOY] Backing up existing factory_server to factory_server.prev..."
    cp -pf "$TARGET_BIN" "$DEPLOY_DIR/factory_server.prev"
fi
if [ -f "$TARGET_CFG" ]; then
    echo "[DEPLOY] Backing up existing config.ini to config.ini.prev..."
    cp -pf "$TARGET_CFG" "$DEPLOY_DIR/config.ini.prev"
fi

stop_deployed_server

echo "[DEPLOY] Installing factory_server and config.ini to $DEPLOY_DIR..."
cp -f "$REPO_DIR/build/factory_server" "$TARGET_BIN"
chmod +x "$TARGET_BIN"
cp -f "$REPO_DIR/config.ini" "$TARGET_CFG"

echo "[DEPLOY] Starting deployed factory_server in background..."
{
    echo "=== [DEPLOY] Starting factory_server ($(date -Iseconds)) ==="
} >> "$LOG_FILE"
(
    cd "$DEPLOY_DIR"
    nohup "$TARGET_BIN" </dev/null >>"$LOG_FILE" 2>&1 &
)

echo "[DEPLOY] Running post-deployment health check..."
if check_health; then
    echo "DEPLOY HEALTH CHECK: PASSED"
    exit 0
else
    echo "DEPLOY HEALTH CHECK: FAILED"
    echo "[DEPLOY] Invoking rollback script..."
    "$SCRIPT_DIR/rollback.sh" || true
    exit 1
fi
