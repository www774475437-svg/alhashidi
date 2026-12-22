import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

const _kBook = 'tarjama';

/// The reader of the biography. The book opens as it was printed, in its scanned pages; under it he
/// chooses between that, the typed text of the same page, and one running text.
class ReaderPage extends StatefulWidget {
  final int? page;
  const ReaderPage({super.key, this.page});
  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final t = Content.I.tarjama;
  late int _page = (widget.page ?? Store.I.places[_kBook] ?? 1).clamp(1, t.pages);
  late int _mode = Store.I.readMode;
  late PageController _pc = PageController(initialPage: _page - 1);
  final _scroll = ScrollController();
  late final List<int> _typed = t.text.keys.toList()..sort();
  late final Map<int, GlobalKey> _keys = {for (final p in _typed) p: GlobalKey()};
  bool _bars = true;

  @override
  void initState() {
    super.initState();
    if (_mode == 2) WidgetsBinding.instance.addPostFrameCallback((_) => _jumpRunning(_page));
  }

  @override
  void dispose() {
    _pc.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _setPage(int p) {
    if (p == _page) return;
    setState(() => _page = p);
    Store.I.keepPlace(_kBook, p);
  }

  void _setMode(int m) {
    if (m == _mode) return;
    HapticFeedback.selectionClick();
    Store.I.setReadMode(m);
    setState(() {
      _mode = m;
      _bars = true;
      if (m != 2) {
        _pc.dispose();
        _pc = PageController(initialPage: _page - 1);
      }
    });
    if (m == 2) WidgetsBinding.instance.addPostFrameCallback((_) => _jumpRunning(_page));
  }

  void _go(int p) {
    p = p.clamp(1, t.pages);
    if (_mode == 2) {
      setState(() => _page = p);
      Store.I.keepPlace(_kBook, p);
      _jumpRunning(p);
    } else {
      _pc.jumpToPage(p - 1);
    }
  }

  /// In the running text: the nearest typed page at or after the asked one.
  void _jumpRunning(int p) {
    final at = _typed.firstWhere((x) => x >= p, orElse: () => _typed.last);
    final c = _keys[at]?.currentContext;
    if (c != null) Scrollable.ensureVisible(c, alignment: 0, duration: const Duration(milliseconds: 1));
  }

  /// In the running text: the page whose words are at the top of the screen now.
  void _readRunning() {
    final top = MediaQuery.of(context).padding.top + 80;
    var cur = _typed.first;
    for (final p in _typed) {
      final box = _keys[p]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) continue;
      if (box.localToGlobal(Offset.zero).dy <= top) cur = p;
    }
    if (cur != _page) {
      setState(() => _page = cur);
      Store.I.keepPlace(_kBook, cur);
    }
  }

  /// The colour behind the page: grey behind a scanned page, the colour of paper behind typed text.
  Color _ground(bool dark) => dark ? Colors.black : (_mode == 0 ? const Color(0xFFE9E9EE) : const Color(0xFFFBF8F1));

  Future<void> _contents() async {
    final p = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => _Contents(current: _page),
    );
    if (p != null) _go(p);
  }

  Future<void> _search() async {
    final p = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => const _SearchText()));
    if (p != null) {
      if (_mode == 0) _setMode(1);
      WidgetsBinding.instance.addPostFrameCallback((_) => _go(p));
    }
  }

  Future<void> _font(BuildContext c) async {
    final v = await showGlassMenuFrom<int>(c, const [
      MenuItem(1, 'تكبير الخط', CupertinoIcons.plus),
      MenuItem(-1, 'تصغير الخط', CupertinoIcons.minus),
      MenuItem(0, 'الحجم المعتاد', CupertinoIcons.textformat_size),
    ]);
    if (v == null) return;
    Store.I.setFont(v == 0 ? 21 : Store.I.fontSize + v * 2);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final top = MediaQuery.of(context).padding.top;
    final marked = Store.I.marked(_kBook, _page);
    final tone = toneOf(context);

    Widget body;
    if (_mode == 2) {
      body = NotificationListener<ScrollEndNotification>(
        onNotification: (_) {
          _readRunning();
          return false;
        },
        child: SingleChildScrollView(
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(22, top + 84, 22, 150),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final p in _typed) ...[
              KeyedSubtree(key: _keys[p], child: _PageText(t.text[p]!, size: Store.I.fontSize)),
              _PageLine(p),
            ],
            const SizedBox(height: 10),
            Text('بقية الكتاب قصائد قيلت في الشيخ، وهي في صفحاته المصوّرة.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.8, fontWeight: FontWeight.w500, color: mutedOf(context))),
          ]),
        ),
      );
    } else {
      body = PageView.builder(
        controller: _pc,
        itemCount: t.pages,
        onPageChanged: (i) => _setPage(i + 1),
        itemBuilder: (c, i) {
          final p = i + 1;
          if (_mode == 0) {
            return GestureDetector(
              onTap: () => setState(() => _bars = !_bars),
              child: ColoredBox(
                color: dark ? Colors.black : const Color(0xFFE9E9EE),
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.only(top: top + 74, bottom: 112),
                      child: DecoratedBox(
                        decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 14, offset: Offset(0, 4))]),
                        child: Image.asset(t.image(p), fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
          if (!t.typed(p)) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(CupertinoIcons.doc_text, size: 44, color: mutedOf(context).withValues(alpha: 0.7)),
                  const SizedBox(height: 14),
                  Text('هذه الصفحة في صورتها المطبوعة فقط',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, height: 1.7, fontWeight: FontWeight.w600, color: mutedOf(context))),
                  const SizedBox(height: 16),
                  SizedBox(width: 210, child: SoftButton(label: 'اعرض الصفحة المصوّرة', soft: true, height: 46, onTap: () => _setMode(0))),
                ]),
              ),
            );
          }
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, top + 84, 22, 150),
            child: _PageText(t.text[p]!, size: Store.I.fontSize),
          );
        },
      );
    }

    return Scaffold(
      backgroundColor: _ground(dark),
      body: Stack(children: [
        Positioned.fill(child: body),
        // a soft band under the top buttons, so the words that scroll behind them do not show through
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
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.72, 1], colors: [_ground(dark), _ground(dark), _ground(dark).withValues(alpha: 0)]),
                ),
              ),
            ),
          ),
        ),
        // the top: the way back, where he is, and the page's own buttons
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          top: _bars ? top + 8 : -90,
          left: 14,
          right: 14,
          child: Row(children: [
            GlassCircle(CupertinoIcons.chevron_right, size: 46, tip: 'رجوع', onTap: () => Navigator.of(context).maybePop()),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(t.headOf(_page), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.4)),
                  Text('صفحة $_page من ${t.pages}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: tone, height: 1.5)),
                ]),
              ),
            ),
            Glass(
              radius: 23,
              tint: 0.9,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_mode != 0)
                  Builder(
                    builder: (c) => _BarBtn(CupertinoIcons.textformat_size, 'حجم الخط', () => _font(c)),
                  ),
                _BarBtn(marked ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark, marked ? 'أزل العلامة' : 'علّم الصفحة', () {
                  final on = Store.I.toggleMark(_kBook, _page);
                  setState(() {});
                  toast(context, on ? 'وُضعت علامة على الصفحة $_page' : 'أزيلت العلامة');
                }, color: marked ? tone : null),
              ]),
            ),
          ]),
        ),
        // the bottom: the contents, the three ways of reading, and the search
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          bottom: _bars ? MediaQuery.of(context).padding.bottom + 16 : -110,
          left: 14,
          right: 14,
          child: Row(children: [
            GlassCircle(CupertinoIcons.list_bullet, size: 54, tip: 'المحتويات', onTap: _contents),
            const SizedBox(width: 10),
            Expanded(
              child: Glass(
                radius: 27,
                tint: 0.9,
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: LensTabs(items: const ['مصوّر', 'نص الصفحة', 'نص متصل'], selected: _mode, onChanged: _setMode, height: 44),
                ),
              ),
            ),
            const SizedBox(width: 10),
            GlassCircle(CupertinoIcons.search, size: 54, tip: 'بحث في النص', onTap: _search),
          ]),
        ),
      ]),
    );
  }
}

class _BarBtn extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  final Color? color;
  const _BarBtn(this.icon, this.tip, this.onTap, {this.color});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox(width: 46, height: 46, child: Icon(icon, size: 21, color: color ?? inkOf(context))),
        ),
      );
}

/// The thin line between two pages of the running text, with the page's number in it.
class _PageLine extends StatelessWidget {
  final int page;
  const _PageLine(this.page);
  @override
  Widget build(BuildContext context) {
    final c = isDark(context) ? Colors.white24 : const Color(0x26000000);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(children: [
        Expanded(child: Container(height: 0.7, color: c)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('صفحة $page', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: toneOf(context))),
        ),
        Expanded(child: Container(height: 0.7, color: c)),
      ]),
    );
  }
}

/// A typed page, set like a page of a book: headings, paragraphs, verses in their two halves, and
/// the footnotes under a short line.
class _PageText extends StatelessWidget {
  final List<Block> blocks;
  final double size;
  const _PageText(this.blocks, {required this.size});

  @override
  Widget build(BuildContext context) {
    final ink = inkOf(context);
    final tone = toneOf(context);
    final out = <Widget>[];
    var note = false;
    for (final b in blocks) {
      switch (b.kind) {
        case 'h':
          out.add(Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 14),
            child: Column(children: [
              Text(b.a, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.w700, fontSize: size + 7, height: 1.6, color: ink)),
              const SizedBox(height: 6),
              Container(width: 54, height: 2.4, decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(2))),
            ]),
          ));
        case 's':
          out.add(Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(b.a, style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.w700, fontSize: size + 1, height: 1.7, color: tone)),
          ));
        case 'q':
          out.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(b.a, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.w700, fontSize: size, height: 1.8, color: ink)),
          ));
        case 'v':
          out.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(b.a, textAlign: TextAlign.start, style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.w700, fontSize: size, height: 1.75, color: ink)),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 44),
                child: Text(b.b, textAlign: TextAlign.end, style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.w700, fontSize: size, height: 1.75, color: ink)),
              ),
            ]),
          ));
        case 'l':
          out.add(Padding(
            padding: const EdgeInsetsDirectional.only(start: 10, top: 3, bottom: 3),
            child: Text(b.a, style: TextStyle(fontFamily: 'Amiri', fontSize: size, height: 1.8, color: ink)),
          ));
        case 'n':
          if (!note) {
            note = true;
            out.add(Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(margin: const EdgeInsets.only(top: 18, bottom: 8), width: 110, height: 0.8, color: ink.withValues(alpha: 0.35)),
            ));
          }
          out.add(Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(b.a, textAlign: TextAlign.justify, style: TextStyle(fontFamily: 'Amiri', fontSize: size - 4.5, height: 1.75, color: ink.withValues(alpha: 0.78))),
          ));
        default:
          out.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(b.a, textAlign: TextAlign.justify, style: TextStyle(fontFamily: 'Amiri', fontSize: size, height: 1.95, color: ink)),
          ));
      }
    }
    return SelectionArea(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out));
  }
}

/// The contents of the book, and under them the pages he marked.
class _Contents extends StatelessWidget {
  final int current;
  const _Contents({required this.current});
  @override
  Widget build(BuildContext context) {
    final t = Content.I.tarjama;
    final marks = Store.I.marks[_kBook] ?? const <int>[];
    final tone = toneOf(context);
    String here = '';
    for (final l in t.toc) {
      if (l.page <= current) here = l.title;
    }
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (c, sc) => ListView(
        controller: sc,
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 30),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 0, 22, 10),
            child: Text('المحتويات', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          ),
          if (marks.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in marks)
                  ActionChip(
                    avatar: Icon(CupertinoIcons.bookmark_fill, size: 14, color: tone),
                    label: Text('صفحة $p'),
                    onPressed: () => Navigator.pop(context, p),
                    shape: const StadiumBorder(),
                    side: BorderSide.none,
                    backgroundColor: tone.withValues(alpha: 0.12),
                    labelStyle: TextStyle(fontFamily: kFont, fontWeight: FontWeight.w700, color: tone, fontSize: 13),
                  ),
              ]),
            ),
          ],
          RowsCard(indent: 20, children: [
            for (final l in t.toc)
              InkWell(
                onTap: () => Navigator.pop(context, l.page),
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(l.main ? 20 : 38, 13, 18, 13),
                  child: Row(children: [
                    Expanded(
                      child: Text(l.title,
                          style: TextStyle(
                              fontSize: l.main ? 16 : 15,
                              height: 1.5,
                              fontWeight: l.title == here ? FontWeight.w800 : (l.main ? FontWeight.w700 : FontWeight.w500),
                              color: l.title == here ? tone : inkOf(context))),
                    ),
                    Text('${l.page}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: mutedOf(context))),
                  ]),
                ),
              ),
          ]),
        ],
      ),
    );
  }
}

/// A search in the typed text: a word finds the pages it is on.
class _SearchText extends StatefulWidget {
  const _SearchText();
  @override
  State<_SearchText> createState() => _SearchTextState();
}

class _SearchTextState extends State<_SearchText> {
  final _c = TextEditingController();
  List<(int, String)> _hits = [];

  void _find(String q) {
    final n = norm(q);
    final out = <(int, String)>[];
    if (n.length >= 2) {
      final t = Content.I.tarjama;
      final pages = t.text.keys.toList()..sort();
      for (final p in pages) {
        for (final b in t.text[p]!) {
          final line = b.b.isEmpty ? b.a : '${b.a} … ${b.b}';
          if (norm(line).contains(n)) out.add((p, line));
        }
      }
    }
    setState(() => _hits = out);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('بحث في الترجمة')),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), child: SearchPill(controller: _c, hint: 'اكتب كلمة من الترجمة', onChanged: _find)),
          Expanded(
            child: _hits.isEmpty
                ? Nothing(CupertinoIcons.search, _c.text.trim().length < 2 ? 'يبحث في النص المكتوب من الترجمة' : 'لا نتيجة لهذه الكلمة')
                : ListView(
                    padding: const EdgeInsets.only(bottom: 40),
                    children: [
                      RowsCard(indent: 20, children: [
                        for (final h in _hits)
                          InkWell(
                            onTap: () => Navigator.pop(context, h.$1),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('صفحة ${h.$1}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: toneOf(context))),
                                const SizedBox(height: 2),
                                Text(h.$2, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Amiri', fontSize: 17.5, height: 1.8)),
                              ]),
                            ),
                          ),
                      ]),
                    ],
                  ),
          ),
        ]),
      );
}
