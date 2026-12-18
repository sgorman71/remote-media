#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
swift build -c release
app="$PWD/.build-output/Remote Media.app"
mkdir -p "$app/Contents/MacOS"
cp .build/release/RemoteMedia "$app/Contents/MacOS/RemoteMedia"
cp packaging/info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
print "Built $app"
