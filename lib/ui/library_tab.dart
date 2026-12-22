import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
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
