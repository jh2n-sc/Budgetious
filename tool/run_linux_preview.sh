#!/usr/bin/env bash
# Runs the iOS-sized Linux desktop preview of Budgetious.
# Build it first with: ./tool/build_linux_preview.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUNDLE="$REPO_ROOT/build/linux/x64/debug/bundle"

if [[ ! -x "$BUNDLE/budgetious" ]]; then
  echo "Preview binary not found. Run ./tool/build_linux_preview.sh first." >&2
  exit 1
fi

cd "$BUNDLE"
unset LD_LIBRARY_PATH || true
export GDK_BACKEND="${GDK_BACKEND:-wayland,x11}"
exec ./budgetious "$@"
