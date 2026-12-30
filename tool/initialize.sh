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

# Install Mawadda's launcher icon on every generated Android project.
python3 - <<'PY'
from pathlib import Path

res = Path('android/app/src/main/res')
(res / 'drawable').mkdir(parents=True, exist_ok=True)
(res / 'mipmap-anydpi').mkdir(parents=True, exist_ok=True)
(res / 'mipmap-anydpi-v26').mkdir(parents=True, exist_ok=True)
(res / 'values').mkdir(parents=True, exist_ok=True)

foreground = """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#D8B85A"
        android:pathData="M54,83 C48,77 23,58 23,40 C23,27 39,20 50,31 L54,35 L58,31 C69,20 85,27 85,40 C85,58 60,77 54,83 Z"/>
    <path android:fillColor="#FFF9E8"
        android:pathData="M54,70 C48,64 36,55 36,44 C36,39 42,36 47,42 L54,49 L61,42 C66,36 72,39 72,44 C72,55 60,64 54,70 Z"/>
</vector>
"""
(res / 'drawable/ic_launcher_foreground.xml').write_text(foreground, encoding='utf-8')

adaptive = """<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/mawadda_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
"""
(res / 'mipmap-anydpi-v26/ic_launcher.xml').write_text(adaptive, encoding='utf-8')

legacy = """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="48dp" android:height="48dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#0F5132" android:pathData="M0,0h108v108h-108z"/>
    <path android:fillColor="#D8B85A"
        android:pathData="M54,83 C48,77 23,58 23,40 C23,27 39,20 50,31 L54,35 L58,31 C69,20 85,27 85,40 C85,58 60,77 54,83 Z"/>
    <path android:fillColor="#FFF9E8"
        android:pathData="M54,70 C48,64 36,55 36,44 C36,39 42,36 47,42 L54,49 L61,42 C66,36 72,39 72,44 C72,55 60,64 54,70 Z"/>
</vector>
"""
(res / 'mipmap-anydpi/ic_launcher.xml').write_text(legacy, encoding='utf-8')

colors = res / 'values/colors.xml'
existing = colors.read_text(encoding='utf-8') if colors.exists() else '<resources>\\n</resources>\\n'
if 'mawadda_launcher_background' not in existing:
    existing = existing.replace('</resources>', '    <color name="mawadda_launcher_background">#0F5132</color>\\n</resources>')
colors.write_text(existing, encoding='utf-8')

manifest = Path('android/app/src/main/AndroidManifest.xml')
text = manifest.read_text(encoding='utf-8')
if 'android:icon=' not in text:
    text = text.replace('<application', '<application android:icon="@mipmap/ic_launcher"', 1)
manifest.write_text(text, encoding='utf-8')
PY
