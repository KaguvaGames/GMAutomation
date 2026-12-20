#!/bin/bash
# Builds the project for the iOS simulator:  bash tools/mac/build_simulator.sh <work folder> [config]
# Needs Xcode. Result: <work>/GMAutomation.app. Then, with a simulator booted:
#     python3 -m gmautomation test <tests> --game ios:<work>/GMAutomation.app
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
W="${1:?work folder}"; CONFIG="${2:-Automation}"; N=GMAutomation
mkdir -p "$W"; W="$(cd "$W" && pwd)"
RT=$(ls -d /Users/Shared/GameMakerStudio2/Cache/runtimes/runtime-2024.14.* | sort -V | tail -1)
UF=$(dirname "$(ls -t "$HOME/Library/Application Support/GameMakerStudio2"/*/licence.plist | head -1)")
for d in copy cache temp bin dd $N.app; do rm -rf "${W:?}/$d"; done
cp -R "$ROOT/source/GMAutomation_gml" "$W/copy"
(cd "$W/copy" && "$RT/bin/igor/osx/arm64/Igor" -j=4 "--project=$W/copy/$N.yyp" "--config=$CONFIG" "--rp=$RT" "--uf=$UF" "--cache=$W/cache" \
    "--temp=$W/temp" "--of=$W/bin/game.ios" "--tf=$W/bin/$N.ipa" -r=VM -- ios Package > "$W/igor.log" 2>&1)
X="$W/bin/$N"
[ -d "$X/$N.xcodeproj" ] || { echo "NO XCODE PROJECT"; grep -i error "$W/igor.log" | head; tail -3 "$W/igor.log"; exit 1; }
(cd "$X" && xcodebuild -project "$N.xcodeproj" -scheme "$N" -configuration Release -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
    -derivedDataPath "$W/dd" CODE_SIGNING_ALLOWED=NO IPHONEOS_DEPLOYMENT_TARGET=15.0 ARCHS=arm64 build > "$W/xcodebuild.log" 2>&1)
grep -q "BUILD SUCCEEDED" "$W/xcodebuild.log" || { echo "XCODEBUILD FAILED"; grep -E "error:|Undefined|referenced from" "$W/xcodebuild.log" | sort -u | head -20; exit 1; }
cp -R "$W/dd/Build/Products/Release-iphonesimulator/$N.app" "$W/"
# GameMaker 2024.14 has no UIScene support, and iOS 27 stops apps linked with its SDK that lack it: for tests, say SDK 18
B="$W/$N.app/$N"; vtool -set-build-version 7 15.0 18.0 -replace -output "$B.t" "$B" 2> /dev/null && mv "$B.t" "$B" && chmod +x "$B"
codesign --force --sign - "$W/$N.app" 2> /dev/null
for d in copy cache temp bin dd; do rm -rf "${W:?}/$d"; done
echo "built: $W/$N.app"
