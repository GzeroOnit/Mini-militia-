#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
rev=$(cat GODOT_REV)
mkdir -p .work
archive=.work/$rev.tar.gz
if ! test -f "$archive"; then
  curl --retry 3 -fLSs "https://codeload.github.com/godotengine/godot/tar.gz/$rev" -o "$archive.part"
  mv "$archive.part" "$archive"
fi
echo "e607e9985e1c201bc9cdc1aec8a120f0c3f53b9603f1f828e2b748534a2471ef  $archive" | shasum -a 256 -c -
# Re-extract to an empty directory, preserving the external SCons object cache.
if [ -d .work/godot ]; then mv .work/godot ".work/previous-$(date +%s)"; fi
mkdir .work/godot
tar xzf "$archive" --strip-components=1 -C .work/godot
# Only consume Godot engine patches from the same owner's iOS port.
# Keep MIT notices and verify both trees before modifying the build directory.
port=254582383016c242fe3fd55d3e79da78ad4c9a28
if ! test -f ".work/$port.tar.gz"; then
  curl -fsSL --retry 3 "https://codeload.github.com/GzeroOnit/Podot/tar.gz/$port" -o ".work/$port.tar.gz.part"
  mv ".work/$port.tar.gz.part" ".work/$port.tar.gz"
fi
echo "42276e3b205d5c196af382da021240401063746fa3212ade312a240cd727a380  .work/$port.tar.gz" | shasum -a 256 -c -
mkdir -p ".work/$port"
tar xzf ".work/$port.tar.gz" --strip-components=1 -C ".work/$port"
(
  cd .work/godot
  for patch in "../$port"/patches/000[1-4]*.patch; do
    GIT_CEILING_DIRECTORIES="$(dirname "$PWD")" git apply --no-index "$patch"
  done
)
python3 patches/harbor.py .work/godot
python3 input/apply.py .work/godot
python3 patches/play.py .work/godot
