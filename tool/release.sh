#!/usr/bin/env bash
# Prepares, verifies, builds, and tags a Budgetious release.
#
# Examples:
#   ./tool/release.sh --check                           # run format, analyze, test
#   ./tool/release.sh --bump minor --check              # bump X.(Y+1).0+(N+1) and verify
#   ./tool/release.sh --version 1.1.0 --build-linux     # set 1.1.0 and build Linux tarball
#   ./tool/release.sh --build-linux --build-android     # build local artifacts for current version
#   ./tool/release.sh --tag                             # create annotated git tag v<version>
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PUBSPEC="$REPO_ROOT/pubspec.yaml"
FLUTTER_BIN="${FLUTTER_BIN:-$HOME/development/flutter/bin}"

if [[ -d "$FLUTTER_BIN" ]]; then
  export PATH="$FLUTTER_BIN:$PATH"
fi

usage() {
  cat <<'EOF'
Usage: ./tool/release.sh [options]

Options:
  --bump <major|minor|patch>  Bump pubspec.yaml version and increment +build
  --version <X.Y.Z[+N]>       Set explicit pubspec.yaml version (auto-increments +build if omitted)
  --check                     Run dart format check, flutter analyze, and flutter test
  --build-linux               Build Linux release bundle and package dist/budgetious-v<ver>-linux-x64.tar.gz
  --build-android             Build Android release APK into dist/budgetious-v<ver>-android.apk
  --tag                       Create annotated git tag v<X.Y.Z> (requires clean working tree)
  --dry-run                   Print planned actions without modifying files, building, or tagging
  -h, --help                  Show this help message
EOF
}

BUMP=""
EXPLICIT_VERSION=""
DO_CHECK=false
DO_BUILD_LINUX=false
DO_BUILD_ANDROID=false
DO_TAG=false
DRY_RUN=false

if [[ $# -eq 0 ]]; then
  usage
  exit 0
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --bump)
      BUMP="${2:-}"
      shift 2
      ;;
    --version)
      EXPLICIT_VERSION="${2:-}"
      shift 2
      ;;
    --check)
      DO_CHECK=true
      shift
      ;;
    --build-linux)
      DO_BUILD_LINUX=true
      shift
      ;;
    --build-android)
      DO_BUILD_ANDROID=true
      shift
      ;;
    --tag)
      DO_TAG=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -n "$BUMP" && -n "$EXPLICIT_VERSION" ]]; then
  echo "Use either --bump or --version, not both." >&2
  exit 1
fi

read_pubspec_version() {
  sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+(\+[0-9]+)?)[[:space:]]*$/\1/p' "$PUBSPEC" | head -n 1
}

CURRENT_FULL="$(read_pubspec_version)"
if [[ -z "$CURRENT_FULL" ]]; then
  echo "Could not parse version from $PUBSPEC" >&2
  exit 1
fi

CURRENT_SEMVER="${CURRENT_FULL%%+*}"
if [[ "$CURRENT_FULL" == *+* ]]; then
  CURRENT_BUILD="${CURRENT_FULL##*+}"
else
  CURRENT_BUILD=0
fi

IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT_SEMVER"
TARGET_SEMVER="$CURRENT_SEMVER"
TARGET_BUILD="$CURRENT_BUILD"

if [[ -n "$BUMP" ]]; then
  case "$BUMP" in
    major)
      TARGET_SEMVER="$((MAJOR + 1)).0.0"
      TARGET_BUILD="$((CURRENT_BUILD + 1))"
      ;;
    minor)
      TARGET_SEMVER="${MAJOR}.$((MINOR + 1)).0"
      TARGET_BUILD="$((CURRENT_BUILD + 1))"
      ;;
    patch)
      TARGET_SEMVER="${MAJOR}.${MINOR}.$((PATCH + 1))"
      TARGET_BUILD="$((CURRENT_BUILD + 1))"
      ;;
    *)
      echo "Invalid --bump value '$BUMP' (expected major, minor, or patch)." >&2
      exit 1
      ;;
  esac
elif [[ -n "$EXPLICIT_VERSION" ]]; then
  if [[ "$EXPLICIT_VERSION" =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)$ ]]; then
    TARGET_SEMVER="${BASH_REMATCH[1]}"
    TARGET_BUILD="${BASH_REMATCH[2]}"
  elif [[ "$EXPLICIT_VERSION" =~ ^([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
    TARGET_SEMVER="${BASH_REMATCH[1]}"
    TARGET_BUILD="$((CURRENT_BUILD + 1))"
  else
    echo "Invalid --version '$EXPLICIT_VERSION' (expected X.Y.Z or X.Y.Z+N)." >&2
    exit 1
  fi
fi

TARGET_FULL="${TARGET_SEMVER}+${TARGET_BUILD}"
TAG_NAME="v${TARGET_SEMVER}"

echo "Current version : $CURRENT_FULL"
echo "Target version  : $TARGET_FULL (tag: $TAG_NAME)"

cd "$REPO_ROOT"

if [[ "$TARGET_FULL" != "$CURRENT_FULL" ]]; then
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[dry-run] Would update $PUBSPEC: version: $CURRENT_FULL -> version: $TARGET_FULL"
  else
    sed -i -E "s/^version:[[:space:]]*.*$/version: ${TARGET_FULL}/" "$PUBSPEC"
    echo "Updated $PUBSPEC to version: $TARGET_FULL"
    if command -v flutter >/dev/null 2>&1; then
      flutter pub get
    fi
  fi
fi

if [[ "$DO_CHECK" == "true" ]]; then
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[dry-run] Would run: dart format --set-exit-if-changed lib test"
    echo "[dry-run] Would run: flutter analyze --no-fatal-infos"
    echo "[dry-run] Would run: flutter test"
  else
    dart format --set-exit-if-changed lib test
    flutter analyze --no-fatal-infos
    flutter test
  fi
fi

if [[ "$DO_BUILD_LINUX" == "true" ]]; then
  OUT_TAR="$REPO_ROOT/dist/budgetious-${TAG_NAME}-linux-x64.tar.gz"
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[dry-run] Would build Linux release and write $OUT_TAR"
  else
    CACHE="$HOME/.cache/budgetious-desktop"
    PC_OUT="$CACHE/pc-fixed"
    if [[ ! -d "$PC_OUT" ]]; then
      echo "Linux GTK3 cache not initialized; running ./tool/build_linux_preview.sh first..."
      "$REPO_ROOT/tool/build_linux_preview.sh"
    fi
    export PKG_CONFIG_PATH="$PC_OUT"
    unset PKG_CONFIG_SYSROOT_DIR || true
    unset LD_LIBRARY_PATH || true
    export CC=clang
    export CXX=clang++
    export CXXFLAGS="-Wno-deprecated-literal-operator"
    mkdir -p build/native_assets/linux dist
    flutter build linux --release
    tar -czf "$OUT_TAR" -C build/linux/x64/release bundle
    echo "Packaged: $OUT_TAR"
  fi
fi

if [[ "$DO_BUILD_ANDROID" == "true" ]]; then
  OUT_APK="$REPO_ROOT/dist/budgetious-${TAG_NAME}-android.apk"
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[dry-run] Would build Android release APK and write $OUT_APK"
  else
    mkdir -p dist
    flutter build apk --release
    cp build/app/outputs/flutter-apk/app-release.apk "$OUT_APK"
    echo "Packaged: $OUT_APK"
  fi
fi

if [[ "$DO_TAG" == "true" ]]; then
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[dry-run] Would verify clean git tree and create annotated tag $TAG_NAME"
  else
    if [[ -n "$(git status --porcelain)" ]]; then
      echo "Working tree has uncommitted changes. Commit them before running --tag." >&2
      exit 1
    fi
    if git rev-parse -q --verify "refs/tags/$TAG_NAME" >/dev/null; then
      echo "Tag $TAG_NAME already exists." >&2
      exit 1
    fi
    git tag -a "$TAG_NAME" -m "Release $TAG_NAME"
    echo "Created tag $TAG_NAME."
    echo "Push to trigger GitHub Actions release builds:"
    echo "  git push origin main --follow-tags"
  fi
fi
