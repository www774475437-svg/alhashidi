import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/content.dart';
import '../services/account.dart';
import '../services/live.dart';
import '../services/store.dart';
import 'book_page.dart';
import 'book_reader.dart';
import 'covers.dart';
import 'kit.dart';
import 'posts.dart';
import 'quote.dart';
import 'reader.dart';

Future<void> openLink(BuildContext c, String url) async {
  try {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && c.mounted) toast(c, 'تعذّر فتح الرابط.', bad: true);
  } catch (_) {
    if (c.mounted) toast(c, 'تعذّر فتح الرابط.', bad: true);
  }
}

/// Opens the phone's own sharing sheet. The iPhone asks where on the screen it rises from, and without that it
/// does not open at all, so the place of the pressed button is always given.
Future<void> shareIt(BuildContext c, String text) async {
  Rect? from;
  final box = c.findRenderObject();
  if (box is RenderBox && box.hasSize && box.size.width > 0) {
    from = box.localToGlobal(Offset.zero) & box.size;
    final screen = Offset.zero & MediaQuery.of(c).size;
    from = from.overlaps(screen) ? from.intersect(screen) : null;
  }
  from ??= Rect.fromCenter(center: MediaQuery.of(c).size.center(Offset.zero), width: 40, height: 40);
  try {
    await SharePlus.instance.share(ShareParams(text: text, sharePositionOrigin: from));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (c.mounted) toast(c, 'نُسخ النص، فالصقه حيث شئت');
  }
}

/// The links that are sent: under the sheikh's own address, or the free one when his does not answer.
String linkOfBook(Book b, {int page = 0}) => '${Live.I.site}/k/${b.id}${page > 1 ? '/$page' : ''}';
String linkOfPost(Post p) => '${Live.I.site}/d/${p.id}';
String shareBook(Book b) => '${b.title}${b.sub.isEmpty ? '' : '\n${b.sub}'}\nتأليف الشيخ فيصل بن عبده قائد الحاشدي\n\n${linkOfBook(b)}';

/// Opens what a shared link or a notice speaks of: «k/b05/12» a book and its page, «d/10000001» a durra.
Future<bool> openRef(BuildContext c, String ref) async {
  final p = ref.split('/').where((x) => x.isNotEmpty).toList();
  if (p.length < 2) return false;
  if (p[0] == 'k') {
    var b = Content.I.byId[p[1]];
    if (b == null) {
      await Live.I.refresh();
      b = Content.I.byId[p[1]];
    }
    if (b == null || !c.mounted) return false;
    final at = p.length > 2 ? int.tryParse(p[2]) ?? 0 : 0;
    openBook(c, b);
    if (at > 1) readBook(c, b, page: at);
    return true;
  }
  if (p[0] == 'd') {
    final id = int.tryParse(p[1]);
    Post? find() => Content.I.posts.where((x) => x.id == id).firstOrNull;
    var d = find();
    if (d == null) {
      await Live.I.refresh();
      d = find();
    }
    if (d == null || !c.mounted) return false;
    openPost(c, d);
    return true;
  }
  return false;
}

Future<void> push(BuildContext c, Widget page) => Navigator.of(c).push<void>(MaterialPageRoute(builder: (_) => page));

/// A round crystal button at the top of a page, the same size and look as the way-back button.
class TopAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final String? tip;
  const TopAction(this.icon, {super.key, required this.onTap, this.color, this.tip});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 8),
        child: Center(child: GlassCircle(icon, size: 38, color: color, tip: tip, onTap: onTap)),
      );
}

/// The heading of a group on a main page, with an optional «الكل» beside it.
class SectionHead extends StatelessWidget {
  final String title;
  final VoidCallback? onAll;
  final String all;
  const SectionHead(this.title, {super.key, this.onAll, this.all = 'الكل'});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 14, 8),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.3))),
          if (onAll != null)
            TextButton(
              onPressed: onAll,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(all),
                const SizedBox(width: 2),
                Icon(CupertinoIcons.chevron_left, size: 14, color: toneOf(context)),
              ]),
            ),
        ]),
      );
}

/// A white rounded card, the same on every page.
class Sheet extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final VoidCallback? onTap;
  const Sheet({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.margin = const EdgeInsets.symmetric(horizontal: 16), this.onTap});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final body = Material(
      color: dark ? const Color(0xFF1C1C1E) : Colors.white,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onTap!();
              },
              child: Padding(padding: padding, child: child)),
    );
    return Padding(padding: margin, child: onTap == null ? body : Pulse(low: 0.98, child: body));
  }
}

/// A list of rows inside one white card, with thin lines between them.
class RowsCard extends StatelessWidget {
  final List<Widget> children;
  final double indent;
  const RowsCard({super.key, required this.children, this.indent = 84});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: dark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Padding(padding: EdgeInsetsDirectional.only(start: indent, end: 16), child: Container(height: 0.6, color: dark ? Colors.white12 : const Color(0x1F3C3C43))),
            children[i],
          ],
        ]),
      ),
    );
  }
}

/// Shown in the middle of a page while its list comes, or when it could not come.
class Waiting extends StatelessWidget {
  final bool failed;
  final VoidCallback? onRetry;
  final String? words;
  const Waiting({super.key, this.failed = false, this.onRetry, this.words});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: failed
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(CupertinoIcons.wifi_slash, size: 44, color: mutedOf(context)),
                  const SizedBox(height: 14),
                  Text(words ?? 'تأكد من اتصال الشبكة', textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                  if (onRetry != null) ...[
                    const SizedBox(height: 16),
                    SizedBox(width: 170, child: SoftButton(label: 'أعد المحاولة', soft: true, height: 46, onTap: onRetry)),
                  ],
                ])
              : SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.6, color: toneOf(context))),
        ),
      );
}

/// A quiet page for a list that has nothing in it yet.
class Nothing extends StatelessWidget {
  final IconData icon;
  final String words;
  const Nothing(this.icon, this.words, {super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 46, color: mutedOf(context).withValues(alpha: 0.7)),
            const SizedBox(height: 14),
            Text(words, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.7, fontWeight: FontWeight.w500, color: mutedOf(context))),
          ]),
        ),
      );
}


const kAppName = 'الشيخ فيصل الحاشدي';

/// The colour and the sign of each section of the books.
(IconData, Color) lookOf(String cat) => switch (cat) {
      'العقيدة والمنهج' => (CupertinoIcons.shield_lefthalf_fill, const Color(0xFF7A4B2A)),
      'السيرة والحديث' => (CupertinoIcons.moon_fill, const Color(0xFF2F6B5E)),
      'الفقه والعبادات' => (CupertinoIcons.compass_fill, const Color(0xFF2C5E8C)),
      'القرآن وحفظه' => (CupertinoIcons.book_fill, const Color(0xFF1F6F54)),
      'الخطب والمواعظ' => (CupertinoIcons.mic_fill, const Color(0xFF8C2F39)),
      'الآداب والأخلاق' => (CupertinoIcons.heart_fill, const Color(0xFF8A5E24)),
      'الأسرة والمشاعر' => (CupertinoIcons.house_fill, const Color(0xFF9A4F6B)),
      'اللغة والأدب' => (CupertinoIcons.pencil_outline, const Color(0xFF5B4B8A)),
      'الفوائد والمنتقيات' => (CupertinoIcons.lightbulb_fill, const Color(0xFF5C6B2E)),
      _ => (CupertinoIcons.square_stack_3d_up_fill, const Color(0xFF48484A)),
    };

/// A book as it stands on a shelf: its own printed cover, with the binding's fold on its side, the
/// edge of its pages, and its shadow under it. A book whose cover is not at hand gets a drawn one.
class BookCover extends StatelessWidget {
  final Book? b;
  final String? asset; // a cover that is not a book of the list: the biography
  final double width;
  const BookCover(this.b, {super.key, this.width = 120, this.asset});

  @override
  Widget build(BuildContext context) {
    final h = width * 1.43;
    final dark = isDark(context);
    final img = asset ?? ((b?.cover ?? false) ? b!.asset : null);
    final r = BorderRadius.horizontal(right: Radius.circular(width * 0.022), left: Radius.circular(width * 0.045));
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.55 : 0.22), blurRadius: width * 0.13, offset: Offset(-width * 0.03, width * 0.07)),
          BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.4 : 0.10), blurRadius: 2, offset: const Offset(0, 1)),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(fit: StackFit.expand, children: [
          if (b != null && b!.coverUrl.isNotEmpty)
            NetCover(b!.coverUrl, orElse: _Drawn(b, width))
          else if (img != null)
            Image.asset(img, fit: BoxFit.cover, alignment: Alignment.topCenter, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => _Drawn(b, width))
          else
            _Drawn(b, width),
          // the fold of the binding: an Arabic book is bound on its right side
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: width * 0.11,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, stops: [0, 0.35, 0.55, 1], colors: [
                  Color(0x40000000),
                  Color(0x0A000000),
                  Color(0x30FFFFFF),
                  Color(0x00FFFFFF),
                ]),
              ),
            ),
          ),
          // the light that falls across a printed cover
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF), Color(0x14000000)]),
              ),
            ),
          ),
          // the edge of the pages
          Positioned(left: 0, top: 0, bottom: 0, width: 1.2, child: ColoredBox(color: Colors.white.withValues(alpha: 0.55))),
        ]),
      ),
    );
  }
}

/// A cover drawn by the app, in the colour of the book's section, for a book whose own cover is not at hand.
class _Drawn extends StatelessWidget {
  final Book? b;
  final double width;
  const _Drawn(this.b, this.width);
  @override
  Widget build(BuildContext context) {
    final base = lookOf(b?.cat ?? '').$2;
    final k = (b?.id.hashCode ?? 0).abs() % 3;
    final c = k == 0 ? base : (k == 1 ? Color.lerp(base, const Color(0xFF14181F), 0.30)! : Color.lerp(base, const Color(0xFF2F6B5E), 0.38)!);
    const gold = Color(0xFFE6CF9A);
    final title = b?.title ?? '';
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color.lerp(c, Colors.white, 0.10)!, c, Color.lerp(c, Colors.black, 0.30)!]),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(width * 0.075, width * 0.075, width * 0.14, width * 0.075),
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: gold.withValues(alpha: 0.75), width: width > 90 ? 1.1 : 0.8), borderRadius: BorderRadius.circular(width * 0.04)),
          child: Padding(
            padding: EdgeInsets.all(width * 0.035),
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: gold.withValues(alpha: 0.35), width: 0.7), borderRadius: BorderRadius.circular(width * 0.028)),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: width * 0.05, vertical: width * 0.08),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Expanded(
                    child: Center(
                      child: Text(title,
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                              fontFamily: 'Ruqaa',
                              fontSize: width * (title.length > 30 ? 0.115 : (title.length > 18 ? 0.14 : 0.175)),
                              height: 1.5,
                              color: const Color(0xFFF7EBCF))),
                    ),
                  ),
                  if (width >= 84) ...[
                    Container(width: width * 0.2, height: 1, color: gold.withValues(alpha: 0.6)),
                    SizedBox(height: width * 0.04),
                    Text('فيصل الحاشدي',
                        maxLines: 1,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(fontSize: width * 0.078, fontWeight: FontWeight.w700, color: gold.withValues(alpha: 0.95), height: 1.3)),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A thin line of how far he read in a book.
class ProgressLine extends StatelessWidget {
  final double value;
  final double height;
  const ProgressLine(this.value, {super.key, this.height = 4});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: isDark(context) ? Colors.white12 : const Color(0x14000000),
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0).toDouble(),
            child: DecoratedBox(decoration: BoxDecoration(gradient: toneGrad(context, begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd)), child: const SizedBox.expand()),
          ),
        ),
      );
}

void openBook(BuildContext c, Book b) => push(c, BookPage(b));
void openTarjama(BuildContext c, {int? page}) =>
    Navigator.of(c).push(MaterialPageRoute(settings: const RouteSettings(name: 'reader'), builder: (_) => ReaderPage(page: page)));
void openPost(BuildContext c, Post p) => push(c, PostPage(p));

/// Opens a book to be read inside the app. (On the website the book opens from where it is published.)
void readBook(BuildContext c, Book b, {int? page}) {
  if (kIsWeb) {
    openLink(c, b.url);
    return;
  }
  Navigator.of(c).push(MaterialPageRoute(settings: const RouteSettings(name: 'reader'), builder: (_) => BookReaderPage(b, page: page)));
}

/// A book standing by itself on a shelf, with its name under it.
class ShelfBook extends StatelessWidget {
  final Book b;
  final double width;
  const ShelfBook(this.b, {super.key, this.width = 116});
  @override
  Widget build(BuildContext context) => Pulse(
        low: 0.96,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            openBook(context, b);
          },
          child: SizedBox(
            width: width,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Stack(children: [
                BookCover(b, width: width),
                Positioned(left: 6, bottom: 6, child: LikePill(b)),
                if (b.at > DateTime.now().millisecondsSinceEpoch - 21 * 86400000) const Positioned(right: 8, top: 8, child: NewMark()),
              ]),
              const SizedBox(height: 12),
              Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.45)),
            ]),
          ),
        ),
      );
}

/// «جديد» on a book the sheikh added in the last weeks.
class NewMark extends StatelessWidget {
  const NewMark({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xFF2E8B63), borderRadius: BorderRadius.circular(10)),
        child: const Text('جديد', textScaler: TextScaler.noScaling, style: TextStyle(color: Colors.white, fontSize: 11, height: 1.5, fontWeight: FontWeight.w800)),
      );
}

/// The heart on a book: how many liked it, and one press to like it or take that back.
class LikePill extends StatelessWidget {
  final Book b;
  final bool big;
  const LikePill(this.b, {super.key, this.big = false});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Live.I,
        builder: (context, _) {
          final on = Live.I.mine.contains(b.id), n = Live.I.likesOf(b.id);
          final dark = isDark(context);
          return Semantics(
            button: true,
            label: on ? 'أعجبك هذا الكتاب، عدد المعجبين $n' : 'أعجبني، عدد المعجبين $n',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                HapticFeedback.lightImpact();
                final e = await Live.I.toggleLike(b.id);
                if (e != null && context.mounted) toast(context, e, bad: true);
              },
              child: Padding(
                padding: EdgeInsets.all(big ? 0 : 2),
                child: Container(
                  height: big ? 38 : 28,
                  padding: EdgeInsets.symmetric(horizontal: big ? 14 : 8),
                  decoration: BoxDecoration(
                    color: big ? (dark ? const Color(0xFF1C1C1E) : Colors.white) : const Color(0xB3141210),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                      child: Icon(on ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                          key: ValueKey(on), size: big ? 20 : 15, color: on ? const Color(0xFFFF4D5E) : (big ? mutedOf(context) : Colors.white)),
                    ),
                    if (n > 0 || big) ...[
                      SizedBox(width: big ? 7 : 4),
                      Text(big && n == 0 ? 'أعجبني' : '$n',
                          textScaler: big ? null : TextScaler.noScaling,
                          style: TextStyle(fontSize: big ? 15 : 12.5, height: 1.2, fontWeight: FontWeight.w800, color: big ? inkOf(context) : Colors.white)),
                    ],
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

/// Under a durra: the book it was taken from. One press opens the very page.
class FromBook extends StatelessWidget {
  final Book b;
  final int page;
  const FromBook(this.b, this.page, {super.key});
  @override
  Widget build(BuildContext context) {
    final tone = toneOf(context);
    return Pulse(
      low: 0.95,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          page > 0 ? readBook(context, b, page: page) : openBook(context, b);
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
          decoration: BoxDecoration(gradient: toneGrad(context, alpha: isDark(context) ? 0.2 : 0.1), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.book_fill, size: 15, color: tone),
            const SizedBox(width: 7),
            Flexible(child: Text(page > 0 ? '${b.title} · ص $page' : b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.8, height: 1.5, fontWeight: FontWeight.w800, color: tone))),
          ]),
        ),
      ),
    );
  }
}

/// A book as a row in a list.
class BookTile extends StatelessWidget {
  final Book b;
  const BookTile(this.b, {super.key});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          openBook(context, b);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(children: [
            BookCover(b, width: 52),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.45)),
                if (b.sub.isNotEmpty)
                  Text(b.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.6, color: mutedOf(context))),
                const SizedBox(height: 2),
                Text('${b.cat} · ${pagesOf(b.pages)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: mutedOf(context))),
              ]),
            ),
            Icon(CupertinoIcons.chevron_left, size: 16, color: mutedOf(context).withValues(alpha: 0.6)),
          ]),
        ),
      );
}

String shareOf(Post p) {
  final b = StringBuffer();
  if (p.head.isNotEmpty) b.writeln(p.head);
  b.writeln(p.text);
  final book = Content.I.byId[p.book];
  if (book != null) {
    b.writeln('\nمن كتاب «${book.title}»${p.page > 0 ? '، صفحة ${p.page}' : ''}');
    if (p.own) b.writeln('للشيخ فيصل الحاشدي');
  } else if (p.own) {
    b.writeln('\nالشيخ فيصل الحاشدي');
  }
  return b.toString().trim();
}

/// The small round buttons under a pearl or an article: keep, copy, share.
class PostActions extends StatelessWidget {
  final Post p;
  const PostActions(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final on = Store.I.favPosts.contains(p.id);
    Widget btn(IconData i, String tip, void Function(BuildContext c) f, {Color? color}) => Padding(
          padding: const EdgeInsetsDirectional.only(start: 6),
          child: Tooltip(
            message: tip,
            child: Pulse(
              low: 0.86,
              child: Builder(
                builder: (at) => InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  f(at);
                },
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: isDark(context) ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF2F2F7)),
                  child: Icon(i, size: 18, color: color ?? inkOf(context).withValues(alpha: 0.78)),
                ),
              )),
            ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(on ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark, on ? 'محفوظ' : 'حفظ', (_) {
        final now = Store.I.togglePost(p.id);
        toast(context, now ? 'حُفظ في محفوظاتي' : 'أزيل من محفوظاتي');
      }, color: on ? toneOf(context) : null),
      btn(CupertinoIcons.doc_on_doc, 'نسخ', (_) {
        Clipboard.setData(ClipboardData(text: shareOf(p)));
        toast(context, 'نُسخ النص');
      }),
      btn(CupertinoIcons.share, 'مشاركة', (at) => shareIt(at, p.short ? '${shareOf(p)}\n\n${linkOfPost(p)}' : '${shareOf(p)}\n\n${Live.I.site}')),
      if (p.short && Account.I.can('durar')) btn(CupertinoIcons.ellipsis, 'تعديل أو حذف', (at) => staffPost(at, p)),
    ]);
  }
}

/// A pearl: a short piece shown whole, in the letters of a book.
class PearlCard extends StatelessWidget {
  final Post p;
  final int? lines; // on the first page a long pearl shows its first lines, and opens whole
  const PearlCard(this.p, {super.key, this.lines});
  @override
  Widget build(BuildContext context) {
    final book = Content.I.byId[p.book];
    return Sheet(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      onTap: () => openPost(context, p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(gradient: toneGrad(context, alpha: isDark(context) ? 0.2 : 0.13), borderRadius: BorderRadius.circular(20)),
            child: ToneShade(child: Text(p.own ? 'من درر الشيخ' : 'من منتقياته', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
          ),
          const Spacer(),
          Opacity(opacity: 0.4, child: const ToneShade(child: Icon(CupertinoIcons.quote_bubble_fill, size: 20))),
        ]),
        if (p.head.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(p.head, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, height: 1.5)),
        ],
        const SizedBox(height: 8),
        Text(p.text.replaceAll(RegExp(r'\n\s*\n'), '\n'),
            maxLines: lines, overflow: lines == null ? null : TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Amiri', fontSize: 19.5, height: 1.95, color: inkOf(context))),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: book == null
                  ? Text(p.own ? 'الشيخ فيصل الحاشدي' : 'من قناة الشيخ', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context)))
                  : FromBook(book, p.page),
            ),
          ),
          PostActions(p),
        ]),
      ]),
    );
  }
}

/// An article: its heading, its first words, and how long it takes to read.
class ArticleCard extends StatelessWidget {
  final Post p;
  const ArticleCard(this.p, {super.key});
  @override
  Widget build(BuildContext context) => Sheet(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        onTap: () => openPost(context, p),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconSquare(CupertinoIcons.doc_text_fill, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.head.isEmpty ? 'مقال' : p.head, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
              const SizedBox(height: 4),
              Text(p.lead, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.75, fontWeight: FontWeight.w500, color: mutedOf(context))),
              const SizedBox(height: 8),
              Text('مقال · ${p.minutes == 1 ? 'دقيقة للقراءة' : (p.minutes == 2 ? 'دقيقتان للقراءة' : '${p.minutes} دقائق للقراءة')}',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: toneOf(context))),
            ]),
          ),
        ]),
      );
}
