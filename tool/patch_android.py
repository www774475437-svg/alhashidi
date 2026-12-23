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
print('android patched')
