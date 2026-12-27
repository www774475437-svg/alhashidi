import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

import 'account.dart';

/// A book's file the sheikh chose from his phone: how many pages it has, and its first page for a cover.
class Picked {
  final String path, name;
  final int bytes, pages;
  final Uint8List? cover;
  const Picked(this.path, this.name, this.bytes, this.pages, this.cover);

  /// Null when it does not open as a book.
  static Future<Picked?> open(String path, String name) async {
    PdfDocument? d;
    try {
      final f = File(path);
      final head = await f.openRead(0, 4).first;
      if (String.fromCharCodes(head) != '%PDF') return null;
      d = await PdfDocument.openFile(path);
      final p = await d.getPage(1);
      final img = await p.render(width: 760, height: 760 * p.height / p.width, format: PdfPageImageFormat.jpeg, backgroundColor: '#FFFFFF', quality: 88);
      await p.close();
      return Picked(path, name, await f.length(), d.pagesCount, img?.bytes);
    } catch (_) {
      return null;
    } finally {
      await d?.close();
    }
  }

  /// A picture he chose for the cover, brought to a fitting size whatever its kind was.
  static Future<Uint8List?> picture(Uint8List raw) async {
    try {
      final c = await ui.instantiateImageCodec(raw, targetWidth: 760);
      final f = await c.getNextFrame();
      final b = await f.image.toByteData(format: ui.ImageByteFormat.png);
      f.image.dispose();
      return b?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}

/// Brings a file to the store in parts of 8 MB. A part that did not arrive is sent again by itself, so a weak
/// network does not lose the whole book.
class Bring {
  static const part = 8 * 1048576;
  final ValueNotifier<double> progress = ValueNotifier(0);
  bool stopped = false;

  Future<(Map<String, dynamic>?, String?)> _send(String method, String path, List<int> body, String type) async {
    String why = 'تعذّر الاتصال. تحقق من الشبكة ثم حاول.';
    for (var t = 0; t < 4 && !stopped; t++) {
      if (t > 0) await Future<void>.delayed(Duration(seconds: 2 * t));
      try {
        final r = http.Request(method, Uri.parse('$kApi/up/$path'))
          ..headers['x-key'] = Account.I.key ?? ''
          ..headers['content-type'] = type
          ..bodyBytes = body;
        final res = await http.Response.fromStream(await r.send().timeout(const Duration(minutes: 4)));
        final d = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        if (res.statusCode < 300) return (d, null);
        why = '${d['error'] ?? why}';
        if (res.statusCode < 500) return (null, why);
      } catch (_) {}
    }
    return (null, stopped ? 'أُوقف الرفع.' : why);
  }

  /// Returns the file's name in the store, or why it did not reach it.
  Future<(String?, String?)> run(Picked p, Uint8List? cover) async {
    final leave = await Account.I.call('POST', '/shelf/up');
    if (!leave.ok) return (null, leave.error);
    final id = '${leave.data!['id']}';
    final (s, e) = await _send('POST', '$id/start', const [], 'application/json');
    if (s == null) return (null, e);
    final up = Uri.encodeQueryComponent('${s['up']}');
    final f = await File(p.path).open();
    final parts = <Map<String, dynamic>>[];
    try {
      for (var at = 0, n = 1; at < p.bytes; at += part, n++) {
        if (stopped) return (null, 'أُوقف الرفع.');
        await f.setPosition(at);
        final (d, e) = await _send('PUT', '$id/part?n=$n&up=$up', await f.read(math.min(part, p.bytes - at)), 'application/octet-stream');
        if (d == null) return (null, e);
        parts.add({'n': n, 'etag': d['etag']});
        progress.value = math.min(1, (at + part) / p.bytes) * 0.97;
      }
    } finally {
      await f.close();
    }
    final (d, e2) = await _send('POST', '$id/done?up=$up', utf8.encode(jsonEncode({'parts': parts})), 'application/json');
    if (d == null) return (null, e2);
    if (cover != null) {
      final (c, e3) = await _send('PUT', '$id/cover', cover, 'application/octet-stream');
      if (c == null) return (null, e3);
    }
    progress.value = 1;
    return (id, null);
  }
}
