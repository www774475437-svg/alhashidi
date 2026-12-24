import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Arabic letters brought to one shape, so a search finds a word however it was written.
String norm(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || r == 0x0640) continue;
    if (r == 0x0623 || r == 0x0625 || r == 0x0622 || r == 0x0671) {
      b.writeCharCode(0x0627);
    } else if (r == 0x0649) {
      b.writeCharCode(0x064A);
    } else if (r == 0x0629) {
      b.writeCharCode(0x0647);
    } else if (r == 0x0624) {
      b.writeCharCode(0x0648);
    } else if (r == 0x0626) {
      b.writeCharCode(0x064A);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// «12 كتابًا», «3 كتب», «كتابان»: the count said the way Arabic says it.
String booksOf(int n) {
  if (n == 1) return 'كتاب واحد';
  if (n == 2) return 'كتابان';
  if (n >= 3 && n <= 10) return '$n كتب';
  return '$n كتابًا';
}

String pagesOf(int n) {
  if (n == 1) return 'صفحة واحدة';
  if (n == 2) return 'صفحتان';
  if (n >= 3 && n <= 10) return '$n صفحات';
  return '$n صفحة';
}

/// One of the sheikh's books.
class Book {
  final String id, title, sub, cat, url;
  final int pages, bytes;
  final bool cover;

  /// Other places the same book is published in, tried in order when the first does not answer.
  final List<String> spare;
  late final String key = norm('$title $sub $cat');
  Book.from(Map<String, dynamic> m)
      : id = '${m['id']}',
        title = '${m['t'] ?? ''}',
        sub = '${m['s'] ?? ''}',
        cat = '${m['c'] ?? 'متفرقات'}',
        url = '${m['u'] ?? ''}',
        pages = (m['n'] as num?)?.toInt() ?? 0,
        bytes = (m['z'] as num?)?.toInt() ?? 0,
        cover = m['k'] == 1,
        spare = [for (final v in (m['v'] as List? ?? const [])) '$v'];
  String get asset => 'assets/covers/$id.webp';
  String get size => bytes >= 1048576 ? '${(bytes / 1048576).toStringAsFixed(1)} م.ب' : '${(bytes / 1024).round()} ك.ب';
}

/// A piece from the sheikh's channel: a short one is shown as a pearl, a long one as an article.
class Post {
  final int id;
  final String date, head, text, book;
  final bool own, short;
  late final String key = norm('$head $text');
  Post.from(Map<String, dynamic> m)
      : id = (m['id'] as num).toInt(),
        date = '${m['d'] ?? ''}',
        head = '${m['h'] ?? ''}',
        text = '${m['t'] ?? ''}',
        book = '${m['b'] ?? ''}',
        own = m['o'] == 1,
        short = m['k'] == 'q';

  /// The first words, for a row in a list.
  String get lead {
    final one = text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return one.length > 150 ? '${one.substring(0, 150)}…' : one;
  }

  int get minutes => (text.length / 900).ceil().clamp(1, 60);
}

/// A piece of a page of the typed biography: its kind and its words.
class Block {
  final String kind; // h s p v q n l
  final String a, b;
  const Block(this.kind, this.a, [this.b = '']);
}

class TocLine {
  final String title;
  final int page;
  final bool main;
  const TocLine(this.title, this.page, this.main);
}

/// The biography «فيض المشاعر»: its scanned pages, and the text typed from them page by page.
class Tarjama {
  String title = '', sub = '', author = '', pub = '';
  int pages = 0;
  final List<TocLine> toc = [];
  final Map<int, List<Block>> text = {};

  String image(int p) => 'assets/tarjama/$p.webp';
  bool typed(int p) => text.containsKey(p);

  /// The heading a page falls under.
  String headOf(int p) {
    var t = title;
    for (final l in toc) {
      if (l.page <= p) t = l.title;
    }
    return t;
  }
}

/// A card on the first page.
class FeedItem {
  final String kind; // tarjama, post, book, shelf, facts, ask
  final Post? post;
  final Book? book;
  final String cat;
  const FeedItem(this.kind, {this.post, this.book, this.cat = ''});
}

/// All that the app shows: it comes with the app, so it opens at once and without a network.
class Content extends ChangeNotifier {
  Content._();
  static final Content I = Content._();

  bool ready = false, failed = false;
  List<Book> books = [];
  final Map<String, Book> byId = {};
  final Map<String, List<Book>> byCat = {};
  List<String> cats = [];
  List<Post> posts = [];
  final Map<String, List<Post>> ofBook = {};
  final Tarjama tarjama = Tarjama();
  List<FeedItem> feed = [];

  /// The order of the sections on every page.
  static const order = [
    'العقيدة والمنهج',
    'السيرة والحديث',
    'الفقه والعبادات',
    'القرآن وحفظه',
    'الخطب والمواعظ',
    'الآداب والأخلاق',
    'الأسرة والمشاعر',
    'اللغة والأدب',
    'الفوائد والمنتقيات',
    'متفرقات',
  ];

  List<Post> get pearls => posts.where((p) => p.short).toList();
  List<Post> get articles => posts.where((p) => !p.short).toList();

  Future<void> load() async {
    try {
      final b = jsonDecode(await rootBundle.loadString('assets/data/books.json')) as Map<String, dynamic>;
      books = [for (final m in (b['books'] as List)) Book.from(m as Map<String, dynamic>)];
      for (final x in books) {
        byId[x.id] = x;
        (byCat[x.cat] ??= []).add(x);
      }
      cats = [
        for (final c in order)
          if (byCat.containsKey(c)) c,
        for (final c in byCat.keys)
          if (!order.contains(c)) c,
      ];

      final p = jsonDecode(await rootBundle.loadString('assets/data/posts.json')) as Map<String, dynamic>;
      posts = [for (final m in (p['posts'] as List)) Post.from(m as Map<String, dynamic>)];
      for (final x in posts) {
        if (x.book.isNotEmpty && byId.containsKey(x.book)) (ofBook[x.book] ??= []).add(x);
      }

      final t = jsonDecode(await rootBundle.loadString('assets/data/tarjama.json')) as Map<String, dynamic>;
      tarjama
        ..title = '${t['t']}'
        ..sub = '${t['s']}'
        ..author = '${t['a']}'
        ..pub = '${t['pub']}'
        ..pages = (t['n'] as num).toInt();
      for (final l in (t['toc'] as List)) {
        tarjama.toc.add(TocLine('${l['t']}', (l['p'] as num).toInt(), l['m'] == 1));
      }
      (t['text'] as Map<String, dynamic>).forEach((k, v) {
        tarjama.text[int.parse(k)] = [
          for (final x in (v as List)) Block('${x[0]}', '${x[1]}', (x as List).length > 2 ? '${x[2]}' : ''),
        ];
      });

      _weave();
      ready = true;
    } catch (_) {
      failed = true;
    }
    notifyListeners();
  }

  /// The first page: the biography first, then pearls, books, shelves and articles woven together,
  /// in an order that changes every day and stays the same through the day.
  void _weave() {
    final day = DateTime.now().difference(DateTime(2026)).inDays;
    List<T> turn<T>(List<T> l, int salt) {
      if (l.isEmpty) return l;
      final k = (day * 7 + salt) % l.length;
      return [...l.sublist(k), ...l.sublist(0, k)];
    }

    final own = turn(posts.where((p) => p.short && p.own).toList(), 3);
    final picked = turn(posts.where((p) => p.short && !p.own).toList(), 11);
    final arts = turn(posts.where((p) => !p.short).toList(), 5);
    final covered = turn(books.where((b) => b.cover).toList(), 1);
    final shelves = turn(cats.where((c) => (byCat[c]?.length ?? 0) >= 3).toList(), 2);

    final out = <FeedItem>[const FeedItem('tarjama')];
    var io = 0, ip = 0, ia = 0, ib = 0, ish = 0;
    Post? take(List<Post> l, int i) => i < l.length ? l[i] : null;
    for (var round = 0; round < 14; round++) {
      final a = take(own, io++);
      if (a != null) out.add(FeedItem('post', post: a));
      if (ib < covered.length) out.add(FeedItem('book', book: covered[ib++]));
      final b = take(picked, ip++);
      if (b != null) out.add(FeedItem('post', post: b));
      if (round == 0) out.add(const FeedItem('facts'));
      if (ish < shelves.length) out.add(FeedItem('shelf', cat: shelves[ish++]));
      final c = take(arts, ia++);
      if (c != null) out.add(FeedItem('post', post: c));
      final d = take(own, io++);
      if (d != null) out.add(FeedItem('post', post: d));
      if (round == 2) out.add(const FeedItem('ask'));
    }
    feed = out;
  }
}
