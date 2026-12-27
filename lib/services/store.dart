import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the reader chose and where he stopped, kept on his phone only.
class Store extends ChangeNotifier {
  Store._();
  static final Store I = Store._();
  late SharedPreferences _p;

  int themeMode = 0; // 0 as the phone, 1 light, 2 dark
  int tone = 3; // the brown of the family of apps
  bool toneSet = false; // whether he chose a colour himself
  int readMode = 0; // 0 the scanned page, 1 the text of the page, 2 one running text
  double fontSize = 21;

  final Set<String> favBooks = {};
  final Set<int> favPosts = {};
  final Set<String> closed = {}; // hint cards he closed
  final Map<String, int> places = {}; // book → the page he stopped at
  final Map<String, List<int>> marks = {}; // book → pages he marked
  List<String> recent = []; // books he opened, newest first
  List<Map<String, dynamic>> quotes = []; // what he quoted for himself: id, t, h, b, p, at
  int seenNews = 0; // the last of «الجديد» he saw
  bool noteBooks = true, noteDurar = true; // which notices he wants

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    themeMode = _p.getInt('theme') ?? 0;
    tone = _p.getInt('tone') ?? 3;
    toneSet = _p.containsKey('tone');
    readMode = _p.getInt('read_mode') ?? 0;
    fontSize = _p.getDouble('font') ?? 21;
    favBooks.addAll(_p.getStringList('fav_books') ?? const []);
    favPosts.addAll((_p.getStringList('fav_posts') ?? const []).map(int.tryParse).whereType<int>());
    closed.addAll(_p.getStringList('closed') ?? const []);
    recent = _p.getStringList('recent') ?? [];
    seenNews = _p.getInt('seen_news') ?? 0;
    noteBooks = _p.getBool('note_books') ?? true;
    noteDurar = _p.getBool('note_durar') ?? true;
    try {
      quotes = [for (final q in (jsonDecode(_p.getString('quotes') ?? '[]') as List)) Map<String, dynamic>.from(q as Map)];
    } catch (_) {}
    try {
      (jsonDecode(_p.getString('places') ?? '{}') as Map<String, dynamic>).forEach((k, v) => places[k] = (v as num).toInt());
      (jsonDecode(_p.getString('marks') ?? '{}') as Map<String, dynamic>)
          .forEach((k, v) => marks[k] = [for (final x in (v as List)) (x as num).toInt()]);
    } catch (_) {}
  }

  void setTheme(int m) {
    themeMode = m;
    _p.setInt('theme', m);
    notifyListeners();
  }

  void setTone(int t) {
    tone = t;
    toneSet = true;
    _p.setInt('tone', t);
    notifyListeners();
  }

  void setReadMode(int m) {
    readMode = m;
    _p.setInt('read_mode', m);
    notifyListeners();
  }

  void setFont(double s) {
    fontSize = s.clamp(16, 34);
    _p.setDouble('font', fontSize);
    notifyListeners();
  }

  /// Keeps a quote of his own, or keeps his correction of one.
  void keepQuote(Map<String, dynamic> q) {
    final i = quotes.indexWhere((x) => x['id'] == q['id']);
    if (i < 0) {
      quotes.insert(0, q);
    } else {
      quotes[i] = q;
    }
    _p.setString('quotes', jsonEncode(quotes));
    notifyListeners();
  }

  void dropQuote(Object? id) {
    quotes.removeWhere((x) => x['id'] == id);
    _p.setString('quotes', jsonEncode(quotes));
    notifyListeners();
  }

  void sawNews(int id) {
    if (id <= seenNews) return;
    seenNews = id;
    _p.setInt('seen_news', id);
    notifyListeners();
  }

  void setNotes({bool? books, bool? durar}) {
    noteBooks = books ?? noteBooks;
    noteDurar = durar ?? noteDurar;
    _p.setBool('note_books', noteBooks);
    _p.setBool('note_durar', noteDurar);
    notifyListeners();
  }

  void closeHint(String id) {
    closed.add(id);
    _p.setStringList('closed', closed.toList());
    notifyListeners();
  }

  bool toggleBook(String id) {
    final on = !favBooks.remove(id);
    if (on) favBooks.add(id);
    _p.setStringList('fav_books', favBooks.toList());
    notifyListeners();
    return on;
  }

  bool togglePost(int id) {
    final on = !favPosts.remove(id);
    if (on) favPosts.add(id);
    _p.setStringList('fav_posts', [for (final x in favPosts) '$x']);
    notifyListeners();
    return on;
  }

  void keepPlace(String book, int page) {
    if (places[book] == page) return;
    places[book] = page;
    _p.setString('places', jsonEncode(places));
    recent
      ..remove(book)
      ..insert(0, book);
    if (recent.length > 12) recent = recent.sublist(0, 12);
    _p.setStringList('recent', recent);
    notifyListeners();
  }

  bool marked(String book, int page) => marks[book]?.contains(page) ?? false;

  bool toggleMark(String book, int page) {
    final l = marks[book] ??= [];
    final on = !l.remove(page);
    if (on) l.add(page);
    l.sort();
    _p.setString('marks', jsonEncode(marks));
    notifyListeners();
    return on;
  }
}
