#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
triple=arm64-apple-ios17.0
link=(-lc++ -lz -Xlinker -ObjC -Xlinker -dead_strip -Xlinker -rpath -Xlinker @executable_path/Frameworks)
case "${1:-}" in
  device|debug) sdk=iphoneos; suffix=""; link+=(-Xlinker -weak_framework -Xlinker MetalFX) ;;
  simulator) sdk=iphonesimulator; triple+=-simulator; suffix=.simulator ;;
  *) exit 2 ;;
esac
engine=.work/godot
lib=$engine/bin/libgodot.ios.editor.arm64$suffix.a
test -s "$lib" || { ls "$engine/bin"; exit 1; }
sysroot=$(xcrun --sdk "$sdk" --show-sdk-path)
app=out/Harbor.app
mkdir -p out
rm -rf "$app" out/Harbor.app.dSYM
mkdir "$app"
for framework in Foundation UIKit SwiftUI QuartzCore Metal OpenGLES AVFoundation AVFAudio AudioToolbox CoreAudio CoreMIDI CoreMotion CoreHaptics CoreText CoreGraphics CoreVideo CoreMedia GameController UniformTypeIdentifiers Security PhotosUI Photos; do
  link+=(-framework "$framework")
done
xcrun --sdk "$sdk" clang++ -target "$triple" -isysroot "$sysroot" -Os -c native/plugins.cpp -o out/plugins.o
xcrun --sdk "$sdk" swiftc -parse-as-library -target "$triple" -sdk "$sysroot" -Osize native/Link.swift out/plugins.o "$lib" -o "$app/Harbor" "${link[@]}"
python3 scripts/bundle.py "$app" "$sdk" "$(xcrun --sdk "$sdk" --show-sdk-version)"
cp native/icons/*.png "$engine"/{LICENSE.txt,COPYRIGHT.txt,AUTHORS.md} "$engine/misc/dist/apple_embedded_xcode/PrivacyInfo.xcprivacy" "$app/"
rsync -a --exclude=.godot Examples/Skyline "$app/"
printf 'APPL????' > "$app/PkgInfo"
xcrun dsymutil "$app/Harbor" -o "$app.dSYM"
xcrun dwarfdump --uuid "$app/Harbor" "$app.dSYM"
if [[ $1 != debug ]]; then xcrun strip -S "$app/Harbor"; fi
otool -L "$app/Harbor" | tee out/dependencies.txt
if [[ $1 == simulator ]]; then
  codesign -f -s - --timestamp=none "$app"
  codesign --verify "$app"
  ditto -c -k --keepParent "$app" out/Simulator.zip
else
  if codesign -d "$app/Harbor" 2>/dev/null; then codesign --remove-signature "$app/Harbor"; fi
  (cd out; rm -rf Payload "Harbor-$1.ipa"; mkdir Payload; cp -R Harbor.app Payload; zip -qry "Harbor-$1.ipa" Payload)
  shasum -a 256 "out/Harbor-$1.ipa"
fi
python3 scripts/validate.py "$app" "$1"
ditto -c -k --keepParent "$app.dSYM" out/Harbor.dSYM.zip
