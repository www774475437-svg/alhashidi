import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/content.dart';
import 'account.dart';
import 'store.dart';

/// A line of «الجديد».
class News {
  final int id, at;
  final String kind, title, text, ref;
  News.from(Map m)
      : id = (m['id'] as num).toInt(),
        at = (m['at'] as num).toInt(),
        kind = '${m['kind']}',
        title = '${m['title']}',
        text = '${m['text'] ?? ''}',
        ref = '${m['ref'] ?? ''}';
}

/// A question and its answer that the sheikh published, with no name on it.
class Fatwa {
  final int id, at;
  final String q, a, ch;
  late final String key = norm('$q $a $ch');
  Fatwa.from(Map m)
      : id = (m['id'] as num).toInt(),
        at = (m['at'] as num).toInt(),
        q = '${m['q']}',
        a = '${m['a']}',
        ch = '${m['ch'] ?? ''}';
}

/// What changes after the app is on the phone: the books and durar the sheikh adds, the new printings, the
/// likes, the published answers and «الجديد». The last copy stays on the phone, so it opens with no network.
class Live extends ChangeNotifier {
  Live._();
  static final Live I = Live._();

  Map<String, dynamic>? _lib;
  File? _file;
  Map<String, int> likes = {};
  Set<String> mine = {};
  List<News> news = [];
  List<Fatwa> fatwas = [];
  bool _siteOk = true;

  int get unseen => news.where((n) => n.id > Store.I.seenNews).length;
  int likesOf(String id) => likes[id] ?? 0;

  Future<void> load() async {
    Account.I.onLikes = _takeLikes;
    try {
      if (!kIsWeb) {
        _file = File('${(await getApplicationSupportDirectory()).path}/lib.json');
        if (await _file!.exists()) _take(jsonDecode(await _file!.readAsString()) as Map<String, dynamic>);
      }
    } catch (_) {}
    unawaited(refresh());
    unawaited(_checkSite());
    Timer.periodic(const Duration(minutes: 10), (_) => refresh());
  }

  void _take(Map<String, dynamic> d) {
    _lib = d;
    news = [for (final n in (d['news'] as List? ?? const [])) News.from(n as Map)];
    fatwas = [for (final f in (d['fatwas'] as List? ?? const [])) Fatwa.from(f as Map)];
    Content.I.lay(kApi, d);
    notifyListeners();
  }

  void _takeLikes(Map<String, dynamic> d) {
    if (d['likes'] is Map) likes = {for (final e in (d['likes'] as Map).entries) '${e.key}': (e.value as num).toInt()};
    if (d['mine'] is List) mine = {for (final x in d['mine'] as List) '$x'};
    notifyListeners();
  }

  /// Asks what is new; the whole list comes only when something changed.
  Future<void> refresh() async {
    final r = await Account.I.call('GET', '/lib?v=${_lib?['v'] ?? ''}');
    if (!r.ok) return;
    final d = r.data!;
    _takeLikes({'likes': d['likes']});
    if (d['same'] == true) return;
    d.remove('likes');
    _take(d);
    try {
      final f = _file;
      if (f != null) {
        final t = File('${f.path}.new');
        await t.writeAsString(jsonEncode(d), flush: true);
        await t.rename(f.path);
      }
    } catch (_) {}
  }

  /// The mark moves at once under the finger, and goes back if the service did not take it.
  Future<String?> toggleLike(String book) async {
    final on = !mine.contains(book);
    void put(bool v) {
      final had = v ? mine.add(book) : mine.remove(book);
      if (had) likes[book] = (likesOf(book) + (v ? 1 : -1)).clamp(0, 1 << 30);
      notifyListeners();
    }

    put(on);
    final e = await Account.I.ensure();
    if (e != null) {
      put(!on);
      return e;
    }
    // an account that was only now made knows none of his likes: this one is laid again over it
    if (mine.contains(book) != on) put(on);
    final r = await Account.I.call('POST', '/like', {'book': book, 'on': on});
    if (!r.ok) {
      put(!on);
      return r.error;
    }
    likes[book] = (r.data!['n'] as num).toInt();
    notifyListeners();
    return null;
  }

  // ───────────────────────── the address that is shared ─────────────────────────

  /// The sheikh's own address when it answers, and the free one when it does not, so sharing never stops.
  String get site => _siteOk && Account.I.site.startsWith('https://') ? Account.I.site : kApi;

  Future<void> _checkSite() async {
    await Future<void>.delayed(const Duration(seconds: 3));
    await checkSite();
    Timer.periodic(const Duration(hours: 6), (_) => checkSite());
  }

  Future<void> checkSite() async {
    final s = Account.I.site;
    if (!s.startsWith('https://')) {
      _siteOk = false;
      return;
    }
    try {
      final r = await http.get(Uri.parse('$s/ping')).timeout(const Duration(seconds: 12));
      _siteOk = r.statusCode == 200 && r.body.contains('alhashidi');
    } on TimeoutException {
      // a slow network says nothing about the address: it stays as it was
    } catch (_) {
      // no network at all says nothing either, but an address that alone does not answer is left
      try {
        await http.get(Uri.parse('$kApi/ping')).timeout(const Duration(seconds: 12));
        _siteOk = false;
      } catch (_) {}
    }
    notifyListeners();
  }

  // ───────────────────────── the words of a book's pages ─────────────────────────

  final Map<String, List<String>> _words = {};

  /// The words read from the pages of a book, page by page. Null when they could not be brought.
  Future<List<String>?> wordsOf(Book b) async {
    if (!b.words) return const [];
    final have = _words[b.id];
    if (have != null) return have;
    try {
      List<int> raw;
      if (kIsWeb) {
        raw = (await http.get(Uri.parse('$kApi/t/${b.id}.json')).timeout(const Duration(seconds: 25))).bodyBytes;
      } else {
        final f = File('${(await getApplicationSupportDirectory()).path}/words/${b.id}.gz');
        if (await f.exists()) {
          raw = gzip.decode(await f.readAsBytes());
        } else {
          final r = await http.get(Uri.parse('$kApi/t/${b.id}.json.gz')).timeout(const Duration(seconds: 25));
          if (r.statusCode == 404) return const [];
          if (r.statusCode != 200) return null;
          var bytes = r.bodyBytes;
          // some networks open the packing on the way
          if (bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
            raw = gzip.decode(bytes);
          } else {
            raw = bytes;
            bytes = Uint8List.fromList(gzip.encode(bytes));
          }
          await f.parent.create(recursive: true);
          await f.writeAsBytes(bytes);
        }
      }
      return _words[b.id] = [for (final p in jsonDecode(utf8.decode(raw)) as List) '$p'];
    } catch (_) {
      return null;
    }
  }
}
