#!/usr/bin/env bash
# Build patched UxPlay (v1.73.7) with YouTube HLS MPEG-TS continuity fix,
# single-variant SDR HLS selection, generic HLS support, primary-monitor fullscreen,
# and optional landscape crop. Installs to ~/.local/bin/uxplay (no root required).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PATCH_FILE="$PLUGIN_DIR/patches/uxplay-omarchy.patch"
TARGET_BIN="${1:-$HOME/.local/bin/uxplay}"

# Exact immutable upstream commit for FDH2/UxPlay tag v1.73.7
UXPLAY_REPO="https://github.com/FDH2/UxPlay.git"
UXPLAY_COMMIT="df67c212a433cf6dda3676dd40c097900d24e645"

if [ ! -f "$PATCH_FILE" ]; then
  printf 'Patch file not found: %s\n' "$PATCH_FILE" >&2
  exit 1
fi

missing=()
for cmd in git cmake pkg-config; do
  command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
for pkg in gstreamer-1.0 gstreamer-video-1.0 gstreamer-app-1.0 libplist-2.0 openssl avahi-compat-libdns_sd; do
  if command -v pkg-config >/dev/null 2>&1 && ! pkg-config --exists "$pkg"; then
    missing+=("pkg:$pkg")
  fi
done

if [ "${#missing[@]}" -gt 0 ]; then
  printf 'Missing build dependencies: %s\n' "${missing[*]}" >&2
  printf 'Install them first on Arch/Omarchy, e.g.:\n' >&2
  printf '  pacman -S --needed base-devel cmake pkgconf openssl libplist avahi gstreamer gst-plugins-base gst-plugins-good gst-plugins-bad gst-libav\n' >&2
  exit 1
fi

WORK_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-airplay-receiver"
mkdir -p "$WORK_ROOT"
WORK_DIR="$(mktemp -d "$WORK_ROOT/uxplay-build.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

SRC_DIR="$WORK_DIR/UxPlay"
BUILD_DIR="$WORK_DIR/build"
mkdir -p "$(dirname "$TARGET_BIN")"

printf 'Cloning UxPlay at pinned commit %s...\n' "$UXPLAY_COMMIT"
git clone --filter=blob:none --no-checkout "$UXPLAY_REPO" "$SRC_DIR" \
  && git -C "$SRC_DIR" fetch --depth 1 origin df67c212a433cf6dda3676dd40c097900d24e645 \
  && git -C "$SRC_DIR" checkout --detach df67c212a433cf6dda3676dd40c097900d24e645 \
  && git -C "$SRC_DIR" apply "$PATCH_FILE" \
  && cmake -S "$SRC_DIR" -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Release -DNO_MARCH_NATIVE=ON \
  && cmake --build "$BUILD_DIR" -j"$(nproc)" \
  && install -Dm755 "$BUILD_DIR/uxplay" "$TARGET_BIN"

printf 'Installed patched UxPlay to %s\n' "$TARGET_BIN"
