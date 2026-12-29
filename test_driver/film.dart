// The one who films: a finger from outside the phone (adb), the phone's own screen recorder, and the app itself.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

final slow = int.parse(Platform.environment['SLOW'] ?? '1');
const out = 'film/out';
const api = 'http://127.0.0.1:8799';
const mail = 'sheikh@example.com';
late FlutterDriver d;
Process? _rec;
String _scene = '';
final _clock = Stopwatch();
final _said = <Map<String, dynamic>>[];

Future<String> adb(List<String> a) async => '${(await Process.run('adb', a, stdoutEncoding: utf8)).stdout}';
Future<void> real(num s) => Future<void>.delayed(Duration(milliseconds: (s * 1000).round()));
Future<void> wait(num s) => real(s * slow);
Future<dynamic> ear(Map<String, dynamic> m) async {
  for (var i = 0;; i++) {
    try {
      return jsonDecode(await d.requestData(jsonEncode(m)).timeout(const Duration(seconds: 15)));
    } on TimeoutException {
      print('  no answer from the app ($i) ${await adb(['shell', 'dumpsys window | grep mCurrentFocus'])}');
      if (i == 5) rethrow;
    }
  }
}

bool _off = false; // done without filming: what a scene needs before it

Future<void> roll(String name) async {
  if (_off) return;
  _scene = name;
  _said.clear();
  await adb(['shell', 'rm', '-f', '/sdcard/$name.mp4']);
  _rec = await Process.start('adb', ['shell', 'screenrecord', '--time-limit', '0', '--bit-rate', '6000000', '/sdcard/$name.mp4']);
  await real(1.5);
  _clock
    ..reset()
    ..start();
}

Future<void> cut() async {
  if (_off) return;
  await wait(1.5);
  _said.add({'at': _clock.elapsedMilliseconds / slow, 't': ''});
  await adb(['shell', 'pkill', '-INT', 'screenrecord']);
  await _rec?.exitCode.timeout(const Duration(seconds: 15), onTimeout: () => 0);
  await wait(1.5);
  await adb(['pull', '/sdcard/$_scene.mp4', '$out/$_scene.mp4']);
  File('$out/$_scene.json').writeAsStringSync(jsonEncode(_said));
}

/// The words written beside the picture from this moment, and time to read them.
Future<void> say(String t, [double s = 2.6]) async {
  if (_off) return;
  _said.add({'at': _clock.elapsedMilliseconds / slow, 't': t});
  print('  $t');
  await wait(s);
}

Future<Map?> find(String t, {bool part = false, double tries = 12, bool low = false}) async {
  for (var i = 0; i < tries * 2 * slow; i++) {
    final l = [for (final x in await ear({'do': 'find', 't': t, 'part': part}) as List) x as Map].where((x) => x['hit'] == true).toList();
    if (l.isNotEmpty) {
      if (low) l.sort((a, b) => (a['y'] as num).compareTo(b['y'] as num));
      return low ? l.last : l.first;
    }
    await real(0.5);
  }
  return null;
}

Future<void> press(num x, num y, [int ms = 130]) => adb(['shell', 'input', 'swipe', '${x.round()}', '${y.round()}', '${x.round() + 1}', '${y.round()}', '${ms * slow}']);
Future<void> drag(int dy) => adb(['shell', 'input', 'swipe', '360', '1000', '360', '${1000 - dy}', '${600 * slow}']);

Never lost(String t) => throw StateError('not on the screen: $t');

/// Touches a word; if it is lower on the page the page is moved up to it as a hand would.
Future<void> tap(String t, {bool part = false, bool low = false, bool seek = false, double after = 1.2, double dx = 0}) async {
  var p = await find(t, part: part, low: low, tries: seek ? 1.5 : 12);
  for (var i = 0; seek && i < 14 && (p == null || (p['y'] as num) > 1250); i++) {
    await drag(p == null ? 620 : 260);
    await wait(0.9);
    p = await find(t, part: part, low: low, tries: 0.5);
  }
  if (p == null) {
    print(jsonEncode(await ear({'do': 'all'})));
    lost(t);
  }
  await wait(0.25);
  // the page may still be coming in: the place is asked again just before the touch
  p = await find(t, part: part, low: low, tries: 2) ?? p;
  await press((p['x'] as num) + dx, p['y'] as num);
  await wait(after);
}

/// The switch that stands beside the words at this height.
Future<void> flip(num y) async {
  final l = [for (final x in await ear({'do': 'find', 't': '<switch>', 'part': false}) as List) x as Map].where((x) => x['hit'] == true).toList()
    ..sort((a, b) => ((a['y'] as num) - y).abs().compareTo(((b['y'] as num) - y).abs()));
  if (l.isEmpty) lost('a switch');
  await press(l.first['x'] as num, l.first['y'] as num);
}

Future<void> write(String t, {String from = '', int step = 1, int ms = 45}) async {
  final r = t.runes.toList();
  for (var i = step; i < r.length + step; i += step) {
    final ok = await ear({'do': 'type', 't': from + String.fromCharCodes(r.take(i))});
    if (ok != true) lost('field for "$t"');
    await wait(ms / 1000);
  }
  await wait(0.7);
}

Future<void> hideKeys() async {
  final s = await adb(['shell', 'dumpsys', 'input_method']);
  if (s.contains('mInputShown=true')) await adb(['shell', 'input', 'keyevent', '4']);
  await wait(0.9);
}

Future<void> back([double s = 1.3]) async {
  await adb(['shell', 'input', 'keyevent', '4']);
  await wait(s);
}

/// A word on a page of the phone itself, outside the app (choosing the file).
Future<bool> phone(String t, {double after = 1.5, int tries = 12}) async {
  for (var i = 0; i < tries; i++) {
    await adb(['shell', 'uiautomator', 'dump', '/sdcard/ui.xml']);
    final x = await adb(['shell', 'cat', '/sdcard/ui.xml']);
    for (final m in RegExp(r'<node [^>]*>').allMatches(x)) {
      final n = m[0]!;
      final has = RegExp(r'(?:text|content-desc)="([^"]*)"').allMatches(n).any((g) => g[1]!.contains(t));
      if (!has) continue;
      final b = RegExp(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"').firstMatch(n);
      if (b == null) continue;
      final v = [for (var k = 1; k < 5; k++) int.parse(b[k]!)];
      for (var k = 0; k < 5; k++) {
        await adb(['shell', 'input', 'tap', '${(v[0] + v[2]) ~/ 2}', '${(v[1] + v[3]) ~/ 2}']);
        await wait(after);
        if ((await adb(['shell', 'dumpsys window | grep mCurrentFocus'])).contains('alhashidi')) return true;
      }
      return false;
    }
    await wait(1);
  }
  await adb(['pull', '/sdcard/ui.xml', '$out/ui.xml']);
  return false;
}

Future<Map<String, dynamic>> call(String m, String p, [String? key, Map? body]) async {
  final c = HttpClient();
  final r = await c.openUrl(m, Uri.parse('$api/api$p'));
  r.headers.contentType = ContentType.json;
  if (key != null) r.headers.set('x-key', key);
  if (body != null) r.write(jsonEncode(body));
  final s = await r.close();
  final t = await utf8.decodeStream(s);
  c.close();
  if (s.statusCode >= 300) print('  service: $m $p ${s.statusCode} $t');
  return jsonDecode(t) as Map<String, dynamic>;
}

/// To where the main bar is open, so its places can be touched.
Future<void> home() async {
  Future<bool> bar() async => await find('المكتبة', low: true, tries: 0.5) != null && await find('الرئيسية', low: true, tries: 0.5) != null && await find('محفوظاتي', low: true, tries: 0.5) != null;
  for (var i = 0; i < 6; i++) {
    if (await bar()) return;
    await drag(-420); // the bar folds when the page goes down, and opens when it comes back
    await wait(0.8);
    if (await bar()) return;
    await back(1);
  }
}

Future<void> login() async {
  await roll('1_login');
  await say('افتح التطبيق، ثم اضغط «المزيد» في الأسفل');
  await tap('المزيد', low: true, after: 1.4);
  await say('اضغط «حسابي» في أعلى الصفحة');
  await tap('حسابي');
  await say('ثم «الدخول بالبريد»', 1.8);
  await tap('الدخول بالبريد', seek: true, after: 1.6);
  await say('اكتب بريدك هنا (هذا بريد للمثال فقط)', 1.6);
  await tap('البريد الإلكتروني', after: 1.4);
  await write(mail, ms: 60);
  await say('واختر كلمة مرور جديدة لهذا التطبيق، 6 أحرف فأكثر', 1.4);
  await tap('كلمة المرور');
  await write('example-only', ms: 70);
  await hideKeys();
  await say('في أول مرة اضغط «حساب جديد بهذا البريد»', 2.2);
  await tap('حساب جديد بهذا البريد', seek: true, after: 2);
  await say('تصلك الآن رسالة في بريدك. افتحها واضغط الرابط الذي فيها، ثم عد إلى التطبيق', 6.5);
  final h = HttpClient();
  await (await (await h.getUrl(Uri.parse('http://127.0.0.1:8798/confirm?email=$mail'))).close()).drain<void>();
  h.close();
  await say('بعد أن تضغط الرابط، اضغط «فعّلت بريدي»', 2.2);
  await tap('فعّلت بريدي', seek: true, after: 1);
  await say('عرفك التطبيق: أنت الشيخ', 4);
  await back();
  await back();
  await say('وتظهر لك «خانة الشيخ» في صفحة «المزيد»، ومنها كل شيء', 3.2);
  await home();
  await tap('خانة الشيخ', seek: true, after: 1.6);
  await say('لا تحتاج أن تدخل مرة أخرى على هذا الجوال', 3.4);
  await cut();
}

Future<void> answers() async {
  await home();
  await tap('المزيد', low: true);
  await roll('2_answers');
  await say('لاستقبال الأسئلة: «المزيد» ثم «خانة الشيخ»', 2.6);
  await tap('خانة الشيخ', seek: true, after: 1.6);
  await say('انزل إلى «استقبال الأسئلة» وافتح المفتاح، مرة واحدة', 1.6);
  var p = await find('استقبال الأسئلة', tries: 0.5);
  for (var i = 0; i < 12 && (p == null || (p['y'] as num) > 1000); i++) {
    await drag(420);
    await wait(0.8);
    p = await find('استقبال الأسئلة', tries: 0.5);
  }
  if (p == null) lost('استقبال الأسئلة');
  await wait(0.6);
  final sub = await find('مغلق: لا يظهر للقرّاء', tries: 1);
  if (sub != null) await flip(p['y'] as num);
  await wait(1);
  await say('وتستطيع إغلاقه متى شئت', 2.4);
  // two readers ask, from their own phones
  for (final (n, q, c) in const [
    ('أم عبد الله', 'كيف أعوّد أولادي على الصلاة؟', 'الأسرة'),
    ('أبو أنس', 'أحسن الله إليكم، ما أول كتاب لكم يبدأ به طالب العلم؟', 'طلب العلم'),
  ]) {
    final k = '${(await call('POST', '/hello', null, {'name': n}))['key']}';
    await call('POST', '/q', k, {'text': q, 'ch': c});
  }
  await back();
  await say('أسئلة الناس تجدها في «اسأل الشيخ» في الشريط الأسفل', 2.4);
  await home();
  await tap('اسأل الشيخ', low: true, after: 2.2);
  await say('اسحب الصفحة إلى أسفل فيظهر الجديد', 1.2);
  await adb(['shell', 'input', 'swipe', '360', '520', '360', '1230', '${900 * slow}']);
  if (await find('ما أول كتاب', part: true, tries: 8) == null) lost('the questions');
  await wait(1.6);
  await say('اضغط على السؤال لتجيب عنه', 2.2);
  await tap('ما أول كتاب', part: true, after: 1.8);
  await say('اكتب جوابك هنا', 1.2);
  await tap('اكتب الجواب هنا', after: 1.3);
  await write('ابدأ بكتاب «طريقنا للقلوب»، وفقك الله.', ms: 55);
  await hideKeys();
  await say('إن أردت أن ينتفع به الناس فافتح هذا المفتاح، ولا يظهر اسم السائل', 2);
  final s = await find('انشره لينتفع به الناس');
  if (s == null) lost('انشره');
  await flip(s['y'] as num);
  await wait(2.2);
  await say('ثم اضغط «أرسل الجواب»', 1.8);
  await tap('أرسل الجواب', seek: true, after: 0.8);
  await say('وصل الجواب إلى السائل', 3);
  await tap('أُجيبت', after: 1.4);
  await say('وما أجبت عنه تجده في «أُجيبت»، وتستطيع تعديله', 3.4);
  await cut();
}

Future<void> book(String key) async {
  await call('PUT', '/shelf/b09', key, {'t': 'أربعون حديثا في التوحيد', 'c': 'العقيدة والمنهج', 'shown': false});
  await home();
  await tap('المزيد', low: true);
  await roll('3_book');
  await say('لإضافة كتاب: «المزيد» ثم «خانة الشيخ»', 2.4);
  await tap('خانة الشيخ', seek: true, after: 1.6);
  await say('اضغط «أضف كتابًا»', 1.6);
  await tap('أضف كتابًا', after: 1.5);
  await say('ثم «اختر ملف الكتاب»، ويكون ملف PDF محفوظًا في جوالك', 2.8);
  await tap('اختر ملف الكتاب (PDF)', after: 2.5);
  await say('اضغط على ملف الكتاب', 1.4);
  if (!await phone('أربعون حديث', after: 3.5)) lost('the file on the phone');
  await say('يأخذ التطبيق الغلاف من الصفحة الأولى، ويكتب الاسم من اسم الملف', 3.6);
  await drag(330);
  await wait(1);
  await say('اختر القسم المناسب', 1.5);
  await tap('العقيدة والمنهج', seek: true, after: 1.6);
  await say('ثم اضغط «أضف الكتاب»', 1.4);
  await tap('أضف الكتاب', seek: true, after: 1.4);
  await say('«انشر» يظهره عند الجميع', 2);
  await tap('انشر', after: 0.8);
  await say('أبقِ التطبيق مفتوحًا حتى يكتمل الرفع', 1.6);
  if (await find('النشر', tries: 40) == null) lost('the end of the upload');
  await say('أُضيف الكتاب', 2.4);
  await home();
  await tap('المكتبة', low: true, after: 1.6);
  await tap('كل الكتب', seek: true, after: 1.8);
  await say('وهذا الكتاب في المكتبة عند الجميع', 1);
  await tap('الأحدث', after: 1);
  await wait(3.4);
  await cut();
}

Future<void> quote() async {
  await home();
  await tap('المكتبة', low: true, after: 1);
  await roll('4_quote');
  await say('للاقتباس: افتح أي كتاب من «المكتبة»', 2);
  await tap('كل الكتب', seek: true, after: 1.8);
  await tap('أعمال القلوب', seek: true, after: 1.8);
  await tap('اقرأ الكتاب', part: true, seek: true, after: 1);
  await find('اقتباس من هذه الصفحة', tries: 40);
  await wait(1);
  await say('اذهب إلى الصفحة التي تريد', 1.6);
  await tap('اذهب إلى صفحة', after: 1.2);
  await write('43', ms: 200);
  await tap('اذهب', after: 2.6);
  await say('اضغط علامة الاقتباس أسفل الصفحة', 2.2);
  await tap('اقتباس من هذه الصفحة', after: 3);
  await say('ضع إصبعك على أول الكلام مطوّلًا، ثم اسحبه إلى آخره', 1.5);
  final w = await ear({'do': 'words', 'a': 'المحاسبة: نظر', 'z': 'على الزلل'}) as Map?;
  if (w == null) lost('the words of the page');
  String at(num x, num y) => '${x.round()} ${y.round()}';
  final x1 = w['x1'] as num, y1 = w['y1'] as num, x2 = w['x2'] as num, y2 = w['y2'] as num;
  final s = StringBuffer('input motionevent DOWN ${at(x1 - 12, y1)}; sleep ${0.9 * slow}; ');
  for (var i = 1; i <= 24; i++) {
    s.write('input motionevent MOVE ${at(x1 - 12 + (x2 + 6 - x1 + 12) * i / 24, y1 + (y2 - y1) * i / 24)}; ');
  }
  s.write('sleep 0.3; input motionevent UP ${at(x2 + 6, y2)}');
  await adb(['shell', '$s']);
  await wait(1.2);
  print('  chosen: ${await ear({'do': 'words', 'a': 'المحاسبة: نظر', 'z': 'على الزلل'})}');
  await say('ثم اضغط «اقتبس المحدَّد»', 2);
  await tap('اقتبس المحدَّد', after: 2);
  await say('راجع النص، وصحّح ما أخطأت فيه القراءة الآلية', 1.8);
  await tap('النص كما هو في الكتاب', after: 1.5);
  final now = '${await ear({'do': 'read'})}';
  const right = 'المحاسبة: نظر العبد في نفسه، وتفقد أعماله، فيؤاخذها على التفريط، ويعاتبها على الزلل.';
  print('  was: $now');
  await ear({'do': 'type', 't': right});
  await wait(1.6);
  await hideKeys();
  await tap('عنوان (إن شئت)', after: 1.2);
  await write('المحاسبة', ms: 90);
  await hideKeys();
  await say('«انشر للجميع» يظهرها عند كل الناس، و«لنفسي فقط» يحفظها لك وحدك', 4);
  await tap('انشر للجميع', after: 1.4);
  await tap('انشر', after: 0.8);
  await say('نُشرت، واسم الكتاب ورقم الصفحة معها', 2.6);
  await home();
  await tap('الرئيسية', low: true, after: 2);
  await wait(1.5);
  await cut();
}

Future<void> main() async {
  Directory(out).createSync(recursive: true);
  d = await FlutterDriver.connect(printCommunication: false);
  await wait(5);
  final only = (Platform.environment['SCENES'] ?? '1234');
  var bad = 0;
  Future<void> take(String n, Future<void> Function() f) async {
    if (!only.contains(n)) return;
    print('scene $n');
    try {
      await f();
    } catch (e) {
      bad++;
      print('scene $n stopped: $e');
      try {
        await adb(['shell', 'screencap', '-p', '/sdcard/x.png']);
        await adb(['pull', '/sdcard/x.png', '$out/stopped_$n.png']);
        await cut();
      } catch (_) {}
    }
  }

  if (only.contains('1')) {
    await take('1', login);
  } else {
    _off = true;
    await login();
    _off = false;
  }
  await take('2', answers);
  print('ready for the rest');
  // the service's own hand, to put the old printing of the example book away first
  final t = only.contains('3') ? await signIn() : '';
  await take('3', () => book(t));
  await take('4', quote);
  await d.close();
  exit(bad == 0 ? 0 : 1);
}

/// The example sheikh's key, from a second phone of his.
Future<String> signIn() async {
  final c = HttpClient();
  final r = await c.postUrl(Uri.parse('http://127.0.0.1:8798/v1/accounts:signInWithPassword?key=test'));
  r.headers.contentType = ContentType.json;
  final b = utf8.encode(jsonEncode({'email': mail, 'password': 'example-only'}));
  r.contentLength = b.length;
  r.add(b);
  final a = jsonDecode(await utf8.decodeStream(await r.close())) as Map;
  c.close();
  final k = '${(await call('POST', '/hello', null, {'name': ''}))['key']}';
  final m = await call('POST', '/mail', k, {'idToken': a['idToken']});
  return '${m['key'] ?? k}';
}
