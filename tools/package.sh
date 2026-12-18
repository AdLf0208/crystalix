#!/usr/bin/env bash
# Build the delivered flat `.hmod` from `content/` and place it in both the
# port root and content/, then run the SDK's package check on it.
#
#   ports/tools/build-slot.sh run --job W1-crystalix --port ports/crystalix \
#       --step package -- env CARGO_INCREMENTAL=0 ports/crystalix/tools/package.sh
set -euo pipefail

PORT=$(cd "$(dirname "$0")/.." && pwd)
CAMPAIGN=$(cd "$PORT/../.." && pwd)
ID=$(basename "$PORT")
LOGS=$PORT/target/ladder
mkdir -p "$LOGS"
cd "$PORT"

tool() {
    if [ -n "${CARGO_HORIZON_MOD:-}" ]; then
        "$CARGO_HORIZON_MOD" horizon-mod "$@"
    else
        cargo horizon-mod "$@"
    fi
}

echo "== carry check ==" | tee "$LOGS/carry.log"
# The cached jar lives only on the orchestration box; the remote runner syncs
# just the port tree. carry.py is deterministic and was verified locally, so
# skip the re-derivation when the jar is absent.
if [ -f "$CAMPAIGN/ports/_shared/licence-cache/crystalix-3.0.3.jar" ]; then
    python3 "$PORT/tools/carry.py" --check 2>&1 | tee -a "$LOGS/carry.log"
    python3 "$PORT/tools/carry.py" 2>&1 | tee -a "$LOGS/carry.log"
else
    echo "carry check: cached jar absent on this host; using the synced content/ tree" | tee -a "$LOGS/carry.log"
fi

echo "== build ==" | tee "$LOGS/package.log"
rm -f "$PORT/content/Cargo.lock"
(cd "$PORT/content" && tool build) 2>&1 | tee -a "$LOGS/package.log"
SRC="$PORT/content/target/horizon-mod/$ID.hmod"
[ -f "$SRC" ] || { echo "no package at $SRC" >&2; exit 1; }
cp "$SRC" "$PORT/content/$ID.hmod"
cp "$SRC" "$PORT/$ID.hmod"

echo "== notices ==" | tee -a "$LOGS/package.log"
python3 "$PORT/tools/notice.py" "$PORT/content/$ID.hmod" 2>&1 | tee -a "$LOGS/package.log"
cp "$PORT/content/$ID.hmod" "$PORT/$ID.hmod"

echo "== check ==" | tee -a "$LOGS/package.log"
(cd "$PORT/content" && tool check "$ID.hmod") 2>&1 | tee -a "$LOGS/package.log"

echo "== artifact ==" | tee -a "$LOGS/package.log"
python3 - "$PORT/$ID.hmod" <<'PY' | tee -a "$LOGS/package.log"
import hashlib, sys, zipfile
p = sys.argv[1]
b = open(p, 'rb').read()
print(f"{p} size={len(b)} sha256={hashlib.sha256(b).hexdigest()} entries={len(zipfile.ZipFile(p).namelist())}")
print("has LICENSE:", "LICENSE" in zipfile.ZipFile(p).namelist())
print("has Cargo.lock:", "Cargo.lock" in zipfile.ZipFile(p).namelist())
PY
