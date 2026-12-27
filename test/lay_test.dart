import 'package:alhashidi/data/content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Map ed(int id, String file, {bool cur = false, bool shown = false, String cover = ''}) =>
      {'id': id, 'label': 'ن$id', 'note': 'كلمة', 'file': file, 'cover': cover, 'n': 90, 'z': 5000, 'at': 1, 'cur': cur, 'shown': shown};

  test('what the sheikh adds is laid over what the app came with', () async {
    final c = Content.I;
    await c.load();
    expect(c.ready, true);
    final n = c.books.length, posts = c.posts.length;
    final five = c.byId['b05']!, picked = c.posts.firstWhere((p) => p.short && !p.own), gone = c.posts.firstWhere((p) => p.short && p.own);

    c.lay('https://x', {
      'books': [
        {'id': 's1', 't': 'كتاب جديد', 's': '', 'c': 'اللغة والأدب', 'own': true, 'at': 99, 'shown': true},
        {'id': 's2', 't': 'كتاب بلا ملف', 's': '', 'c': 'اللغة والأدب', 'own': true, 'at': 98, 'shown': true},
        {'id': 'b06', 't': 'اسم مصحح', 's': 'ع', 'c': 'متفرقات', 'own': false, 'at': 5, 'shown': true},
      ],
      'off': ['b07'],
      'eds': {
        's1': [ed(9, 's/aaaaaaaaaaaaaaaaaaaa', cur: true, shown: true, cover: 's/aaaaaaaaaaaaaaaaaaaa')],
        'b05': [ed(1, 'b/b05', shown: true), ed(2, 's/bbbbbbbbbbbbbbbbbbbb', cur: true, shown: true)],
      },
      'durar': [
        {'id': 10000001, 'h': 'ع', 't': 'درة جديدة', 'book': 'b05', 'page': 12, 'at': 77},
        {'id': picked.id, 'h': '', 't': 'مصححة', 'book': '', 'page': 0, 'at': 78},
      ],
      'hidden': [gone.id],
    });
    expect(c.books.length, n + 1 - 1); // one added, one hidden, and one that has no file yet waits
    expect(c.books.first.id, 's1');
    expect(c.books.first.url, 'https://x/s/aaaaaaaaaaaaaaaaaaaa.pdf');
    expect(c.books.first.coverUrl, 'https://x/s/aaaaaaaaaaaaaaaaaaaa.jpg');
    expect(c.byId['b07'], null);
    expect(c.byId['b06']!.title, 'اسم مصحح');
    expect(c.byId['b06']!.fileId, 'b06');
    expect(c.byId['b06']!.at, 0); // a corrected name does not make it a new book
    final b = c.byId['b05']!;
    expect(b.fileId, 'b05-2'); // another printing is another file on the phone
    expect(b.pages, 90);
    expect(b.words, false);
    final old = b.as('https://x', b.editions.first, c.firsts['b05']);
    expect([old.fileId, old.url, old.pages], ['b05', five.url, five.pages]);
    expect(c.posts.length, posts); // one added, one hidden
    final d = c.posts.first;
    expect([d.text, d.page, d.own, c.ofBook['b05']!.contains(d)], ['درة جديدة', 12, true, true]);
    final fixed = c.posts.firstWhere((p) => p.id == picked.id);
    expect([fixed.text, fixed.own], ['مصححة', false]); // whose words they are does not change
    expect(c.feed.any((f) => f.post?.id == 10000001), false); // published long ago, so it takes its turn

    c.lay('', null);
    expect(c.books.length, n);
    expect(c.byId['b05']!.fileId, 'b05');
  });
}
