#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build-output/icon/remote-media.iconset
swift scripts/generate-icon.swift .build-output/icon/png
python3 - <<'PY'
from pathlib import Path
import shutil
root = Path('.build-output/icon')
for size in [16, 32, 128, 256, 512]:
    shutil.copyfile(root / f'png/{size}.png', root / f'remote-media.iconset/icon_{size}x{size}.png')
    shutil.copyfile(root / f'png/{size*2}.png', root / f'remote-media.iconset/icon_{size}x{size}@2x.png')
PY
iconutil -c icns .build-output/icon/remote-media.iconset -o packaging/remote-media.icns
