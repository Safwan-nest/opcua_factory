#!/usr/bin/env bash
set -euo pipefail

DEPLOY_DIR="$HOME/deploy/opcua_factory"
TARGET_BIN="$DEPLOY_DIR/factory_server"
TARGET_CFG="$DEPLOY_DIR/config.ini"
PREV_BIN="$DEPLOY_DIR/factory_server.prev"
PREV_CFG="$DEPLOY_DIR/config.ini.prev"
LOG_FILE="$DEPLOY_DIR/server.log"

stop_deployed_server() {
    if pgrep -f "^$TARGET_BIN" >/dev/null 2>&1; then
        echo "[ROLLBACK] Stopping running deployed factory_server..."
        pkill -TERM -f "^$TARGET_BIN" || true
        for _ in $(seq 1 20); do
            if ! pgrep -f "^$TARGET_BIN" >/dev/null 2>&1; then
                return 0
            fi
            sleep 0.25
        done
        echo "[ROLLBACK] Process did not exit on SIGTERM; sending SIGKILL..."
        pkill -KILL -f "^$TARGET_BIN" || true
        sleep 0.25
    fi
}

check_health() {
    sleep 2
    if ! pgrep -f "^$TARGET_BIN" >/dev/null 2>&1; then
        echo "[ROLLBACK] Health check failed: factory_server process not running."
        return 1
    fi
    if command -v nc >/dev/null 2>&1; then
        if ! nc -zv -w 2 127.0.0.1 4840 >/dev/null 2>&1; then
            echo "[ROLLBACK] Health check failed: port 4840 not accepting TCP connections."
            return 1
        fi
    else
        if ! (echo >/dev/tcp/127.0.0.1/4840) >/dev/null 2>&1; then
            echo "[ROLLBACK] Health check failed: port 4840 not accepting TCP connections."
            return 1
        fi
    fi
    return 0
}

stop_deployed_server

if [ ! -f "$PREV_BIN" ]; then
    echo "[ROLLBACK] Error: $PREV_BIN not found; cannot roll back."
    echo "ROLLBACK HEALTH CHECK: FAILED"
    exit 1
fi

echo "[ROLLBACK] Restoring factory_server.prev to $TARGET_BIN..."
cp -pf "$PREV_BIN" "$TARGET_BIN"
chmod +x "$TARGET_BIN"

if [ -f "$PREV_CFG" ]; then
    echo "[ROLLBACK] Restoring config.ini.prev to $TARGET_CFG..."
    cp -pf "$PREV_CFG" "$TARGET_CFG"
fi

echo "[ROLLBACK] Restarting restored factory_server in background..."
{
    echo "=== [ROLLBACK] Restarting factory_server ($(date -Iseconds)) ==="
} >> "$LOG_FILE"
(
    cd "$DEPLOY_DIR"
    nohup "$TARGET_BIN" </dev/null >>"$LOG_FILE" 2>&1 &
)

echo "[ROLLBACK] Running post-rollback health check..."
if check_health; then
    echo "ROLLBACK HEALTH CHECK: PASSED"
    exit 0
else
    echo "ROLLBACK HEALTH CHECK: FAILED"
    exit 1
fi
