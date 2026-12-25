#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
target=${1:-device}
case "$target" in
  device) options=(arch=arm64 metal=yes simulator=no optimize=size_extra) ;;
  debug) options=(arch=arm64 metal=yes simulator=no optimize=none) ;;
  simulator) options=(arch="$(uname -m)" metal=no simulator=yes optimize=none) ;;
  *) exit 2 ;;
esac
mkdir -p .cache/$target out
cache="$PWD/.cache/$target"
export GODOT_VERSION_STATUS=stable
cd .work/godot
scons -k -j${JOBS:-4} platform=ios target=editor "${options[@]}" vulkan=no opengl3=yes accesskit=no \
  module_mono_enabled=no module_camera_enabled=no module_openxr_enabled=no \
  cache_path="$cache" cache_limit=3 debug_symbols=no ccflags=-gline-tables-only
ls -lh bin/*.a
