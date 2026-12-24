import 'dart:io';

import 'package:alhashidi/data/content.dart';
import 'package:alhashidi/services/shelf.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a book comes from its first place, and from the next one when the first fails', () async {
    HttpOverrides.global = null;
    final dir = await Directory.systemTemp.createTemp('shelf');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
    await Directory('${dir.path}/books').create();
    await File('${dir.path}/books/b03.pdf').writeAsBytes(List.filled(1965908, 1)); // the replaced edition
    await File('${dir.path}/books/b05.pdf').writeAsBytes(List.filled(2000, 1));

    final asked = <String>[];
    final server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((r) async {
      asked.add(r.uri.path);
      if (r.uri.path == '/good') r.response.add([...'%PDF'.codeUnits, ...List.filled(5000, 65)]);
      if (r.uri.path == '/page') r.response.write('<html>${'x' * 5000}</html>');
      if (r.uri.path == '/down') r.response.statusCode = 503;
      await r.response.close();
    });
    final h = 'http://127.0.0.1:${server.port}';
    Book book(String id, String u, List<String> v) => Book.from({'id': id, 't': id, 'u': u, 'v': v});

    final s = Shelf.I;
    await s.load();
    expect(s.has('b03'), false);
    expect(s.has('b05'), true);
    expect(await s.fetch(book('b01', '$h/good', ['$h/down'])), true);
    expect(asked, ['/good']);
    asked.clear();
    expect(await s.fetch(book('b02', '$h/down', ['$h/page', '$h/good'])), true);
    expect(asked, ['/down', '/page', '/good']);
    expect(await File(s.pathOf('b02')).length(), 5004);
    expect(await s.fetch(book('b04', '$h/down', ['$h/page'])), false);
    expect(s.has('b04'), false);
    await server.close();
    await dir.delete(recursive: true);
  });
}
