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
  final Set<String> _stopped = {};

  /// Files of an edition the sheikh has since replaced: the book is brought again in its new edition.
  static const _replaced = {'b03': 1965908};

  Future<void> load() async {
    if (kIsWeb) return;
    try {
      final base = await getApplicationSupportDirectory();
      _dir = Directory('${base.path}/books');
      if (!await _dir!.exists()) await _dir!.create(recursive: true);
      await for (final f in _dir!.list()) {
        final name = f.uri.pathSegments.last;
        if (name.endsWith('.pdf')) {
          final id = name.substring(0, name.length - 4);
          if (f is File && _replaced[id] != null && await f.length() == _replaced[id]) {
            await f.delete();
          } else {
            saved.add(id);
          }
        }
        if (name.endsWith('.part')) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  /// How much room the books take on the phone.
  Future<Map<String, int>> sizes() async {
    final out = <String, int>{};
    for (final id in saved) {
      try {
        out[id] = await File(pathOf(id)).length();
      } catch (_) {}
    }
    return out;
  }

  Directory? get place => _dir;
  String pathOf(String id) => '${_dir?.path}/$id.pdf';
  bool has(String id) => saved.contains(id);
  ValueNotifier<double>? progressOf(String id) => _running[id];

  /// Brings the book to the phone. The number it reports runs from 0 to 1. Returns whether it came whole.
  Future<bool> fetch(Book b) async {
    if (kIsWeb || _dir == null) return false;
    if (has(b.fileId)) return true;
    if (_running.containsKey(b.fileId)) return false;
    final note = ValueNotifier<double>(0);
    _running[b.fileId] = note;
    notifyListeners();
    final part = File('${_dir!.path}/${b.fileId}.part');
    var ok = false;
    try {
      for (final url in [b.url, ...b.spare]) {
        if (_stopped.contains(b.fileId)) break;
        note.value = 0;
        ok = await _bring(b, url, part, note);
        if (ok) break;
      }
    } finally {
      _stopped.remove(b.fileId);
      _running.remove(b.fileId);
      if (!ok) {
        try {
          if (await part.exists()) await part.delete();
        } catch (_) {}
      }
      notifyListeners();
    }
    return ok;
  }

  /// One try from one place.
  Future<bool> _bring(Book b, String url, File part, ValueNotifier<double> note) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    _clients[b.fileId] = client;
    try {
      Uri uri;
      try {
        uri = Uri.parse(Uri.encodeFull(Uri.decodeFull(url)));
      } catch (_) {
        uri = Uri.parse(url);
      }
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0 (Mobile) AppleWebKit/605.1.15 (KHTML, like Gecko) Safari/604.1');
      final res = await req.close().timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) return false;
      final whole = res.contentLength;
      final total = whole > 0 ? whole : (b.bytes > 0 ? b.bytes : 1);
      final sink = part.openWrite();
      var got = 0;
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 30))) {
          sink.add(chunk);
          got += chunk.length;
          note.value = (got / total).clamp(0.0, 1.0);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      // a real book file begins with these four letters; a page of words in its place is not kept
      final head = await part.openRead(0, 4).first;
      if (got <= 1000 || (whole > 0 && got != whole) || String.fromCharCodes(head) != '%PDF') return false;
      await part.rename(pathOf(b.fileId));
      saved.add(b.fileId);
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
      _clients.remove(b.fileId);
    }
  }

  void cancel(String id) {
    if (!_running.containsKey(id)) return;
    _stopped.add(id);
    _clients[id]?.close(force: true);
  }

  Future<void> remove(String id) async {
    try {
      final f = File(pathOf(id));
      if (await f.exists()) await f.delete();
    } catch (_) {}
    saved.remove(id);
    notifyListeners();
  }
}
