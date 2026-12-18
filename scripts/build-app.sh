#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodebuild -project RemoteMedia.xcodeproj -scheme RemoteMedia -configuration Release -destination 'platform=macOS,arch=arm64' ARCHS=arm64 \
  -derivedDataPath .build-output/xcode build
print "Built $PWD/.build-output/xcode/Build/Products/Release/Remote Media.app"
