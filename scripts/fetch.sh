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
echo "a75e4296815bfd38d19ec52e6672f6085f3f1520559e7b108e93487794607a29  $archive" | shasum -a 256 -c -
# Re-extract to an empty directory, preserving the external SCons object cache.
if [ -d .work/godot ]; then mv .work/godot ".work/previous-$(date +%s)"; fi
mkdir .work/godot
tar xzf "$archive" --strip-components=1 -C .work/godot
