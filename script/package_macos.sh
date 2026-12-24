#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./script/build_and_run.sh --build
mkdir -p .build/disk
ditto ".build/Lumi Image Studio.app" ".build/disk/Lumi Image Studio.app"
ln -sfn /Applications .build/disk/Applications
hdiutil create -ov -srcfolder .build/disk -volname "Lumi Image Studio" -format UDZO .build/Lumi-macOS-arm64.dmg
hdiutil verify .build/Lumi-macOS-arm64.dmg
