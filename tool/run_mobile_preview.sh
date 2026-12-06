#!/usr/bin/env bash
# Runs the phone-sized mobile UI preview of Budgetious on Linux (no Android emulator).
# Build it first with: ./tool/build_linux_preview.sh (or pass --rebuild).
#
# Usage:
#   ./tool/run_mobile_preview.sh                 # 390x844 mobile UI preview
#   ./tool/run_mobile_preview.sh --size 320x640  # narrow-phone layout stress test
#   ./tool/run_mobile_preview.sh --rebuild       # rebuild Linux bundle before launching
#   ./tool/run_mobile_preview.sh --seed          # seed sample data before launching
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUNDLE="$REPO_ROOT/build/linux/x64/debug/bundle"
FLUTTER_BIN="${FLUTTER_BIN:-$HOME/development/flutter/bin}"

PREVIEW_SIZE="390x844"
REBUILD=0
SEED=0
EXTRA_ARGS=()

usage() {
  sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --size)
      PREVIEW_SIZE="${2:?--size requires WxH (e.g. 390x844)}"
      shift 2
      ;;
    --rebuild)
      REBUILD=1
      shift
      ;;
    --seed)
      SEED=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --)
      shift
      EXTRA_ARGS+=("$@")
      break
      ;;
    *)
      EXTRA_ARGS+=("$1")
      shift
      ;;
  esac
done

if [[ "$REBUILD" -eq 1 || ! -x "$BUNDLE/budgetious" ]]; then
  "$REPO_ROOT/tool/build_linux_preview.sh"
fi

if [[ "$SEED" -eq 1 ]]; then
  export PATH="$FLUTTER_BIN:$PATH"
  (cd "$REPO_ROOT" && dart run tool/seed_test_data.dart)
fi

cd "$BUNDLE"
unset LD_LIBRARY_PATH || true
export GDK_BACKEND="${GDK_BACKEND:-wayland,x11}"
export BUDGETIOUS_LAYOUT_MODE="mobile"
export BUDGETIOUS_PREVIEW_SIZE="$PREVIEW_SIZE"
exec ./budgetious "${EXTRA_ARGS[@]}"
