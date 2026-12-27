import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../services/live.dart';
import '../services/store.dart';
import 'kit.dart';
import 'library_tab.dart';
import 'news.dart';
import 'parts.dart';
import 'posts.dart';
import 'search.dart';
import 'tarjama_page.dart';

/// The first page: the sheikh's biography first, then his pearls, books, shelves and articles woven
/// together, so whoever scrolls keeps meeting something different.
class HomeTab extends StatelessWidget {
  final VoidCallback onLibrary, onAsk;
  final ScrollController controller;
  const HomeTab({super.key, required this.onLibrary, required this.onAsk, required this.controller});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Content.I, Store.I, Live.I]),
        builder: (context, _) {
          final lib = Content.I;
          final top = MediaQuery.of(context).padding.top;
          if (!lib.ready) {
            return Column(children: [
              SizedBox(height: top),
              const _Head(),
              Expanded(child: Waiting(failed: lib.failed, onRetry: lib.load, words: 'تعذّر فتح المحتوى')),
            ]);
          }
          final feed = uiAsk ? lib.feed : [for (final f in lib.feed) if (f.kind != 'ask') f];
          final last = Store.I.recent.isEmpty ? null : Store.I.recent.first;
          final lastBook = last == null ? null : lib.byId[last];
          final at = last == null ? null : Store.I.places[last];
          final total = lastBook?.pages ?? lib.tarjama.pages;
          final lead = <Widget>[
            const _Head(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: _SearchDoor(onTap: () => push(context, const SearchPage())),
            ),
            if (last != null && at != null && at > 1 && (lastBook != null || last == 'tarjama'))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Sheet(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  onTap: () => lastBook != null ? readBook(context, lastBook) : openTarjama(context),
                  child: Row(children: [
                    lastBook != null ? BookCover(lastBook, width: 40) : const BookCover(null, asset: 'assets/covers/tarjama.webp', width: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(lastBook != null ? 'تابع قراءة «${lastBook.title}»' : 'تابع قراءة الترجمة', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        ProgressLine(total > 0 ? at / total : 0),
                        const SizedBox(height: 5),
                        Text('وصلت إلى الصفحة $at من $total', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Icon(CupertinoIcons.chevron_left, size: 16, color: mutedOf(context)),
                  ]),
                ),
              ),
          ];
          return ListView.builder(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
            itemCount: lead.length + feed.length,
            itemBuilder: (c, i) {
              if (i < lead.length) return lead[i];
              final f = feed[i - lead.length];
              return Padding(padding: const EdgeInsets.only(top: 14), child: _card(c, f));
            },
          );
        },
      );

  Widget _card(BuildContext c, FeedItem f) => switch (f.kind) {
        'tarjama' => const TarjamaCard(),
        'post' => f.post!.short ? PearlCard(f.post!, lines: 8) : ArticleCard(f.post!),
        'book' => _BookCard(f.book!),
        'shelf' => _Shelf(f.cat),
        'facts' => _Facts(onLibrary: onLibrary),
        'ask' => _AskCard(onAsk: onAsk),
        'loved' => const _Loved(),
        _ => const SizedBox.shrink(),
      };
}

class _Head extends StatelessWidget {
  const _Head();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
        child: Row(children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 10, offset: Offset(0, 3))]),
            clipBehavior: Clip.antiAlias,
            child: Image.asset('assets/images/icon.png', fit: BoxFit.cover),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: ToneShade(child: Text(kAppName, maxLines: 1, style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.3)))),
              Text('كتبه، وترجمته، ودرره', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.5, color: mutedOf(context))),
            ]),
          ),
          const SizedBox(width: 12),
          const NewsBell(),
        ]),
      );
}

class _SearchDoor extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchDoor({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Pulse(
      low: 0.98,
      child: Material(
        color: dark ? Colors.white.withValues(alpha: 0.09) : const Color(0x14767680),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(CupertinoIcons.search, size: 20, color: mutedOf(context)),
              const SizedBox(width: 8),
              Text('ابحث في الكتب والدرر والمقالات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: mutedOf(context))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A book put forward on the first page: its printed cover, and beside it what it is.
class _BookCard extends StatelessWidget {
  final Book b;
  const _BookCard(this.b);
  @override
  Widget build(BuildContext context) {
    final look = lookOf(b.cat);
    return Sheet(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      onTap: () => openBook(context, b),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        BookCover(b, width: 104),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const ToneShade(child: Text('من كتب الشيخ', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
            const SizedBox(height: 4),
            Text(b.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.45)),
            if (b.sub.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(b.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.6, fontWeight: FontWeight.w500, color: mutedOf(context))),
              ),
            const SizedBox(height: 10),
            Row(children: [
              IconSquare(look.$1, color: look.$2, size: 24),
              const SizedBox(width: 8),
              Flexible(child: Text('${b.cat} · ${pagesOf(b.pages)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context)))),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// A shelf of one section across the page.
class _Shelf extends StatelessWidget {
  final String cat;
  const _Shelf(this.cat);
  @override
  Widget build(BuildContext context) {
    final list = Content.I.byCat[cat] ?? const <Book>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 0),
        child: SectionHead(cat, onAll: () => push(context, SectionPage(cat))),
      ),
      SizedBox(
        height: 116 * 1.43 + 66,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(width: 18),
          itemBuilder: (_, i) => ShelfBook(list[i]),
        ),
      ),
    ]);
  }
}

/// The books readers liked most. It appears once there are enough of them to say so.
class _Loved extends StatelessWidget {
  const _Loved();
  @override
  Widget build(BuildContext context) {
    final list = Content.I.books.where((b) => Live.I.likesOf(b.id) > 0).toList()..sort((a, b) => Live.I.likesOf(b.id).compareTo(Live.I.likesOf(a.id)));
    if (list.length < 3) return const SizedBox.shrink();
    final top = list.take(12).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead('الأكثر إعجابًا', onAll: () => push(context, const AllBooksPage(first: 2))),
      SizedBox(
        height: 116 * 1.43 + 66,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
          itemCount: top.length,
          separatorBuilder: (_, __) => const SizedBox(width: 18),
          itemBuilder: (_, i) => ShelfBook(top[i]),
        ),
      ),
    ]);
  }
}

/// Three numbers that say what is in the app, each a door to its place.
class _Facts extends StatelessWidget {
  final VoidCallback onLibrary;
  const _Facts({required this.onLibrary});
  @override
  Widget build(BuildContext context) {
    final lib = Content.I;
    Widget cell(String n, String label, IconData icon, VoidCallback onTap) => Expanded(
          child: Pulse(
            low: 0.95,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  ToneShade(child: Icon(icon, size: 22)),
                  const SizedBox(height: 6),
                  Text(n, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2)),
                  Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                ]),
              ),
            ),
          ),
        );
    return Sheet(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(children: [
        cell('${lib.books.length}', 'كتابًا', CupertinoIcons.book_fill, onLibrary),
        cell('${lib.pearls.length}', 'درّة وفائدة', CupertinoIcons.quote_bubble_fill, () => push(context, const PostsPage(first: 0))),
        cell('${lib.articles.length}', 'مقالًا', CupertinoIcons.doc_text_fill, () => push(context, const PostsPage(first: 2))),
      ]),
    );
  }
}

class _AskCard extends StatelessWidget {
  final VoidCallback onAsk;
  const _AskCard({required this.onAsk});
  @override
  Widget build(BuildContext context) => Sheet(
        onTap: onAsk,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Row(children: [
          const IconSquare(CupertinoIcons.chat_bubble_text_fill, color: Color(0xFF2E8B63), size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('اسأل الشيخ', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('اكتب سؤالك ليصل إلى الشيخ', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: mutedOf(context))),
            ]),
          ),
          Icon(CupertinoIcons.chevron_left, size: 16, color: mutedOf(context)),
        ]),
      );
}
