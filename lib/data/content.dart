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

/// One printing of a book: the one that came with the app, or one the sheikh brought after it.
class Edition {
  final int id, pages, bytes, at;
  final String label, note, file, cover;
  final bool cur, shown;
  Edition.from(Map m)
      : id = (m['id'] as num).toInt(),
        label = '${m['label'] ?? ''}',
        note = '${m['note'] ?? ''}',
        file = '${m['file'] ?? ''}',
        cover = '${m['cover'] ?? ''}',
        pages = (m['n'] as num?)?.toInt() ?? 0,
        bytes = (m['z'] as num?)?.toInt() ?? 0,
        at = (m['at'] as num?)?.toInt() ?? 0,
        cur = m['cur'] == true,
        shown = m['shown'] == true;

  /// The first printing keeps the place it always had in the store and on the phone.
  bool get first => file.startsWith('b/');
}

/// What a book's page tells of it: the sheikh's own words from its opening, and its chapters.
class About {
  final String intro;
  final int introPage;
  final List<(String, int)> topics;
  About.from(Map m)
      : intro = '${m['i'] ?? ''}',
        introPage = (m['p'] as num?)?.toInt() ?? 0,
        topics = [for (final t in (m['t'] as List? ?? const [])) ('${t[0]}', (t[1] as num).toInt())];
}

/// One of the sheikh's books.
class Book {
  final String id, title, sub, cat, url;
  final int pages, bytes;
  final bool cover;

  /// Other places the same book is published in, tried in order when the first does not answer.
  final List<String> spare;

  /// The name its file has on the phone: another printing is another file.
  final String fileId;
  final String coverUrl, note;
  final int at; // when the sheikh added it, 0 for those the app came with
  final List<Edition> editions;
  final bool words; // the words of its pages can be brought, to quote from them
  String get key => norm('$title $sub $cat');
  Book.from(Map<String, dynamic> m)
      : id = '${m['id']}',
        title = '${m['t'] ?? ''}',
        sub = '${m['s'] ?? ''}',
        cat = '${m['c'] ?? 'متفرقات'}',
        url = '${m['u'] ?? ''}',
        pages = (m['n'] as num?)?.toInt() ?? 0,
        bytes = (m['z'] as num?)?.toInt() ?? 0,
        cover = m['k'] == 1,
        spare = [for (final v in (m['v'] as List? ?? const [])) '$v'],
        fileId = '${m['id']}',
        coverUrl = '',
        note = '',
        at = 0,
        editions = const [],
        words = true;

  const Book._(this.id, this.title, this.sub, this.cat, this.url, this.pages, this.bytes, this.cover, this.spare, this.fileId, this.coverUrl, this.note, this.at, this.editions, this.words);

  /// The same book as the sheikh has it now: its name, its section, and the printing he put forward.
  static Book laid(String api, Book? old, String id, Map? info, List<Edition> eds) {
    final cur = eds.where((e) => e.cur).firstOrNull;
    final title = '${info?['t'] ?? old?.title ?? ''}', sub = '${info?['s'] ?? old?.sub ?? ''}', cat = '${info?['c'] ?? old?.cat ?? 'متفرقات'}';
    final at = info?['own'] == true ? (info?['at'] as num?)?.toInt() ?? 0 : 0;
    if (cur == null || (cur.first && old != null)) {
      return Book._(id, title, sub, cat, old?.url ?? '', old?.pages ?? 0, old?.bytes ?? 0, old?.cover ?? false, old?.spare ?? const [], old?.fileId ?? id, '', cur?.note ?? '', at, eds, old?.words ?? false);
    }
    return Book._(id, title, sub, cat, '$api/${cur.file}.pdf', cur.pages, cur.bytes, cur.cover.isEmpty && (old?.cover ?? false), const [], '$id-${cur.id}',
        cur.cover.isEmpty ? '' : '$api/${cur.cover}.jpg', cur.note, at, eds, false);
  }

  /// One of its other printings, to be opened by itself.
  Book as(String api, Edition e, Book? first) => e.first && first != null
      ? Book._(id, title, sub, cat, first.url, first.pages, first.bytes, first.cover, first.spare, first.fileId, '', e.note, at, const [], first.words)
      : Book._(id, title, sub, cat, '$api/${e.file}.pdf', e.pages, e.bytes, false, const [], '$id-${e.id}', e.cover.isEmpty ? '' : '$api/${e.cover}.jpg', e.note, at, const [], false);
  String get asset => 'assets/covers/$id.webp';
  String get size => bytes >= 1048576 ? '${(bytes / 1048576).toStringAsFixed(1)} م.ب' : '${(bytes / 1024).round()} ك.ب';
}

/// A piece from the sheikh's channel: a short one is shown as a pearl, a long one as an article.
class Post {
  final int id;
  final String date, head, text, book;
  final int page; // the page of the book it was taken from, 0 when it is not known
  final int at; // when it was published from inside the app
  final bool own, short;
  late final String key = norm('$head $text');
  Post.from(Map<String, dynamic> m)
      : id = (m['id'] as num).toInt(),
        date = '${m['d'] ?? ''}',
        head = '${m['h'] ?? ''}',
        text = '${m['t'] ?? ''}',
        book = '${m['b'] ?? ''}',
        page = (m['p'] as num?)?.toInt() ?? 0,
        at = (m['at'] as num?)?.toInt() ?? 0,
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
  final Map<String, About> about = {};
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

  // what came with the app, before anything the sheikh added is laid over it
  List<Book> _books = [];
  List<Post> _posts = [];
  final Map<String, Book> firsts = {};

  /// Lays what the sheikh added and changed over what the app came with.
  void lay(String api, Map<String, dynamic>? d) {
    final off = {for (final x in (d?['off'] as List? ?? const [])) '$x'};
    final info = {for (final x in (d?['books'] as List? ?? const [])) '${(x as Map)['id']}': x};
    final eds = {for (final e in ((d?['eds'] as Map?) ?? const {}).entries) '${e.key}': [for (final x in (e.value as List)) Edition.from(x as Map)]};
    final out = <Book>[
      for (final b in _books)
        if (!off.contains(b.id)) info.containsKey(b.id) || eds.containsKey(b.id) ? Book.laid(api, b, b.id, info[b.id], eds[b.id] ?? const []) : b,
    ];
    final added = [
      for (final m in info.values)
        if (!firsts.containsKey('${m['id']}') && (eds['${m['id']}'] ?? const []).any((e) => e.cur)) Book.laid(api, null, '${m['id']}', m, eds['${m['id']}']!),
    ]..sort((a, b) => b.at.compareTo(a.at));
    books = [...added, ...out];
    byId.clear();
    byCat.clear();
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
    final was = {for (final p in _posts) p.id: p};
    final own = [
      for (final m in (d?['durar'] as List? ?? const []))
        // a piece that came with the app and was only corrected keeps whose words it is
        Post.from({'id': (m as Map)['id'], 'h': m['h'], 't': m['t'], 'b': m['book'], 'p': m['page'], 'k': 'q', 'o': (m['id'] as num) >= 10000000 || (was[m['id']]?.own ?? true) ? 1 : 0, 'at': (m['id'] as num) >= 10000000 ? m['at'] : 0}),
    ];
    final gone = {for (final x in (d?['hidden'] as List? ?? const [])) (x as num).toInt(), for (final x in own) x.id};
    posts = [...own, for (final p in _posts) if (!gone.contains(p.id)) p];
    ofBook.clear();
    for (final x in posts) {
      if (x.book.isNotEmpty && byId.containsKey(x.book)) (ofBook[x.book] ??= []).add(x);
    }
    _weave();
    notifyListeners();
  }

  List<Post> get pearls => posts.where((p) => p.short).toList();
  List<Post> get articles => posts.where((p) => !p.short).toList();

  Future<void> load() async {
    try {
      final b = jsonDecode(await rootBundle.loadString('assets/data/books.json')) as Map<String, dynamic>;
      _books = [for (final m in (b['books'] as List)) Book.from(m as Map<String, dynamic>)];
      for (final x in _books) {
        firsts[x.id] = x;
      }
      final p = jsonDecode(await rootBundle.loadString('assets/data/posts.json')) as Map<String, dynamic>;
      _posts = [for (final m in (p['posts'] as List)) Post.from(m as Map<String, dynamic>)];
      try {
        final ab = jsonDecode(await rootBundle.loadString('assets/data/about.json')) as Map<String, dynamic>;
        ab.forEach((k, v) => about[k] = About.from(v as Map));
      } catch (_) {}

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

      ready = true;
      lay('', null);
      return;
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

    // what the sheikh published himself in the last days comes first
    final fresh = posts.where((p) => p.at > DateTime.now().millisecondsSinceEpoch - 5 * 86400000).take(6).toList();
    // then what is taken from a page of his books, which opens from under it; the rest after them
    final his = posts.where((p) => p.short && p.own && !fresh.contains(p));
    final own = [...fresh, ...turn(his.where((p) => p.page > 0).toList(), 3), ...turn(his.where((p) => p.page <= 0).toList(), 3)];
    final picked = turn(posts.where((p) => p.short && !p.own).toList(), 11);
    final arts = turn(posts.where((p) => !p.short).toList(), 5);
    final covered = [...books.where((b) => b.at > DateTime.now().millisecondsSinceEpoch - 21 * 86400000), ...turn(books.where((b) => b.cover).toList(), 1)];
    final shelves = turn(cats.where((c) => (byCat[c]?.length ?? 0) >= 3).toList(), 2);

    final out = <FeedItem>[const FeedItem('tarjama')];
    var io = 0, ip = 0, ia = 0, ib = 0, ish = 0;
    Post? take(List<Post> l, int i) => i < l.length ? l[i] : null;
    for (var round = 0; round < 22; round++) {
      final a = take(own, io++);
      if (a != null) out.add(FeedItem('post', post: a));
      if (ib < covered.length) out.add(FeedItem('book', book: covered[ib++]));
      final b = take(picked, ip++);
      if (b != null) out.add(FeedItem('post', post: b));
      if (round == 0) out.addAll(const [FeedItem('facts'), FeedItem('loved')]);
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
