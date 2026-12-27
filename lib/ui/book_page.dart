import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/account.dart';
import '../services/shelf.dart';
import '../services/store.dart';
import 'kit.dart';
import 'library_tab.dart';
import 'parts.dart';
import 'shelf_edit.dart';

/// The page of one book: its printed cover, what it is, the way into it, what was taken from it,
/// and the other books of its section.
class BookPage extends StatelessWidget {
  final Book was;
  const BookPage(this.was, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Store.I, Shelf.I, Content.I, Account.I]),
        builder: (context, _) {
          final lib = Content.I;
          final b = lib.byId[was.id] ?? was; // as the sheikh has it now
          final kept = Shelf.I.has(b.fileId);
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
              Builder(builder: (at) => TopAction(CupertinoIcons.share, tip: 'مشاركة', onTap: () => shareIt(at, shareBook(b)))),
              if (Account.I.can('books')) TopAction(CupertinoIcons.pencil, tip: 'تعديل الكتاب ونسخه', onTap: () => push(context, BookEdit(b.id))),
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
                const SizedBox(height: 12),
                Center(child: LikePill(b, big: true)),
                const SizedBox(height: 14),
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
                              await Shelf.I.remove(b.fileId);
                              if (context.mounted) toast(context, 'أزيل ملف الكتاب من جهازك');
                            },
                            child: Text('إزالة الملف', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: toneOf(context))),
                          ),
                        ])
                      : Text('يُحضَر الكتاب إلى جهازك عند أول فتح (${b.size})، ثم يُقرأ داخل التطبيق بلا شبكة.',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.8, fontWeight: FontWeight.w500, color: mutedOf(context))),
                ),
                ..._cards(context, b),
                if (from.isNotEmpty) ...[
                  const SectionHead('درر من هذا الكتاب'),
                  for (final p in from) Padding(padding: const EdgeInsets.only(bottom: 12), child: p.short ? PearlCard(p) : ArticleCard(p)),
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

/// What is in the book, in cards like those of the biography: its new printing, the sheikh's opening words,
/// its chapters with their pages, and its older printings when the sheikh shows them.
List<Widget> _cards(BuildContext context, Book b) {
  final a = Content.I.about[b.id];
  final same = b.editions.isEmpty || (b.editions.where((e) => e.cur).firstOrNull?.first ?? true); // the pages are those of the first printing
  final older = b.editions.where((e) => !e.cur && e.shown).toList();
  Widget head(IconData i, String t, {String? end}) => Row(children: [
        IconSquare(i, color: rowTint(context, i), size: 30),
        const SizedBox(width: 10),
        Expanded(child: Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800))),
        if (end != null) Text(end, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: toneOf(context))),
      ]);
  return [
    const SizedBox(height: 20),
    if (b.note.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Sheet(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            head(CupertinoIcons.checkmark_seal_fill, 'عن هذه النسخة'),
            const SizedBox(height: 10),
            Text(b.note, style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5, height: 1.9, color: inkOf(context))),
          ]),
        ),
      ),
    if (a != null && same && a.intro.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Sheet(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          onTap: () => readBook(context, b, page: a.introPage),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            head(CupertinoIcons.pencil, 'من مقدمة الشيخ', end: 'ص ${a.introPage}'),
            const SizedBox(height: 10),
            Text(a.intro, textAlign: TextAlign.justify, style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5, height: 1.95, color: inkOf(context))),
          ]),
        ),
      ),
    if (a != null && same && a.topics.isNotEmpty) _Topics(b, a.topics, head(CupertinoIcons.list_bullet, 'من موضوعاته')),
    if (older.isNotEmpty)
      GroupCard(title: 'نسخ أخرى من الكتاب', children: [
        for (final e in older)
          GroupTile(
            icon: CupertinoIcons.square_stack_3d_up_fill,
            title: e.label.isEmpty ? 'نسخة سابقة' : e.label,
            subtitle: [if (e.pages > 0) pagesOf(e.pages), if (e.note.isNotEmpty) e.note].join(' · '),
            onTap: () => readBook(context, b.as(kApi, e, Content.I.firsts[b.id])),
          ),
      ]),
  ];
}

/// The chapters of the book: the first ones, and the rest with one press. Each opens its page.
class _Topics extends StatefulWidget {
  final Book b;
  final List<(String, int)> list;
  final Widget head;
  const _Topics(this.b, this.list, this.head);
  @override
  State<_Topics> createState() => _TopicsState();
}

class _TopicsState extends State<_Topics> {
  bool _all = false;
  @override
  Widget build(BuildContext context) {
    final l = _all || widget.list.length <= 9 ? widget.list : widget.list.sublist(0, 7);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Sheet(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: widget.head),
          const SizedBox(height: 6),
          for (final t in l)
            InkWell(
              onTap: () => readBook(context, widget.b, page: t.$2),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: Row(children: [
                  Expanded(child: Text(t.$1, style: const TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w600))),
                  const SizedBox(width: 10),
                  Text('${t.$2}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: mutedOf(context))),
                  const SizedBox(width: 8),
                  Icon(CupertinoIcons.chevron_left, size: 14, color: mutedOf(context).withValues(alpha: 0.6)),
                ]),
              ),
            ),
          if (l.length < widget.list.length) TextButton(onPressed: () => setState(() => _all = true), child: Text('كل الموضوعات (${widget.list.length})')),
        ]),
      ),
    );
  }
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
