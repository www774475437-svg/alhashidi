import 'dart:io';

import 'package:alhashidi/data/content.dart';
import 'package:alhashidi/services/account.dart';
import 'package:alhashidi/services/bring.dart';
import 'package:alhashidi/services/live.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// With a service at hand: flutter test --dart-define=API=http://127.0.0.1:8799 --dart-define=SHEIKH=<his key>
const _key = String.fromEnvironment('SHEIKH');
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('the sheikh brings a book, and a reader likes one', () async {
    HttpOverrides.global = null;
    final dir = await Directory.systemTemp.createTemp('live');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
    SharedPreferences.setMockInitialValues({'acct_key': _key});
    await Content.I.load();
    await Account.I.load();
    await Account.I.refresh();
    expect(Account.I.isSheikh, true);
    await Live.I.load();
    await Live.I.refresh();
    final n = Content.I.books.length;

    final f = File('${dir.path}/k.pdf');
    await f.writeAsBytes([...'%PDF-1.4\n'.codeUnits, ...List.filled(Bring.part + 1234, 65)]);
    final up = Bring();
    final (id, e) = await up.run(Picked(f.path, 'k.pdf', await f.length(), 7, null), Uint8List.fromList([0xff, 0xd8, ...List.filled(300, 1)]));
    expect(e, null);
    expect(up.progress.value, 1);
    final r = await Account.I.call('POST', '/shelf', {'file': id, 't': 'تجربة الرفع', 'c': 'متفرقات', 'n': 7});
    expect(r.error, null);
    await Live.I.refresh();
    expect(Content.I.books.length, n + 1);
    final b = Content.I.books.first;
    expect([b.title, b.pages, b.bytes], ['تجربة الرفع', 7, await f.length()]);
    expect(await File('${dir.path}/lib.json').exists(), true);
    expect((await Account.I.call('DELETE', '/shelf/${b.id}')).ok, true);
    await Live.I.refresh();
    expect(Content.I.books.length, n);

    final was = Live.I.likesOf('b09'), on = Live.I.mine.contains('b09');
    expect(await Live.I.toggleLike('b09'), null);
    expect([Live.I.likesOf('b09'), Live.I.mine.contains('b09')], [was + (on ? -1 : 1), !on]);
    await Live.I.toggleLike('b09');
    expect(Live.I.likesOf('b09'), was);

    final w = await Live.I.wordsOf(Content.I.byId['b79']!);
    expect(w!.length, 86);
    expect(await File('${dir.path}/words/b79.gz').exists(), true);
  }, skip: _key.isEmpty);
}
