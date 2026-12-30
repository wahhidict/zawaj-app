#!/usr/bin/env bash
set -euo pipefail

if [[ ! -d android || ! -d ios ]]; then
  flutter create --platforms=android,ios --org com.mawadda --project-name zawaj_chat_app .
fi

python3 - <<'PY'
from pathlib import Path
import xml.etree.ElementTree as ET

manifest = Path('android/app/src/main/AndroidManifest.xml')
if not manifest.exists():
    raise SystemExit('AndroidManifest.xml was not generated')

text = manifest.read_text(encoding='utf-8')
text = text.replace('android:label="zawaj_chat_app"', 'android:label="مودة"')

permissions = [
    '    <uses-permission android:name="android.permission.INTERNET" />',
    '    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />',
]
for permission in permissions:
    permission_name = permission.split('"')[1]
    if permission_name not in text:
        text = text.replace('<application', permission + '\n    <application', 1)

ET.fromstring(text)
manifest.write_text(text, encoding='utf-8')

plist = Path('ios/Runner/Info.plist')
if plist.exists():
    text = plist.read_text(encoding='utf-8')
    text = text.replace(
        '<key>CFBundleDisplayName</key>\n\t<string>zawaj_chat_app</string>',
        '<key>CFBundleDisplayName</key>\n\t<string>مودة</string>',
    )
    if '<key>NSPhotoLibraryUsageDescription</key>' not in text:
        text = text.replace(
            '</dict>',
            '  <key>NSPhotoLibraryUsageDescription</key>\n'
            '  <string>نحتاج الوصول إلى صورك لاختيار صورة الملف الشخصي.</string>\n'
            '</dict>',
            1,
        )
    plist.write_text(text, encoding='utf-8')
PY

flutter pub get
