#!/bin/bash
# Compiles the project for the Mac, without Xcode:  bash tools/mac/build_mac.sh <work folder> [config] [.yyp]
# GameMaker's own runner plays it; the last line says how to test it.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
W="${1:?work folder}"; CONFIG="${2:-Automation}"; YYP="${3:-$ROOT/source/GMAutomation_gml/GMAutomation.yyp}"
mkdir -p "$W"; W="$(cd "$W" && pwd)"
RT=$(ls -d /Users/Shared/GameMakerStudio2/Cache/runtimes/runtime-2024.14.* | sort -V | tail -1)
UF=$(dirname "$(ls -t "$HOME/Library/Application Support/GameMakerStudio2"/*/licence.plist | head -1)")
rm -rf "${W:?}/bin" "${W:?}/copy" "${W:?}/cache" "${W:?}/temp"; mkdir -p "$W/bin"; cp -R "$(dirname "$YYP")" "$W/copy"
(cd "$W/copy" && "$RT/bin/igor/osx/arm64/Igor" -j=4 "--project=$W/copy/$(basename "$YYP")" "--config=$CONFIG" "--rp=$RT" "--uf=$UF" "--cache=$W/cache" \
    "--temp=$W/temp" "--of=$W/bin/game.ios" "--tf=$W/bin/game.zip" -r=VM -- mac PackageZip > "$W/igor.log" 2>&1)
# Igor stops when it can't sign (over SSH the keychain is locked), but the game's file is there by then
[ -f "$W/bin/assets/game.ios" ] || { echo "BUILD FAILED"; grep -i error "$W/igor.log" | head -20; tail -3 "$W/igor.log"; exit 1; }
cp "$W"/bin/assets/* "$W/bin/"; rm -rf "$W/copy" "$W/cache" "$W/temp"
echo "built. Test it: python3 -m gmautomation test <tests> --game \"$RT/mac/YoYo Runner.app\" --args \"-game $W/bin/game.ios\""
