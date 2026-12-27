"""Prepares the generated iPhone project of «الشيخ فيصل الحاشدي»: name, bundle identifier
with the team, and the icon."""
import json, os, pathlib, plistlib, re
from PIL import Image

BID = 'com.abualathari.alhashidi'
ios = pathlib.Path('ios')
p = ios / 'Runner/Info.plist'
d = plistlib.loads(p.read_bytes())
d['CFBundleDisplayName'] = 'فيصل الحاشدي'
d['CFBundleName'] = 'Alhashidi'
d['CFBundleDevelopmentRegion'] = 'ar'
d['CFBundleLocalizations'] = ['ar']
d['ITSAppUsesNonExemptEncryption'] = False
d['LSApplicationQueriesSchemes'] = ['tg', 'https']
# the links alhashidi://k/b05 that the pages of the site open the app with
d['CFBundleURLTypes'] = [{'CFBundleTypeRole': 'Viewer', 'CFBundleURLName': BID, 'CFBundleURLSchemes': ['alhashidi']}]
d['FlutterDeepLinkingEnabled'] = False  # the app reads its links itself
d['NSPhotoLibraryUsageDescription'] = 'ليختار الشيخ صورة غلاف الكتاب الذي يضيفه.'
# the file chooser's library mentions these, so Apple asks for a word on each; the app itself never uses them
d['NSCameraUsageDescription'] = 'لا يستعمل التطبيق الكاميرا. تُختار صورة غلاف الكتاب من الصور المحفوظة.'
d['NSMicrophoneUsageDescription'] = 'لا يستعمل التطبيق الميكروفون ولا يسجل شيئًا.'
d['NSLocationWhenInUseUsageDescription'] = 'لا يستعمل التطبيق موقعك ولا يطلبه.'
p.write_bytes(plistlib.dumps(d))

pod = ios / 'Podfile'
if pod.exists():
    s = pod.read_text()
    s = re.sub(r"#?\s*platform :ios, '[\d.]+'", "platform :ios, '15.0'", s, count=1)
    pod.write_text(s)
pbx = ios / 'Runner.xcodeproj/project.pbxproj'
s = pbx.read_text()
s = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;', s)
team = os.environ.get('APPLE_TEAM_ID', '')
extra = ''
if team:
    extra += '\n\t\t\t\tDEVELOPMENT_TEAM = %s;' % team
prof = os.environ.get('PROFILE_NAME', '')
if team and prof and os.environ.get('SIGN_IN_BUILD') == '1':
    extra += '\n\t\t\t\tCODE_SIGN_STYLE = Manual;\n\t\t\t\t"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "Apple Distribution";\n\t\t\t\tPROVISIONING_PROFILE_SPECIFIER = "%s";' % prof
assert 'PRODUCT_BUNDLE_IDENTIFIER = %s;' % BID in s, 'bundle identifier not found'
s = s.replace('PRODUCT_BUNDLE_IDENTIFIER = %s;' % BID, 'PRODUCT_BUNDLE_IDENTIFIER = %s;%s' % (BID, extra))
s = re.sub(r'TARGETED_DEVICE_FAMILY = "[\d,]+";', 'TARGETED_DEVICE_FAMILY = "1,2";', s)
# notices, and the links of the site that open in the app
HOSTS = ['faisalalhashidi.com', 'www.faisalalhashidi.com', 'alhashidi-books.www774475437.workers.dev']
(ios / 'Runner/Runner.entitlements').write_bytes(plistlib.dumps({
    'aps-environment': 'production', 'com.apple.developer.associated-domains': ['applinks:' + h for h in HOSTS]}))
if 'CODE_SIGN_ENTITLEMENTS' not in s:
    s = s.replace('INFOPLIST_FILE = Runner/Info.plist;', 'INFOPLIST_FILE = Runner/Info.plist;\n\t\t\t\tCODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;')
assert s.count('CODE_SIGN_ENTITLEMENTS') >= 3, 'entitlements not wired'
pbx.write_text(s)
fw = ios / 'Flutter/AppFrameworkInfo.plist'
if fw.exists():
    t = fw.read_text()
    t = re.sub(r'(<key>MinimumOSVersion</key>\s*<string>)[0-9.]+(</string>)', r'\g<1>15.0\2', t)
    fw.write_text(t)

# the icon (the App Store allows no transparency)
big = Image.open('assets/images/icon.png').convert('RGB').resize((1024, 1024), Image.LANCZOS)
ic = ios / 'Runner/Assets.xcassets/AppIcon.appiconset'
for e in json.loads((ic / 'Contents.json').read_text())['images']:
    if 'filename' not in e:
        continue
    px = round(float(e['size'].split('x')[0]) * int(e['scale'][0]))
    big.resize((px, px), Image.LANCZOS).save(ic / e['filename'])
print('ios patched', 'team set' if team else 'no team')
