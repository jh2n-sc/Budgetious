#!/usr/bin/env bash
# Builds the Linux desktop preview of Budgetious on Fedora without root.
#
# The app needs GTK3 development headers to compile, but installing system
# packages requires root. Instead this script downloads the *-devel RPMs with
# `dnf download`, unpacks them into ~/.cache/budgetious-desktop, and points
# pkg-config at them while still linking against the system runtime libraries.
# That keeps the build ABI-compatible with the system (no nix/system mixing).
#
# Usage: ./tool/build_linux_preview.sh
set -euo pipefail

CACHE="$HOME/.cache/budgetious-desktop"
PREFIX="$CACHE/fedora-devel"
PC_OUT="$CACHE/pc-fixed"
FLUTTER_BIN="$HOME/development/flutter/bin"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

export PATH="$FLUTTER_BIN:$PATH"

if [[ ! -x "$FLUTTER_BIN/flutter" ]]; then
  echo "Flutter SDK not found at $FLUTTER_BIN" >&2
  echo "Install it or update FLUTTER_BIN in this script." >&2
  exit 1
fi

download_devel_deps() {
  local rpm_dir="$CACHE/rpms"
  mkdir -p "$rpm_dir"
  if [[ -f "$rpm_dir/.complete" ]]; then
    return
  fi
  echo "Downloading GTK development RPMs (one-time)..."
  ( cd "$rpm_dir" && dnf download --forcearch=x86_64 --skip-unavailable --destdir . \
      gtk3-devel gdk-pixbuf2-devel pango-devel cairo-devel cairo-gobject-devel glib2-devel \
      libsecret-devel sysprof-devel zlib-devel libepoxy-devel wayland-devel \
      wayland-protocols-devel libxkbcommon-devel fontconfig-devel freetype-devel harfbuzz-devel \
      at-spi2-core-devel at-spi2-atk-devel atk-devel libXft-devel libX11-devel libXrandr-devel \
      libXcursor-devel libXi-devel libXinerama-devel libxcb-devel libselinux-devel libthai-devel \
      pcre2-devel gnutls-devel libtasn1-devel libdatrie-devel libcloudproviders-devel \
      fribidi-devel libpng-devel libxml2-devel pixman-devel dbus-devel glycin-devel \
      libmount-devel libblkid-devel >/dev/null 2>&1 )
  touch "$rpm_dir/.complete"
}

extract_rpms() {
  mkdir -p "$PREFIX"
  local rpm
  for rpm in "$CACHE"/rpms/*.x86_64.rpm; do
    [[ -e "$rpm" ]] || continue
    ( cd "$PREFIX" && rpm2cpio "$rpm" 2>/dev/null | cpio -idmu --quiet 2>/dev/null ) || true
  done

  # Stubs for private-only deps of gnutls so libsecret's .pc resolves.
  mkdir -p "$CACHE/stub-pc"
  local p
  for p in nettle hogweed libidn2 p11-kit-1 gmp; do
    printf 'Name: %s\nDescription: stub (private dep of gnutls)\nVersion: 99.0\nLibs:\nCflags:\n' "$p" \
      > "$CACHE/stub-pc/$p.pc"
  done

  # Link real system runtime libs next to the RPM-provided .so dev symlinks so
  # the linker and loader resolve to the system libraries.
  local dev base stem real
  for dev in "$PREFIX"/usr/lib64/*.so; do
    [[ -L "$dev" ]] || continue
    base="$(basename "$dev")"
    stem="${base%.so}"
    for real in /usr/lib64/"$stem".so.*; do
      [[ -e "$real" ]] && ln -sf "$real" "$PREFIX/usr/lib64/$(basename "$real")"
    done
  done
}

generate_pc_dir() {
  rm -rf "$PC_OUT"
  mkdir -p "$PC_OUT"
  local pc
  for pc in "$PREFIX"/usr/lib64/pkgconfig/*.pc "$PREFIX"/usr/share/pkgconfig/*.pc; do
    [[ -e "$pc" ]] || continue
    sed -e "s|^includedir=.*|includedir=$PREFIX/usr/include|" \
        -e "s|^libdir=.*|libdir=$PREFIX/usr/lib64|" \
        -e "s|^prefix=.*|prefix=/usr|" \
        "$pc" > "$PC_OUT/$(basename "$pc")"
  done
  cp "$CACHE"/stub-pc/*.pc "$PC_OUT"/ 2>/dev/null || true
}

if [[ ! -d "$PREFIX/usr/include/gtk-3.0" ]]; then
  download_devel_deps
  extract_rpms
fi
generate_pc_dir

export PKG_CONFIG_PATH="$PC_OUT"
unset PKG_CONFIG_SYSROOT_DIR || true
unset LD_LIBRARY_PATH || true
export CC=clang
export CXX=clang++
export CXXFLAGS="-Wno-deprecated-literal-operator"

cd "$REPO_ROOT"
mkdir -p build/native_assets/linux
flutter build linux --debug --no-pub
echo "Built: $REPO_ROOT/build/linux/x64/debug/bundle/budgetious"
