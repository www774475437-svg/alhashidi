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
res = pathlib.Path('android/app/src/main/res')
for d, px in (('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)):
    ic.resize((px, px), Image.LANCZOS).save(res / f'mipmap-{d}/ic_launcher.png')
# on the newer phones the icon is cut to the phone's own shape: the gold mark stands in the middle of a
# larger burgundy square, so no shape cuts into it
fg = Image.open('tool/icon_fg.png').convert('RGB')
for d, px in (('mdpi', 108), ('hdpi', 162), ('xhdpi', 216), ('xxhdpi', 324), ('xxxhdpi', 432)):
    fg.resize((px, px), Image.LANCZOS).save(res / f'mipmap-{d}/ic_launcher_fg.png')
(res / 'mipmap-anydpi-v26').mkdir(exist_ok=True)
(res / 'mipmap-anydpi-v26/ic_launcher.xml').write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@mipmap/ic_launcher_fg"/>\n    <foreground android:drawable="@mipmap/ic_launcher_fg"/>\n</adaptive-icon>\n')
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
# the release key: kept outside the code, handed in by the build
import os
key, pw = os.environ.get('KEY_PATH'), os.environ.get('KEY_PASS')
t = g.read_text(encoding='utf-8')
if key and pw and 'signingConfigs {' not in t:
    t = t.replace('    buildTypes {', f'''    signingConfigs {{
        create("release") {{
            storeFile = file("{key}")
            storePassword = "{pw}"
            keyAlias = "alhashidi"
            keyPassword = "{pw}"
        }}
    }}

    buildTypes {{''', 1)
    t = t.replace('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = signingConfigs.getByName("release")')
    assert 'getByName("release")' in t, 'release signing not wired'
    g.write_text(t, encoding='utf-8')
    print('release signing wired')
print('android patched')
