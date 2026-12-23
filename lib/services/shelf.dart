import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../data/content.dart';

/// The books kept on the phone. A book is brought once from where it is published, then it is
/// read from the phone, inside the app, with or without a network.
class Shelf extends ChangeNotifier {
  Shelf._();
  static final Shelf I = Shelf._();

  Directory? _dir;
  final Set<String> saved = {};
  final Map<String, ValueNotifier<double>> _running = {};
  final Map<String, HttpClient> _clients = {};

  Future<void> load() async {
    if (kIsWeb) return;
    try {
      final base = await getApplicationSupportDirectory();
      _dir = Directory('${base.path}/books');
      if (!await _dir!.exists()) await _dir!.create(recursive: true);
      await for (final f in _dir!.list()) {
        final name = f.uri.pathSegments.last;
        if (name.endsWith('.pdf')) saved.add(name.substring(0, name.length - 4));
        if (name.endsWith('.part')) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  String pathOf(String id) => '${_dir?.path}/$id.pdf';
  bool has(String id) => saved.contains(id);
  ValueNotifier<double>? progressOf(String id) => _running[id];

  /// Brings the book to the phone. The number it reports runs from 0 to 1. Returns whether it came whole.
  Future<bool> fetch(Book b) async {
    if (kIsWeb || _dir == null) return false;
    if (has(b.id)) return true;
    if (_running.containsKey(b.id)) return false;
    final note = ValueNotifier<double>(0);
    _running[b.id] = note;
    notifyListeners();
    final part = File('${_dir!.path}/${b.id}.part');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
    _clients[b.id] = client;
    var ok = false;
    try {
      Uri uri;
      try {
        uri = Uri.parse(Uri.encodeFull(Uri.decodeFull(b.url)));
      } catch (_) {
        uri = Uri.parse(b.url);
      }
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0 (Mobile) AppleWebKit/605.1.15 (KHTML, like Gecko) Safari/604.1');
      final res = await req.close();
      if (res.statusCode == 200) {
        final total = res.contentLength > 0 ? res.contentLength : (b.bytes > 0 ? b.bytes : 1);
        final sink = part.openWrite();
        var got = 0;
        await for (final chunk in res) {
          sink.add(chunk);
          got += chunk.length;
          note.value = (got / total).clamp(0.0, 1.0);
        }
        await sink.flush();
        await sink.close();
        // a real book file begins with these four letters; a page of words in its place is not kept
        final head = await part.openRead(0, 4).first;
        if (got > 1000 && String.fromCharCodes(head) == '%PDF') {
          await part.rename(pathOf(b.id));
          saved.add(b.id);
          ok = true;
        }
      }
    } catch (_) {
      ok = false;
    } finally {
      client.close(force: true);
      _clients.remove(b.id);
      _running.remove(b.id);
      if (!ok) {
        try {
          if (await part.exists()) await part.delete();
        } catch (_) {}
      }
      notifyListeners();
    }
    return ok;
  }

  void cancel(String id) => _clients[id]?.close(force: true);

  Future<void> remove(String id) async {
    try {
      final f = File(pathOf(id));
      if (await f.exists()) await f.delete();
    } catch (_) {}
    saved.remove(id);
    notifyListeners();
  }
}
