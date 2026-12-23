"""Prepares the generated Android project of «الشيخ فيصل الحاشدي»: its name, the network
permission, and the icon."""
import pathlib, re
from PIL import Image

m = pathlib.Path('android/app/src/main/AndroidManifest.xml')
s = m.read_text(encoding='utf-8')
s = re.sub(r'android:label="[^"]*"', 'android:label="الشيخ فيصل الحاشدي"', s, count=1)
if 'android.permission.INTERNET' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
m.write_text(s, encoding='utf-8')

ic = Image.open('assets/images/icon.png').convert('RGB')
for d, px in (('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)):
    ic.resize((px, px), Image.LANCZOS).save(f'android/app/src/main/res/mipmap-{d}/ic_launcher.png')
# only the two kinds of processor that phones have; the one for emulators is left out, to keep the file small
g = pathlib.Path('android/app/build.gradle.kts')
t = g.read_text(encoding='utf-8')
if 'abiFilters' not in t:
    t = t.replace('versionName = flutter.versionName', 'versionName = flutter.versionName\n        ndk { abiFilters += listOf("armeabi-v7a", "arm64-v8a") }', 1)
    g.write_text(t, encoding='utf-8')
# the app's own machine code is pressed inside the file, so the file to send and download is about half the size
t = g.read_text(encoding='utf-8')
if 'useLegacyPackaging' not in t:
    t = t.replace('android {', 'android {\n    packaging { jniLibs { useLegacyPackaging = true } }', 1)
    g.write_text(t, encoding='utf-8')
print('android patched')
