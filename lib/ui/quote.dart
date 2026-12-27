import 'dart:typed_data';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../services/account.dart';
import '../services/live.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

/// Quoting from a page of a book: the page as it is printed above, and under it the words read from it. He
/// marks the words he wants and presses «اقتبس». The words were read by machine from a picture, so the page
/// stays before his eyes and he may correct what he took.
class QuotePage extends StatefulWidget {
  final Book b;
  final int page;
  final Uint8List? image;
  const QuotePage(this.b, this.page, {super.key, this.image});
  @override
  State<QuotePage> createState() => _QuotePageState();
}

class _QuotePageState extends State<QuotePage> {
  final _c = TextEditingController();
  bool _loading = true, _failed = false;
  int _lastFrom = 0, _lastTo = 0;

  @override
  void initState() {
    super.initState();
    _c.addListener(_marked);
    _load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _marked() {
    final s = _c.selection;
    if (!s.isValid) return;
    if (s.start != _lastFrom || s.end != _lastTo) {
      setState(() {
        _lastFrom = s.start;
        _lastTo = s.end;
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final w = await Live.I.wordsOf(widget.b);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = w == null;
      _c.text = w != null && widget.page <= w.length ? w[widget.page - 1] : '';
    });
  }

  String get _picked => _lastTo > _lastFrom && _lastTo <= _c.text.length ? _c.text.substring(_lastFrom, _lastTo).trim() : '';

  Future<void> _go(String t) async {
    FocusScope.of(context).unfocus();
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(
        settings: const RouteSettings(name: 'reader'), builder: (_) => DurraEditor(text: t, book: widget.b, page: widget.page, image: widget.image)));
    if (done == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final has = _c.text.isNotEmpty;
    final picked = _picked;
    return Scaffold(
      appBar: AppBar(title: Text('اقتباس من صفحة ${widget.page}')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          if (widget.image != null) SizedBox(height: MediaQuery.of(context).size.height * (has ? 0.3 : 0.45), child: PageShot(widget.image!)),
          Expanded(
            child: _loading
                ? const Waiting()
                : _failed
                    ? SingleChildScrollView(child: Waiting(failed: true, onRetry: _load, words: 'تعذّر إحضار نص الصفحة\nتأكد من اتصال الشبكة، أو اكتب بنفسك'))
                    : !has
                        ? const SingleChildScrollView(child: Nothing(CupertinoIcons.text_quote, 'لا يوجد نص مقروء لهذه الصفحة\nاكتب ما تريد من الصورة التي فوق'))
                        : ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 20), children: [
                            Text('حدّد الكلام بإصبعك، ثم اضغط «اقتبس المحدَّد»', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: toneOf(context))),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _c,
                              readOnly: true,
                              showCursor: false,
                              maxLines: null,
                              style: TextStyle(fontFamily: 'Amiri', fontSize: 20, height: 1.95, color: inkOf(context)),
                              decoration: const InputDecoration(filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero),
                            ),
                            const SizedBox(height: 10),
                            Text('النص مقروء آليًّا من صورة الصفحة، فقد يقع فيه خطأ. تصحّحه في الخطوة التالية.', style: TextStyle(fontSize: 12.5, height: 1.7, fontWeight: FontWeight.w500, color: mutedOf(context))),
                          ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(children: [
              if (has) ...[
                Expanded(flex: 3, child: SoftButton(label: 'اقتبس المحدَّد', icon: CupertinoIcons.text_quote, height: 50, onTap: picked.length < 3 ? null : () => _go(picked))),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: SoftButton(label: 'الصفحة كلها', soft: true, height: 50, onTap: () => _go(_c.text.trim()))),
              ] else
                Expanded(child: SoftButton(label: 'اكتب الاقتباس', icon: CupertinoIcons.pencil, height: 50, onTap: _loading ? null : () => _go(''))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The printed page, which two fingers bring nearer.
class PageShot extends StatelessWidget {
  final Uint8List image;
  const PageShot(this.image, {super.key});
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: isDark(context) ? Colors.black : const Color(0xFFE9E9EE),
        child: LayoutBuilder(
          builder: (c, box) => InteractiveViewer(
            constrained: false,
            minScale: 0.4,
            maxScale: 5,
            child: SizedBox(width: box.maxWidth, child: Image.memory(image, fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium)),
          ),
        ),
      );
}

/// Where a durra is written or corrected, by the reader for himself, or by the sheikh for everyone.
class DurraEditor extends StatefulWidget {
  final String text, head;
  final Book? book;
  final int page;
  final Uint8List? image;
  final int postId; // one already published
  final Object? quoteId; // one of the reader's own
  final bool forAll; // opened from the sheikh's place: it is meant for everyone
  const DurraEditor({super.key, this.text = '', this.head = '', this.book, this.page = 0, this.image, this.postId = 0, this.quoteId, this.forAll = false});
  @override
  State<DurraEditor> createState() => _DurraEditorState();
}

class _DurraEditorState extends State<DurraEditor> {
  late final _t = TextEditingController(text: widget.text);
  late final _h = TextEditingController(text: widget.head);
  late Book? _book = widget.book;
  late int _page = widget.page;
  bool _tell = true, _busy = false;

  bool get _staff => Account.I.can('durar') && widget.quoteId == null;

  @override
  void dispose() {
    _t.dispose();
    _h.dispose();
    super.dispose();
  }

  bool _filled() {
    if (_t.text.trim().length >= 3) return true;
    toast(context, 'اكتب النص أولًا.', bad: true);
    return false;
  }

  void _keep() {
    if (!_filled()) return;
    Store.I.keepQuote({
      'id': widget.quoteId ?? DateTime.now().millisecondsSinceEpoch,
      't': _t.text.trim(),
      'h': _h.text.trim(),
      'b': _book?.id ?? '',
      'p': _book == null ? 0 : _page,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    toast(context, 'حُفظ في اقتباساتك في «محفوظاتي»');
    Navigator.of(context).pop(true);
  }

  Future<void> _publish() async {
    if (!_filled() || _busy) return;
    FocusScope.of(context).unfocus();
    final edit = widget.postId != 0;
    if (!edit && !await confirm(context, 'نشر الدرّة', _tell ? 'تظهر في التطبيق عند الجميع، ويصلهم إشعار بها.' : 'تظهر في التطبيق عند الجميع، بلا إشعار.', yes: 'انشر')) return;
    if (!mounted) return;
    setState(() => _busy = true);
    final r = await Account.I.call('POST', '/durra', {'id': widget.postId, 't': _t.text.trim(), 'h': _h.text.trim(), 'book': _book?.id ?? '', 'page': _book == null ? 0 : _page, 'tell': _tell});
    if (r.ok) await Live.I.refresh();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      toast(context, r.error!, bad: true);
      return;
    }
    toast(context, edit ? 'حُفظ التعديل عند الجميع' : 'نُشرت الدرّة');
    Navigator.of(context).pop(true);
  }

  Future<void> _pickBook() async {
    final b = await Navigator.of(context).push<Book>(MaterialPageRoute(settings: const RouteSettings(name: 'reader'), builder: (_) => const PickBook()));
    if (b == null || !mounted) return;
    setState(() {
      if (_book?.id != b.id) _page = 0;
      _book = b;
    });
    _pickPage();
  }

  Future<void> _pickPage() async {
    final v = await askText(context, 'رقم الصفحة في الكتاب', initial: _page > 0 ? '$_page' : '', hint: 'كما يظهر في قارئ التطبيق', type: TextInputType.number);
    if (v == null || !mounted) return;
    final n = int.tryParse(v) ?? 0;
    final max = _book?.pages ?? 0;
    if (n < 0 || (max > 0 && n > max)) {
      toast(context, 'الكتاب ${pagesOf(max)}.', bad: true);
      return;
    }
    setState(() => _page = n);
  }

  @override
  Widget build(BuildContext context) {
    final fill = isDark(context) ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFF5F5F8);
    return Scaffold(
      appBar: AppBar(title: Text(widget.postId != 0 ? 'تعديل الدرّة' : (_staff && widget.forAll ? 'درّة جديدة' : 'الاقتباس'))),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) => Column(children: [
          if (widget.image != null && box.maxHeight > MediaQuery.of(context).size.height * 0.68) SizedBox(height: MediaQuery.of(context).size.height * 0.26, child: PageShot(widget.image!)),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(top: 12, bottom: 24),
              children: [
                Sheet(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TextField(controller: _h, maxLength: 120, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700), decoration: InputDecoration(hintText: 'عنوان (إن شئت)', counterText: '', fillColor: fill)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _t,
                      minLines: 5,
                      maxLines: 14,
                      maxLength: 4000,
                      style: TextStyle(fontFamily: 'Amiri', fontSize: 19.5, height: 1.9, color: inkOf(context)),
                      decoration: InputDecoration(hintText: 'النص كما هو في الكتاب', counterText: '', fillColor: fill),
                    ),
                  ]),
                ),
                GroupCard(title: 'من أي كتاب؟', children: [
                  GroupTile(
                    icon: CupertinoIcons.book_fill,
                    title: _book?.title ?? 'ليست من كتاب',
                    subtitle: _book == null ? 'اضغط لتختار الكتاب، أو اتركها كما هي' : 'اضغط لتغيّر الكتاب',
                    trailing: _book == null ? null : IconButton(icon: Icon(CupertinoIcons.xmark_circle_fill, size: 20, color: mutedOf(context)), tooltip: 'بلا كتاب', onPressed: () => setState(() => _book = null)),
                    onTap: _pickBook,
                  ),
                  if (_book != null) GroupTile(icon: CupertinoIcons.doc_text_fill, title: 'الصفحة', subtitle: _page > 0 ? 'صفحة $_page' : 'لم تُحدَّد', onTap: _pickPage),
                ]),
                if (_staff && widget.postId == 0)
                  GroupCard(children: [
                    GroupTile(icon: CupertinoIcons.bell_fill, title: 'إشعار للجميع', subtitle: 'يصلهم عند النشر', trailing: Switch.adaptive(value: _tell, onChanged: (v) => setState(() => _tell = v))),
                  ]),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(children: [
              if (_staff) Expanded(child: SoftButton(label: _busy ? 'يُنشر…' : (widget.postId != 0 ? 'احفظ التعديل' : 'انشر للجميع'), icon: CupertinoIcons.paperplane_fill, height: 50, onTap: _busy ? null : _publish)),
              if (_staff && widget.postId == 0) const SizedBox(width: 10),
              if (widget.postId == 0) Expanded(child: SoftButton(label: _staff ? 'لنفسي فقط' : 'احفظ في اقتباساتي', icon: CupertinoIcons.bookmark, soft: _staff, height: 50, onTap: _keep)),
            ]),
          ),
        ])),
      ),
    );
  }
}

/// Choosing one book of all the books.
class PickBook extends StatefulWidget {
  final String title;
  const PickBook({super.key, this.title = 'اختر الكتاب'});
  @override
  State<PickBook> createState() => _PickBookState();
}

class _PickBookState extends State<PickBook> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = norm(_c.text).split(' ');
    final list = Content.I.books.where((b) => words.every(b.key.contains)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), child: SearchPill(controller: _c, hint: 'اسم الكتاب', autofocus: false, onChanged: (_) => setState(() {}))),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 40),
            itemCount: list.length,
            itemBuilder: (c, i) => ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              leading: BookCover(list[i], width: 36),
              title: Text(list[i].title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              subtitle: Text('${list[i].cat} · ${pagesOf(list[i].pages)}', style: TextStyle(fontSize: 13, color: mutedOf(context))),
              onTap: () => Navigator.of(context).pop(list[i]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// What the sheikh, and whoever he allows, may do with a durra.
Future<void> staffPost(BuildContext c, Post p) async {
  final v = await showGlassMenuFrom<int>(c, const [
    MenuItem(0, 'تعديل', CupertinoIcons.pencil),
    MenuItem(1, 'حذف من عند الجميع', CupertinoIcons.trash, kRed),
  ]);
  if (v == null || !c.mounted) return;
  if (v == 0) {
    await Navigator.of(c).push<bool>(MaterialPageRoute(
        settings: const RouteSettings(name: 'reader'), builder: (_) => DurraEditor(text: p.text, head: p.head, book: Content.I.byId[p.book], page: p.page, postId: p.id)));
    return;
  }
  if (!await confirm(c, 'حذف الدرّة', 'تزول من التطبيق عند الجميع.', yes: 'حذف', danger: true)) return;
  final r = await Account.I.call('DELETE', '/durra/${p.id}');
  if (r.ok) await Live.I.refresh();
  if (c.mounted) toast(c, r.ok ? 'حُذفت' : r.error!, bad: !r.ok);
}

/// One of the reader's own quotes, seen by him alone.
class QuoteCard extends StatelessWidget {
  final Map<String, dynamic> q;
  const QuoteCard(this.q, {super.key});
  @override
  Widget build(BuildContext context) {
    final book = Content.I.byId['${q['b']}'];
    final page = (q['p'] as num?)?.toInt() ?? 0;
    final words = [
      if ('${q['h']}'.isNotEmpty) '${q['h']}',
      '${q['t']}',
      if (book != null) '\nمن كتاب «${book.title}»${page > 0 ? '، صفحة $page' : ''}\nللشيخ فيصل الحاشدي\n\n${linkOfBook(book, page: page)}',
    ].join('\n');
    Widget act(IconData i, String tip, void Function(BuildContext at) f, {Color? color}) => Builder(
          builder: (at) => IconButton(icon: Icon(i, size: 19, color: color ?? mutedOf(context)), tooltip: tip, visualDensity: VisualDensity.compact, onPressed: () => f(at)),
        );
    return Sheet(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if ('${q['h']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${q['h']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5))),
        Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: SelectionArea(child: Text('${q['t']}', style: TextStyle(fontFamily: 'Amiri', fontSize: 19, height: 1.95, color: inkOf(context))))),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: book == null ? const SizedBox.shrink() : FromBook(book, page))),
          act(CupertinoIcons.doc_on_doc, 'نسخ', (_) {
            Clipboard.setData(ClipboardData(text: words));
            toast(context, 'نُسخ الاقتباس');
          }),
          act(CupertinoIcons.share, 'مشاركة', (at) => shareIt(at, words)),
          act(CupertinoIcons.pencil, 'تعديل', (_) {
            Navigator.of(context).push<bool>(MaterialPageRoute(
                settings: const RouteSettings(name: 'reader'), builder: (_) => DurraEditor(text: '${q['t']}', head: '${q['h']}', book: book, page: page, quoteId: q['id'])));
          }),
          act(CupertinoIcons.trash, 'حذف', (_) async {
            if (await confirm(context, 'حذف الاقتباس', 'يُحذف من جوالك.', yes: 'حذف', danger: true)) Store.I.dropQuote(q['id']);
          }, color: kRed),
        ]),
      ]),
    );
  }
}
