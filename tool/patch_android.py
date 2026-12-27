"""Prepares the generated Android project of «الشيخ فيصل الحاشدي»: its name, the network
permission, and the icon."""
import pathlib, re
from PIL import Image

m = pathlib.Path('android/app/src/main/AndroidManifest.xml')
s = m.read_text(encoding='utf-8')
s = re.sub(r'android:label="[^"]*"', 'android:label="الشيخ فيصل الحاشدي"', s, count=1)
if 'android.permission.INTERNET' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
# notices: the leave to show them (Android 13 on), their sign, and their channel
if 'POST_NOTIFICATIONS' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application', 1)
if 'default_notification_icon' not in s:
    s = s.replace('</application>', '''    <meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/ic_note"/>
        <meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="news"/>
    </application>''', 1)
# the links of the site, and alhashidi://…, open in the app; the app reads them itself
if 'alhashidi"/>' not in s:
    hosts = ''.join(f'<data android:host="{h}"/>' for h in ('faisalalhashidi.com', 'www.faisalalhashidi.com', 'alhashidi-books.www774475437.workers.dev'))
    s = s.replace('</activity>', f'''    <meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>
            <intent-filter android:autoVerify="true">
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="https"/>{hosts}<data android:pathPrefix="/k/"/><data android:pathPrefix="/d/"/>
            </intent-filter>
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="alhashidi"/>
            </intent-filter>
        </activity>''', 1)
m.write_text(s, encoding='utf-8')
r = pathlib.Path('android/app/src/main/res')
(r / 'drawable').mkdir(exist_ok=True)
(r / 'drawable/ic_note.xml').write_text('''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">
    <path android:fillColor="#FFFFFFFF" android:pathData="M11,6.2C9.4,5 7.2,4.5 4.2,4.5C3.5,4.5 3,5 3,5.7V17c0,0.7 0.5,1.2 1.2,1.2c2.9,0 5,0.5 6.8,1.8V6.2zM13,6.2V20c1.8,-1.300 3.900,-1.800 6.800,-1.800c0.700,0 1.200,-0.500 1.200,-1.200V5.700c0,-0.700 -0.500,-1.200 -1.200,-1.200C16.800,4.500 14.600,5 13,6.200z"/>
</vector>
''')
# what the notices' service needs to start by itself while the app is closed
(r / 'values/firebase.xml').write_text('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="google_app_id" translatable="false">1:271769637628:android:7ac5870cab022ac85e3d79</string>
    <string name="gcm_defaultSenderId" translatable="false">271769637628</string>
    <string name="google_api_key" translatable="false">AIzaSyCn1-ED-BdTmN6oOf80mrSGQU4KC8uXd_s</string>
    <string name="project_id" translatable="false">alhashidi-app</string>
    <string name="google_storage_bucket" translatable="false">alhashidi-app.firebasestorage.app</string>
</resources>
''')
act = next(pathlib.Path('android/app/src/main/kotlin').rglob('MainActivity.kt'))
act.write_text('''package com.abualathari.alhashidi

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 26) {
            val c = NotificationChannel("news", "الجديد من الشيخ", NotificationManager.IMPORTANCE_HIGH)
            c.description = "الكتب والدرر وجواب سؤالك"
            getSystemService(NotificationManager::class.java).createNotificationChannel(c)
        }
    }
}
''')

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
