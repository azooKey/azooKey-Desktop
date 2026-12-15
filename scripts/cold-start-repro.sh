#!/bin/bash
# Mac 起動直後の「初回変換の遅さ」を、再起動せずに再現する。
#   1. テストをビルド (ビルド結果のキャッシュ影響を避けるため先に済ませる)
#   2. `sudo purge` でディスクキャッシュを破棄 (起動直後と同じ状態にする)
#   3. 新しいプロセスで初回変換の時間を計測
# 使い方: scripts/cold-start-repro.sh [zenzai|nozenzai|both] (既定 both)
# 閾値で失敗させたい場合: AZOOKEY_COLD_START_BUDGET_MS=300 scripts/cold-start-repro.sh
set -eu
cd "$(dirname "$0")/../Core"
mode="${1:-both}"

echo "== build tests =="
swift build --build-tests >/dev/null

run() {
    local zenzai="$1"
    echo "== purge disk cache =="
    sudo purge
    echo "== run (zenzai=$zenzai, cold) =="
    AZOOKEY_COLD_START=1 AZOOKEY_COLD_START_ZENZAI="$zenzai" \
        swift test --skip-build --filter firstConversionLatencyAfterColdStart 2>&1 | grep -E "cold-start|error|failed|passed" || true
    echo "== run again (zenzai=$zenzai, warm cache, new process) =="
    AZOOKEY_COLD_START=1 AZOOKEY_COLD_START_ZENZAI="$zenzai" \
        swift test --skip-build --filter firstConversionLatencyAfterColdStart 2>&1 | grep -E "cold-start|error|failed|passed" || true
}

case "$mode" in
    zenzai) run 1 ;;
    nozenzai) run 0 ;;
    both) run 0; run 1 ;;
    *) echo "usage: $0 [zenzai|nozenzai|both]"; exit 2 ;;
esac
