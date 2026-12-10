"""Codemagic par `flutter create` ke baad AndroidManifest mein zaroori settings jodta hai.

- Internet permission (release APK mein default nahi hoti)
- App ka naam (lib/config.dart ke appName se)
- http:// wali website bhi chal sake (usesCleartextTraffic)
"""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
manifest = root / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
config = root / "lib" / "config.dart"

if not manifest.exists():
    sys.exit(f"AndroidManifest nahi mila: {manifest}. Pehle `flutter create` chalayein.")

m = re.search(r"appName\s*=\s*'([^']*)'", config.read_text(encoding="utf-8"))
app_name = m.group(1) if m else "School App"
app_name_xml = (
    app_name.replace("&", "&amp;").replace('"', "&quot;").replace("<", "&lt;").replace(">", "&gt;")
)

xml = manifest.read_text(encoding="utf-8")

permissions = [
    "android.permission.INTERNET",
    "android.permission.ACCESS_NETWORK_STATE",
]
to_add = "".join(
    f'    <uses-permission android:name="{p}"/>\n' for p in permissions if p not in xml
)
if to_add:
    xml = re.sub(r"(\s*)<application", "\n" + to_add + r"\1<application", xml, count=1)

if re.search(r'android:label="[^"]*"', xml):
    xml = re.sub(r'android:label="[^"]*"', f'android:label="{app_name_xml}"', xml, count=1)
else:
    xml = xml.replace("<application", f'<application\n        android:label="{app_name_xml}"', 1)

if "usesCleartextTraffic" not in xml:
    xml = xml.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)

# WhatsApp / call / browser kholne ke liye (Android 11+ package visibility)
queries = """        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <intent>
            <action android:name="android.intent.action.DIAL" />
            <data android:scheme="tel" />
        </intent>
"""
if 'android:scheme="https"' not in xml:
    if "</queries>" in xml:
        xml = xml.replace("</queries>", queries + "    </queries>", 1)
    else:
        xml = xml.replace("</manifest>", "    <queries>\n" + queries + "    </queries>\n</manifest>", 1)

manifest.write_text(xml, encoding="utf-8")
print(f"Manifest patched. App name: {app_name}")
