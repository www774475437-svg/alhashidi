import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';
import 'quote.dart';

/// What he kept: the books, the pearls and articles, and the pages he marked in the biography.
class SavedTab extends StatefulWidget {
  final ScrollController controller;
  const SavedTab({super.key, required this.controller});
  @override
  State<SavedTab> createState() => _SavedTabState();
}

class _SavedTabState extends State<SavedTab> {
  int _i = 0;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Store.I, Content.I]),
        builder: (context, _) {
          final lib = Content.I;
          final s = Store.I;
          final top = MediaQuery.of(context).padding.top;
          final books = [for (final id in s.favBooks) if (lib.byId[id] != null) lib.byId[id]!];
          final posts = lib.posts.where((p) => s.favPosts.contains(p.id)).toList();
          final marks = <(String, int)>[
            for (final e in s.marks.entries)
              if (e.key == 'tarjama' || lib.byId[e.key] != null)
                for (final p in e.value) (e.key, p),
          ];
          final body = <Widget>[];
          if (_i == 0) {
            if (books.isEmpty) {
              body.add(const Padding(padding: EdgeInsets.only(top: 60), child: Nothing(CupertinoIcons.book, 'الكتب التي تحفظها تجدها هنا\nافتح كتابًا واضغط علامة الحفظ في أعلاه')));
            } else {
              body.add(RowsCard(children: [for (final b in books) BookTile(b)]));
            }
          } else if (_i == 1) {
            if (posts.isEmpty) {
              body.add(const Padding(padding: EdgeInsets.only(top: 60), child: Nothing(CupertinoIcons.quote_bubble, 'الدرر والمقالات التي تحفظها تجدها هنا')));
            } else {
              for (final p in posts) {
                body.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: p.short ? PearlCard(p) : ArticleCard(p)));
              }
            }
          } else if (_i == 2) {
            if (s.quotes.isEmpty) {
              body.add(const Padding(padding: EdgeInsets.only(top: 60), child: Nothing(CupertinoIcons.text_quote, 'اقتباساتك من كتب الشيخ تجدها هنا، ولا يراها غيرك\nافتح كتابًا، ثم اضغط علامة الاقتباس أسفل الصفحة')));
            } else {
              for (final q in s.quotes) {
                body.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: QuoteCard(q)));
              }
            }
          } else {
            if (marks.isEmpty) {
              body.add(const Padding(padding: EdgeInsets.only(top: 60), child: Nothing(CupertinoIcons.bookmark, 'الصفحات التي تعلّمها في الكتب والترجمة تجدها هنا')));
            } else {
              body.add(RowsCard(indent: 62, children: [
                for (final m in marks)
                  GroupTile(
                    icon: CupertinoIcons.bookmark_fill,
                    title: m.$1 == 'tarjama' ? lib.tarjama.headOf(m.$2) : lib.byId[m.$1]!.title,
                    subtitle: m.$1 == 'tarjama' ? 'ترجمة الشيخ · صفحة ${m.$2}' : 'صفحة ${m.$2}',
                    onTap: () => m.$1 == 'tarjama' ? openTarjama(context, page: m.$2) : readBook(context, lib.byId[m.$1]!, page: m.$2),
                  ),
              ]));
            }
          }
          return ListView(
            controller: widget.controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
            children: [
              const PageHead(title: 'محفوظاتي'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                child: LensTabs(items: const ['الكتب', 'الدرر', 'اقتباساتي', 'علاماتي'], selected: _i, onChanged: (i) => setState(() => _i = i)),
              ),
              ...body,
            ],
          );
        },
      );
}
