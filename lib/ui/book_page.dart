import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/content.dart';
import '../services/shelf.dart';
import '../services/store.dart';
import 'kit.dart';
import 'library_tab.dart';
import 'parts.dart';

/// The page of one book: its printed cover, what it is, the way into it, what was taken from it,
/// and the other books of its section.
class BookPage extends StatelessWidget {
  final Book b;
  const BookPage(this.b, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Store.I, Shelf.I]),
        builder: (context, _) {
          final lib = Content.I;
          final kept = Shelf.I.has(b.id);
          final at = Store.I.places[b.id];
          final look = lookOf(b.cat);
          final fav = Store.I.favBooks.contains(b.id);
          final from = lib.ofBook[b.id] ?? const <Post>[];
          final others = (lib.byCat[b.cat] ?? const <Book>[]).where((x) => x.id != b.id).toList();
          return Scaffold(
            appBar: AppBar(actions: [
              TopAction(fav ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark, color: fav ? toneOf(context) : null, tip: fav ? 'محفوظ' : 'حفظ', onTap: () {
                final on = Store.I.toggleBook(b.id);
                toast(context, on ? 'حُفظ الكتاب في محفوظاتي' : 'أزيل من محفوظاتي');
              }),
              TopAction(CupertinoIcons.share, tip: 'مشاركة', onTap: () => Share.share('${b.title}${b.sub.isEmpty ? '' : '\n${b.sub}'}\nتأليف الشيخ فيصل بن عبده قائد الحاشدي\n\n${b.url}')),
              const SizedBox(width: 14),
            ]),
            body: ListView(
              padding: EdgeInsets.only(bottom: barRoom(context) + 150),
              children: [
                const SizedBox(height: 10),
                Center(child: BookCover(b, width: 178)),
                const SizedBox(height: 26),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.45)),
                ),
                if (b.sub.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(30, 4, 30, 0),
                    child: Text(b.sub, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.7, fontWeight: FontWeight.w600, color: mutedOf(context))),
                  ),
                const SizedBox(height: 6),
                Center(child: Text('تأليف أبي عبد الله فيصل بن عبده قائد الحاشدي', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: toneOf(context)))),
                const SizedBox(height: 18),
                Sheet(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                  child: Row(children: [
                    _Fact('القسم', b.cat, look.$1),
                    _Bar(),
                    _Fact('الصفحات', '${b.pages}', CupertinoIcons.doc_text),
                    _Bar(),
                    _Fact('الحجم', b.size, CupertinoIcons.tray_arrow_down),
                  ]),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SoftButton(
                      label: at != null && at > 1 ? 'تابع القراءة من الصفحة $at' : 'اقرأ الكتاب', icon: CupertinoIcons.book, onTap: () => readBook(context, b)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: kept
                      ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(CupertinoIcons.checkmark_circle_fill, size: 16, color: toneOf(context)),
                          const SizedBox(width: 6),
                          Text('محفوظ في جهازك، يُقرأ بلا شبكة', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedOf(context))),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () async {
                              await Shelf.I.remove(b.id);
                              if (context.mounted) toast(context, 'أزيل ملف الكتاب من جهازك');
                            },
                            child: Text('إزالة الملف', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: toneOf(context))),
                          ),
                        ])
                      : Text('يُحضَر الكتاب إلى جهازك عند أول فتح (${b.size})، ثم يُقرأ داخل التطبيق بلا شبكة.',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.8, fontWeight: FontWeight.w500, color: mutedOf(context))),
                ),
                if (from.isNotEmpty) ...[
                  const SectionHead('مما نُشر من هذا الكتاب'),
                  for (final p in from.take(6)) Padding(padding: const EdgeInsets.only(bottom: 12), child: p.short ? PearlCard(p) : ArticleCard(p)),
                ],
                if (others.isNotEmpty) ...[
                  SectionHead('من قسم ${b.cat}', onAll: () => push(context, SectionPage(b.cat))),
                  SizedBox(
                    height: 116 * 1.43 + 66,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                      itemCount: others.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 18),
                      itemBuilder: (_, i) => ShelfBook(others[i]),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
}

class _Bar extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(width: 0.7, height: 40, color: isDark(context) ? Colors.white12 : const Color(0x1F3C3C43));
}

class _Fact extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _Fact(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(children: [
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: mutedOf(context))),
            const SizedBox(height: 5),
            Icon(icon, size: 19, color: toneOf(context)),
            const SizedBox(height: 5),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
          ]),
        ),
      );
}
