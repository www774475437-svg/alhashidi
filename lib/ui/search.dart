import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../data/content.dart';
import 'kit.dart';
import 'parts.dart';

/// One search over the books, the pearls and the articles.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _c = TextEditingController();
  List<Book> _books = [];
  List<Post> _posts = [];

  void _find(String q) {
    final n = norm(q);
    if (n.length < 2) {
      setState(() {
        _books = [];
        _posts = [];
      });
      return;
    }
    final words = n.split(' ');
    bool has(String key) => words.every(key.contains);
    setState(() {
      _books = Content.I.books.where((b) => has(b.key)).toList();
      _posts = Content.I.posts.where((p) => has(p.key)).take(60).toList();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final empty = _books.isEmpty && _posts.isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('بحث')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), child: SearchPill(controller: _c, hint: 'اسم كتاب، أو كلمة من درّة أو مقال', onChanged: _find)),
        Expanded(
          child: empty
              ? Nothing(CupertinoIcons.search, _c.text.trim().length < 2 ? 'ابحث في كتب الشيخ ودرره ومقالاته' : 'لا نتيجة لهذه الكلمة')
              : ListView(
                  padding: EdgeInsets.only(bottom: barRoom(context) + 150),
                  children: [
                    if (_books.isNotEmpty) ...[
                      SectionHead('الكتب (${_books.length})'),
                      RowsCard(children: [for (final b in _books) BookTile(b)]),
                    ],
                    if (_posts.isNotEmpty) ...[
                      const SectionHead('الدرر والمقالات'),
                      for (final p in _posts) Padding(padding: const EdgeInsets.only(bottom: 12), child: p.short ? PearlCard(p) : ArticleCard(p)),
                    ],
                  ],
                ),
        ),
      ]),
    );
  }
}
