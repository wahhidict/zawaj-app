#!/usr/bin/env bash
set -euo pipefail

if [[ ! -d android || ! -d ios ]]; then
  flutter create --platforms=android,ios --org com.mawadda --project-name zawaj_chat_app .
fi

python3 - <<'PY'
from pathlib import Path

manifest = Path('android/app/src/main/AndroidManifest.xml')
if manifest.exists():
    text = manifest.read_text(encoding='utf-8')
    text = text.replace('android:label="zawaj_chat_app"', 'android:label="مودة"')

    # Release builds must explicitly declare network access in the main manifest.
    # Do not rely on permissions contributed by debug/profile manifests.
    permissions = [
        '    <uses-permission android:name="android.permission.INTERNET" />',
        '    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />',
    ]
    for permission in permissions:
        if permission not in text:
            text = text.replace('<application', permission + '\\n    <application', 1)

    manifest.write_text(text, encoding='utf-8')

plist = Path('ios/Runner/Info.plist')
if plist.exists():
    text = plist.read_text(encoding='utf-8')
    text = text.replace('<key>CFBundleDisplayName</key>\\n\\t<string>zawaj_chat_app</string>', '<key>CFBundleDisplayName</key>\\n\\t<string>مودة</string>')
    if '<key>NSPhotoLibraryUsageDescription</key>' not in text:
        marker = '</dict>'
        permission = '  <key>NSPhotoLibraryUsageDescription</key>\\n  <string>نحتاج الوصول إلى صورك لاختيار صورة الملف الشخصي.</string>\\n'
        text = text.replace(marker, permission + marker, 1)
    plist.write_text(text, encoding='utf-8')
PY

flutter pub get
