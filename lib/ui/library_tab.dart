import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../services/live.dart';
import 'kit.dart';
import 'parts.dart';
import 'search.dart';
import 'tarjama_page.dart';

/// The library: the biography at its head, then the sections, then a shelf for each section.
class LibraryTab extends StatelessWidget {
  final ScrollController controller;
  const LibraryTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Content.I,
        builder: (context, _) {
          final lib = Content.I;
          final top = MediaQuery.of(context).padding.top;
          if (!lib.ready) return Waiting(failed: lib.failed, onRetry: lib.load);
          return ListView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
            children: [
              PageHead(title: 'المكتبة', actions: [
                TopAction(CupertinoIcons.search, tip: 'بحث', onTap: () => push(context, const SearchPage())),
                const SizedBox(width: 8),
              ]),
              const SizedBox(height: 6),
              const TarjamaCard(),
              const SizedBox(height: 14),
              const AllBooksButton(),
              const SectionHead('الأقسام'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LayoutBuilder(builder: (c, box) {
                  const gap = 12.0;
                  final w = (box.maxWidth - gap) / 2;
                  return Wrap(spacing: gap, runSpacing: gap, children: [
                    for (final cat in lib.cats) SizedBox(width: w, child: _SectionTile(cat, lib.byCat[cat]!.length)),
                  ]);
                }),
              ),
              for (final cat in lib.cats) ...[
                SectionHead(cat, onAll: () => push(context, SectionPage(cat))),
                SizedBox(
                  height: 116 * 1.43 + 66,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                    itemCount: lib.byCat[cat]!.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 18),
                    itemBuilder: (_, i) => ShelfBook(lib.byCat[cat]![i]),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Center(child: Text('${booksOf(lib.books.length)} في ${lib.cats.length} أقسام', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedOf(context)))),
            ],
          );
        },
      );
}

/// The wide button that opens every book of the sheikh in one page.
class AllBooksButton extends StatelessWidget {
  const AllBooksButton({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = dark ? Colors.black : Colors.white;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Pulse(
        low: 0.97,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(gradient: toneGrad(context)),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                push(context, const AllBooksPage());
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                child: Row(children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(color: ink.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
                    child: Icon(CupertinoIcons.square_grid_2x2_fill, color: ink, size: 27),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('كل الكتب', style: TextStyle(fontSize: 21, height: 1.35, fontWeight: FontWeight.w800, color: ink)),
                      Text('${booksOf(Content.I.books.length)} في صفحة واحدة', style: TextStyle(fontSize: 13.5, height: 1.5, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.82))),
                    ]),
                  ),
                  Icon(CupertinoIcons.chevron_left, size: 20, color: ink.withValues(alpha: 0.9)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every book of the sheikh, found by name and put in the order the reader likes.
class AllBooksPage extends StatefulWidget {
  final int first;
  const AllBooksPage({super.key, this.first = 0});
  @override
  State<AllBooksPage> createState() => _AllBooksPageState();
}

class _AllBooksPageState extends State<AllBooksPage> {
  final _c = TextEditingController();
  late int _by = widget.first; // 0 name, 1 section, 2 liked, 3 newest

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('كل الكتب')),
        body: ListenableBuilder(
          listenable: Listenable.merge([Content.I, Live.I]),
          builder: (context, _) {
            final lib = Content.I;
            final words = norm(_c.text).split(' ');
            final list = lib.books.where((b) => words.every(b.key.contains)).toList();
            int name(Book a, Book b) => norm(a.title).compareTo(norm(b.title));
            switch (_by) {
              case 1:
                list.sort((a, b) => a.cat == b.cat ? name(a, b) : lib.cats.indexOf(a.cat).compareTo(lib.cats.indexOf(b.cat)));
              case 2:
                list.sort((a, b) => Live.I.likesOf(a.id) == Live.I.likesOf(b.id) ? name(a, b) : Live.I.likesOf(b.id).compareTo(Live.I.likesOf(a.id)));
              case 3:
                list.sort((a, b) => a.at == b.at ? b.id.compareTo(a.id) : b.at.compareTo(a.at));
              default:
                list.sort(name);
            }
            return LayoutBuilder(builder: (c, box) {
              const side = 20.0, gap = 20.0;
              final cols = box.maxWidth >= 560 ? 4 : 3;
              final w = (box.maxWidth - side * 2 - gap * (cols - 1)) / cols;
              final rows = (list.length / cols).ceil();
              return ListView.builder(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 150),
                itemCount: rows + 2,
                itemBuilder: (c, r) {
                  if (r == 0) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: SearchPill(controller: _c, hint: 'ابحث عن كتاب', autofocus: false, onChanged: (_) => setState(() {}))),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                        child: LensTabs(items: const ['الاسم', 'القسم', 'الأكثر إعجابًا', 'الأحدث'], selected: _by, onChanged: (i) => setState(() => _by = i)),
                      ),
                    ]);
                  }
                  if (r == rows + 1) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Center(child: Text(list.isEmpty ? 'لا كتاب بهذا الاسم' : booksOf(list.length), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context)))),
                    );
                  }
                  final part = list.skip((r - 1) * cols).take(cols).toList();
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(side, 0, side, 22),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (var i = 0; i < part.length; i++) ...[if (i > 0) const SizedBox(width: gap), ShelfBook(part[i], width: w)],
                    ]),
                  );
                },
              );
            });
          },
        ),
      );
}

class _SectionTile extends StatelessWidget {
  final String cat;
  final int n;
  const _SectionTile(this.cat, this.n);
  @override
  Widget build(BuildContext context) {
    final look = lookOf(cat);
    return Pulse(
      low: 0.96,
      child: Material(
        color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            push(context, SectionPage(cat));
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(children: [
              IconSquare(look.$1, color: look.$2, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(cat, maxLines: 1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.4))),
                  Text(booksOf(n), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Every book of one section, standing in rows like a bookcase.
class SectionPage extends StatelessWidget {
  final String cat;
  const SectionPage(this.cat, {super.key});
  @override
  Widget build(BuildContext context) {
    final list = Content.I.byCat[cat] ?? const <Book>[];
    return Scaffold(
      appBar: AppBar(title: Text(cat)),
      body: LayoutBuilder(builder: (c, box) {
        const side = 20.0, gap = 20.0;
        final cols = box.maxWidth >= 560 ? 4 : 3;
        final w = (box.maxWidth - side * 2 - gap * (cols - 1)) / cols;
        return ListView(
          padding: EdgeInsets.fromLTRB(side, 14, side, barRoom(context) + 150),
          children: [
            Wrap(spacing: gap, runSpacing: 22, children: [for (final b in list) ShelfBook(b, width: w)]),
            const SizedBox(height: 24),
            Center(child: Text(booksOf(list.length), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedOf(context)))),
          ],
        );
      }),
    );
  }
}
