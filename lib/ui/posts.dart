import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

/// The pearls and the articles, each kind in its own tab.
class PostsPage extends StatefulWidget {
  final int first;
  const PostsPage({super.key, this.first = 0});
  @override
  State<PostsPage> createState() => _PostsPageState();
}

class _PostsPageState extends State<PostsPage> {
  late int _i = widget.first;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الدرر والمقالات')),
      body: ListenableBuilder(
        listenable: Listenable.merge([Store.I, Content.I]),
        builder: (context, _) {
          final lib = Content.I;
          final list = switch (_i) {
            0 => lib.posts.where((p) => p.short && p.own).toList(),
            1 => lib.posts.where((p) => p.short && !p.own).toList(),
            _ => lib.articles,
          };
          return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: LensTabs(items: const ['درر الشيخ', 'منتقياته', 'المقالات'], selected: _i, onChanged: (i) => setState(() => _i = i)),
          ),
          Expanded(
            child: ListView.builder(
              key: ValueKey(_i),
              padding: EdgeInsets.only(top: 4, bottom: barRoom(context) + 150),
              itemCount: list.length,
              itemBuilder: (c, i) => Padding(padding: const EdgeInsets.only(bottom: 12), child: list[i].short ? PearlCard(list[i]) : ArticleCard(list[i])),
            ),
          ),
        ]);
        },
      ),
    );
  }
}

/// One pearl or one article, opened to be read: in the letters of a book, with its own buttons under it.
class PostPage extends StatelessWidget {
  final Post p;
  const PostPage(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final book = Content.I.byId[p.book];
    return Scaffold(
      backgroundColor: isDark(context) ? Colors.black : const Color(0xFFFBF8F1),
      appBar: AppBar(
        backgroundColor: isDark(context) ? Colors.black : const Color(0xFFFBF8F1),
        title: Text(p.short ? (p.own ? 'من درر الشيخ' : 'من منتقياته') : 'مقال'),
      ),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => ListView(
          padding: EdgeInsets.fromLTRB(24, 10, 24, barRoom(context) + 150),
          children: [
            if (p.head.isNotEmpty) ...[
              Text(p.head, style: const TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.w700, fontSize: 27, height: 1.6)),
              const SizedBox(height: 6),
              Align(alignment: AlignmentDirectional.centerStart, child: Container(width: 54, height: 2.4, decoration: BoxDecoration(gradient: toneGrad(context, begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd), borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 14),
            ],
            SelectionArea(child: Text(p.text, textAlign: TextAlign.justify, style: TextStyle(fontFamily: 'Amiri', fontSize: Store.I.fontSize, height: 2.0, color: inkOf(context)))),
            const SizedBox(height: 18),
            if (p.own) Text('الشيخ فيصل الحاشدي', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: toneOf(context))),
            const SizedBox(height: 14),
            Row(children: [const Spacer(), PostActions(p)]),
            if (book != null) ...[
              const SizedBox(height: 22),
              Material(
                color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => p.page > 0 ? readBook(context, book, page: p.page) : openBook(context, book),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      BookCover(book, width: 54),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.page > 0 ? 'من كتاب، صفحة ${p.page}' : 'من كتاب', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: toneOf(context))),
                          Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
                        ]),
                      ),
                      Icon(CupertinoIcons.chevron_left, size: 16, color: mutedOf(context)),
                    ]),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
