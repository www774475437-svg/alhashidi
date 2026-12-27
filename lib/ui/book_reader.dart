import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import '../data/content.dart';
import '../services/shelf.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';
import 'quote.dart';

/// A book of the sheikh read inside the app, in its own printed pages. The first time it is
/// opened the book is brought to the phone, and after that it opens at once, with no network.
class BookReaderPage extends StatefulWidget {
  final Book b;
  final int? page;
  const BookReaderPage(this.b, {super.key, this.page});
  @override
  State<BookReaderPage> createState() => _BookReaderPageState();
}

class _BookReaderPageState extends State<BookReaderPage> {
  Book get b => widget.b;
  PdfDocument? _doc;
  bool _failed = false, _bars = true, _fetching = false;
  int _pages = 0;
  late int _page = widget.page ?? Store.I.places[b.id] ?? 1;
  PageController? _pc;

  // the pages already drawn, the nearest ones kept
  final Map<int, Uint8List> _drawn = {};
  final Map<int, Future<Uint8List?>> _drawing = {};
  Future<void> _line = Future.value(); // the renderer takes one page at a time

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _failed = false);
    if (!Shelf.I.has(b.fileId)) {
      setState(() => _fetching = true);
      final ok = await Shelf.I.fetch(b);
      if (!mounted) return;
      setState(() => _fetching = false);
      if (!ok) {
        setState(() => _failed = true);
        return;
      }
    }
    try {
      final d = await PdfDocument.openFile(Shelf.I.pathOf(b.fileId));
      if (!mounted) {
        d.close();
        return;
      }
      setState(() {
        _doc = d;
        _pages = d.pagesCount;
        _page = _page.clamp(1, _pages);
        _pc = PageController(initialPage: _page - 1);
      });
      Store.I.keepPlace(b.id, _page);
    } catch (_) {
      // a file that does not open is not a book: it is removed so the next try brings it afresh
      await Shelf.I.remove(b.fileId);
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _pc?.dispose();
    final d = _doc;
    _doc = null;
    _line.whenComplete(() => d?.close());
    super.dispose();
  }

  Future<Uint8List?> _draw(int n, double wide) {
    final have = _drawn[n];
    if (have != null) return Future.value(have);
    return _drawing[n] ??= () {
      final done = Completer<Uint8List?>();
      _line = _line.then((_) async {
        Uint8List? out;
        try {
          final d = _doc;
          if (d != null) {
            final p = await d.getPage(n);
            final w = wide.clamp(700.0, 1700.0);
            final img = await p.render(width: w, height: w * p.height / p.width, format: PdfPageImageFormat.jpeg, backgroundColor: '#FFFFFF', quality: 90);
            await p.close();
            out = img?.bytes;
          }
        } catch (_) {
          out = null;
        }
        if (out != null) {
          _drawn[n] = out;
          // only the pages around where he is stay in memory
          if (_drawn.length > 7) {
            final far = _drawn.keys.toList()..sort((a, c) => (c - _page).abs().compareTo((a - _page).abs()));
            _drawn.remove(far.first);
          }
        }
        _drawing.remove(n);
        done.complete(out);
      });
      return done.future;
    }();
  }

  void _setPage(int p) {
    setState(() => _page = p);
    Store.I.keepPlace(b.id, p);
  }

  Future<void> _quote() async {
    final image = await _draw(_page, MediaQuery.of(context).size.width * MediaQuery.of(context).devicePixelRatio * 1.25);
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: 'reader'), builder: (_) => QuotePage(b, _page, image: image)));
  }

  Future<void> _goTo() async {
    final c = TextEditingController();
    final p = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('اذهب إلى صفحة'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(hintText: 'من 1 إلى $_pages'),
          onSubmitted: (v) => Navigator.pop(d, int.tryParse(v)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, int.tryParse(c.text)), child: const Text('اذهب')),
        ],
      ),
    );
    if (p != null && _pc != null) _pc!.jumpToPage(p.clamp(1, _pages) - 1);
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final mq = MediaQuery.of(context);
    final top = mq.padding.top;
    final tone = toneOf(context);
    final ground = dark ? Colors.black : const Color(0xFFE9E9EE);
    final wide = mq.size.width * mq.devicePixelRatio * 1.25;

    Widget body;
    if (_failed) {
      body = Waiting(failed: true, onRetry: _start, words: 'تعذّر إحضار الكتاب\nتأكد من اتصال الشبكة');
    } else if (_doc == null) {
      final note = Shelf.I.progressOf(b.fileId);
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            BookCover(b, width: 132),
            const SizedBox(height: 30),
            if (_fetching && note != null)
              ValueListenableBuilder<double>(
                valueListenable: note,
                builder: (_, v, __) => Column(children: [
                  SizedBox(width: 220, child: ProgressLine(v, height: 6)),
                  const SizedBox(height: 14),
                  Text('يُحضَر الكتاب إلى جهازك  ${(v * 100).round()}%', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: inkOf(context))),
                  const SizedBox(height: 4),
                  Text('مرة واحدة، ثم يُفتح بلا شبكة', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: mutedOf(context))),
                ]),
              )
            else
              SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.6, color: tone)),
          ]),
        ),
      );
    } else {
      body = PageView.builder(
        controller: _pc,
        itemCount: _pages,
        onPageChanged: (i) => _setPage(i + 1),
        itemBuilder: (c, i) => GestureDetector(
          onTap: () => setState(() => _bars = !_bars),
          child: ColoredBox(
            color: ground,
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.only(top: top + 74, bottom: 112),
                  child: FutureBuilder<Uint8List?>(
                    future: _draw(i + 1, wide),
                    builder: (c, s) {
                      if (s.data == null) {
                        return s.connectionState == ConnectionState.done
                            ? Text('تعذّر عرض هذه الصفحة', style: TextStyle(color: mutedOf(context), fontWeight: FontWeight.w600))
                            : SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: tone));
                      }
                      return DecoratedBox(
                        decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 14, offset: Offset(0, 4))]),
                        child: Image.memory(s.data!, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final ready = _doc != null;
    final marked = Store.I.marked(b.id, _page);
    return Scaffold(
      backgroundColor: ground,
      body: Stack(children: [
        Positioned.fill(child: body),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + 92,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _bars ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.72, 1], colors: [ground, ground, ground.withValues(alpha: 0)]),
                ),
              ),
            ),
          ),
        ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          top: _bars ? top + 8 : -90,
          left: 14,
          right: 14,
          child: Row(children: [
            GlassCircle(CupertinoIcons.chevron_right, size: 46, tip: 'رجوع', onTap: () {
              if (_fetching) Shelf.I.cancel(b.fileId);
              Navigator.of(context).maybePop();
            }),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.4)),
                  if (ready) Text('صفحة $_page من $_pages', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: tone, height: 1.5)),
                ]),
              ),
            ),
            if (ready)
              GlassCircle(marked ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark, size: 46, color: marked ? tone : null, tip: marked ? 'أزل العلامة' : 'علّم الصفحة', onTap: () {
                final on = Store.I.toggleMark(b.id, _page);
                setState(() {});
                toast(context, on ? 'وُضعت علامة على الصفحة $_page' : 'أزيلت العلامة');
              })
            else
              const SizedBox(width: 46),
          ]),
        ),
        if (ready)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            bottom: _bars ? mq.padding.bottom + 16 : -110,
            left: 14,
            right: 14,
            child: Row(children: [
              Expanded(
                child: Glass(
                  radius: 27,
                  tint: 0.9,
                  child: SizedBox(
                    height: 54,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(trackHeight: 4, overlayShape: SliderComponentShape.noOverlay, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Slider(
                            value: _page.toDouble().clamp(1, _pages.toDouble()),
                            min: 1,
                            max: _pages < 2 ? 2 : _pages.toDouble(),
                            activeColor: tone,
                            inactiveColor: dark ? Colors.white24 : const Color(0x22000000),
                            onChanged: (v) => setState(() => _page = v.round()),
                            onChangeEnd: (v) => _pc?.jumpToPage(v.round() - 1),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GlassCircle(CupertinoIcons.text_quote, size: 54, tip: 'اقتباس من هذه الصفحة', onTap: _quote),
              const SizedBox(width: 8),
              GlassCircle(CupertinoIcons.number, size: 54, tip: 'اذهب إلى صفحة', onTap: _goTo),
            ]),
          ),
      ]),
    );
  }
}
