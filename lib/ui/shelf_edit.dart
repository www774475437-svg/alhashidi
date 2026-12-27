import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../data/content.dart';
import '../services/account.dart';
import '../services/bring.dart';
import '../services/live.dart';
import '../services/shelf.dart';
import 'kit.dart';
import 'parts.dart';
import 'quote.dart';

/// «كتب الشيخ»: everything about the books in one place: adding one, bringing a corrected printing of one
/// that is there, and showing or hiding what he likes.
class ShelfRoom extends StatefulWidget {
  const ShelfRoom({super.key});
  @override
  State<ShelfRoom> createState() => _ShelfRoomState();
}

class _ShelfRoomState extends State<ShelfRoom> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Account.I.call('GET', '/shelf');
    if (!mounted) return;
    setState(() {
      _error = r.error;
      if (r.ok) _d = r.data;
    });
  }

  Future<void> _open(Widget w) async {
    await push(context, w);
    await Live.I.refresh();
    _load();
  }

  Future<void> _revise() async {
    final b = await Navigator.of(context).push<Book>(MaterialPageRoute(builder: (_) => const PickBook(title: 'نسخة منقّحة من أي كتاب؟')));
    if (b != null && mounted) _open(AddBook(of: b));
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final eds = (d?['eds'] as Map?) ?? const {};
    final info = {for (final b in (d?['books'] as List? ?? const [])) '${(b as Map)['id']}': b};
    final added = [for (final b in info.values) if (b['own'] == true) b];
    final changed = {...eds.keys.map((e) => '$e'), for (final b in info.values) if (b['own'] != true) '${b['id']}'}.where((id) => Content.I.firsts.containsKey(id)).toList();
    String name(String id) => '${info[id]?['t'] ?? Content.I.firsts[id]?.title ?? ''}';
    String about(String id) {
      final n = (eds[id] as List? ?? const []).length;
      final hidden = info[id]?['shown'] == false;
      return [if (hidden) 'مخفي عن الناس', n <= 1 ? 'نسخة واحدة' : (n == 2 ? 'نسختان' : '$n نسخ')].join(' · ');
    }

    return Scaffold(
      appBar: AppBar(title: const Text('كتب الشيخ ونسخها')),
      body: ListView(padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 150), children: [
        GroupCard(children: [
          GroupTile(icon: CupertinoIcons.plus_circle_fill, title: 'أضف كتابًا جديدًا', subtitle: 'ملف PDF من جوالك، ويصل إشعار للجميع', onTap: () => _open(const AddBook())),
          GroupTile(icon: CupertinoIcons.checkmark_seal_fill, title: 'نسخة منقّحة لكتاب موجود', subtitle: 'تحلّ محلّ القديمة، والقديمة تبقى عندك', onTap: _revise),
          GroupTile(
              icon: CupertinoIcons.pencil,
              title: 'تعديل كتاب أو إخفاؤه',
              subtitle: 'اسمه، وقسمه، ونسخه',
              onTap: () async {
                final b = await Navigator.of(context).push<Book>(MaterialPageRoute(builder: (_) => const PickBook()));
                if (b != null && mounted) _open(BookEdit(b.id));
              }),
        ]),
        if (d == null)
          Padding(padding: const EdgeInsets.only(top: 30), child: Waiting(failed: _error != null, onRetry: _load, words: _error))
        else ...[
          if (added.isNotEmpty)
            GroupCard(title: 'كتب أضافها الشيخ', children: [
              for (final b in added) GroupTile(icon: CupertinoIcons.book_fill, title: '${b['t']}', subtitle: about('${b['id']}'), onTap: () => _open(BookEdit('${b['id']}'))),
            ]),
          if (changed.isNotEmpty)
            GroupCard(title: 'كتب لها نسخ أو تعديل', children: [
              for (final id in changed) GroupTile(icon: CupertinoIcons.square_stack_3d_up_fill, title: name(id), subtitle: about(id), onTap: () => _open(BookEdit(id))),
            ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 8, 26, 0),
            child: Text('النسخة المنقّحة هي التي يقرؤها الناس. والنسخة القديمة لا تضيع: تبقى هنا مخفية، وتستطيع أن تظهرها لهم أو تعود إليها متى شئت.',
                style: TextStyle(fontSize: 13.5, height: 1.8, fontWeight: FontWeight.w500, color: mutedOf(context))),
          ),
        ],
      ]),
    );
  }
}

/// Adding a book, or a corrected printing of one that is there ([of]).
class AddBook extends StatefulWidget {
  final Book? of;
  const AddBook({super.key, this.of});
  @override
  State<AddBook> createState() => _AddBookState();
}

class _AddBookState extends State<AddBook> {
  final _t = TextEditingController(), _s = TextEditingController(), _note = TextEditingController();
  late final _label = TextEditingController(text: widget.of == null ? '' : 'النسخة المنقّحة');
  Picked? _file;
  Uint8List? _cover;
  String _cat = Content.order.last;
  bool _tell = true, _opening = false;
  Bring? _bring;

  @override
  void dispose() {
    _bring?.stopped = true;
    for (final c in [_t, _s, _note, _label]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf']);
    final f = r?.files.firstOrNull;
    if (f?.path == null || !mounted) return;
    setState(() => _opening = true);
    final p = await Picked.open(f!.path!, f.name);
    if (!mounted) return;
    setState(() {
      _opening = false;
      if (p != null) {
        _file = p;
        _cover = p.cover;
        if (_t.text.isEmpty && widget.of == null) _t.text = f.name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '').replaceAll(RegExp(r'[_-]+'), ' ').trim();
      }
    });
    if (p == null) toast(context, 'هذا الملف لا يُفتح كتابًا. اختر ملف PDF سليمًا.', bad: true);
  }

  Future<void> _pickCover() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final raw = r?.files.firstOrNull?.bytes;
    if (raw == null) return;
    final c = await Picked.picture(raw);
    if (!mounted) return;
    if (c == null) {
      toast(context, 'تعذّر فتح الصورة.', bad: true);
    } else {
      setState(() => _cover = c);
    }
  }

  Future<void> _go() async {
    final f = _file, of = widget.of;
    if (f == null) {
      toast(context, 'اختر ملف الكتاب أولًا.', bad: true);
      return;
    }
    if (of == null && _t.text.trim().length < 2) {
      toast(context, 'اكتب اسم الكتاب.', bad: true);
      return;
    }
    FocusScope.of(context).unfocus();
    final name = of?.title ?? _t.text.trim();
    if (!await confirm(context, of == null ? 'إضافة الكتاب' : 'نشر النسخة المنقّحة',
        of == null ? 'يظهر «$name» عند الجميع${_tell ? '، ويصلهم إشعار به' : ''}.' : 'تصير هذه نسخة «$name» عند الجميع${_tell ? '، ويصلهم إشعار بها' : ''}. والنسخة السابقة تبقى عندك مخفية.',
        yes: 'انشر')) {
      return;
    }
    if (!mounted) return;
    final up = Bring();
    setState(() => _bring = up);
    var (id, e) = await up.run(f, _cover);
    if (id != null) {
      final r = await Account.I.call('POST', '/shelf', {
        'file': id,
        'n': f.pages,
        'tell': _tell,
        'note': _note.text.trim(),
        'label': _label.text.trim(),
        if (of != null) ...{'book': of.id, 't': of.title, 'was': of.pages} else ...{'t': _t.text.trim(), 's': _s.text.trim(), 'c': _cat},
      });
      e = r.error;
      if (r.ok) await Live.I.refresh();
    }
    if (!mounted) return;
    setState(() => _bring = null);
    if (e != null) {
      toast(context, e, bad: true);
      return;
    }
    toast(context, of == null ? 'أُضيف الكتاب' : 'نُشرت النسخة المنقّحة');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final of = widget.of, f = _file, up = _bring;
    final fill = isDark(context) ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFF5F5F8);
    Widget line(TextEditingController c, String hint, {int lines = 1, int max = 160}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(controller: c, minLines: lines, maxLines: lines == 1 ? 1 : 6, maxLength: max, style: const TextStyle(fontSize: 16), decoration: InputDecoration(hintText: hint, counterText: '', fillColor: fill)),
        );
    return PopScope(
      canPop: up == null,
      onPopInvokedWithResult: (did, _) async {
        if (did || up == null) return;
        if (await confirm(context, 'إيقاف الرفع', 'لم يكتمل رفع الكتاب بعد.', yes: 'أوقفه', danger: true)) up.stopped = true;
      },
      child: Scaffold(
        appBar: AppBar(title: Text(of == null ? 'إضافة كتاب' : 'نسخة منقّحة')),
        body: AbsorbPointer(
          absorbing: up != null,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(top: 8, bottom: barRoom(context) + 150),
            children: [
              if (of != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 14),
                  child: Row(children: [
                    BookCover(of, width: 48),
                    const SizedBox(width: 16),
                    Expanded(child: Text('نسخة منقّحة من «${of.title}»', style: const TextStyle(fontSize: 17, height: 1.6, fontWeight: FontWeight.w800))),
                  ]),
                ),
              Sheet(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (f == null)
                    SoftButton(label: _opening ? 'يُفتح الملف…' : 'اختر ملف الكتاب (PDF)', icon: CupertinoIcons.doc_fill, onTap: _opening ? null : _pick)
                  else
                    Row(children: [
                      Container(
                        width: 84,
                        height: 120,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: fill, boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))]),
                        clipBehavior: Clip.antiAlias,
                        child: _cover == null ? const SizedBox.shrink() : Image.memory(_cover!, fit: BoxFit.cover, alignment: Alignment.topCenter),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, height: 1.5, fontWeight: FontWeight.w700)),
                          Text('${pagesOf(f.pages)} · ${(f.bytes / 1048576).toStringAsFixed(1)} م.ب', style: TextStyle(fontSize: 13, height: 1.7, color: mutedOf(context))),
                          Wrap(spacing: 4, children: [
                            TextButton(onPressed: _pickCover, style: TextButton.styleFrom(visualDensity: VisualDensity.compact), child: const Text('غيّر الغلاف')),
                            TextButton(onPressed: _pick, style: TextButton.styleFrom(visualDensity: VisualDensity.compact), child: const Text('ملف آخر')),
                          ]),
                        ]),
                      ),
                    ]),
                  if (f != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('الغلاف مأخوذ من الصفحة الأولى، ويمكنك أن تختار غيره.', style: TextStyle(fontSize: 12.5, color: mutedOf(context)))),
                ]),
              ),
              const SizedBox(height: 12),
              Sheet(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (of == null) ...[line(_t, 'اسم الكتاب'), line(_s, 'عنوان فرعي (إن وُجد)', max: 200)] else line(_label, 'اسم هذه النسخة', max: 60),
                  line(_note, of == null ? 'كلمة عن الكتاب (إن شئت)' : 'ماذا تغيّر فيها؟ يقرؤه الناس في صفحة الكتاب (إن شئت)', lines: 2, max: 1000),
                ]),
              ),
              if (of == null)
                GroupCard(title: 'القسم', children: [
                  Padding(padding: const EdgeInsets.all(14), child: Pills<String>(values: Content.order, selected: _cat, label: (c) => c, onChanged: (c) => setState(() => _cat = c))),
                ]),
              GroupCard(children: [
                GroupTile(icon: CupertinoIcons.bell_fill, title: 'إشعار للجميع', subtitle: 'يصلهم حين يُنشر', trailing: Switch.adaptive(value: _tell, onChanged: (v) => setState(() => _tell = v))),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: up == null
                    ? SoftButton(label: of == null ? 'أضف الكتاب' : 'انشر النسخة المنقّحة', icon: CupertinoIcons.paperplane_fill, onTap: f == null ? null : _go)
                    : ValueListenableBuilder<double>(
                        valueListenable: up.progress,
                        builder: (_, v, __) => Column(children: [
                          ProgressLine(v, height: 7),
                          const SizedBox(height: 10),
                          Text(v >= 0.97 ? 'يُنشر…' : 'يُرفع الكتاب ${(v * 100).round()}%', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          Text('أبقِ التطبيق مفتوحًا حتى يكتمل', style: TextStyle(fontSize: 13, height: 1.8, color: mutedOf(context))),
                        ]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One book in the sheikh's hands: its name and section, hiding it, and its printings.
class BookEdit extends StatefulWidget {
  final String id;
  const BookEdit(this.id, {super.key});
  @override
  State<BookEdit> createState() => _BookEditState();
}

class _BookEditState extends State<BookEdit> {
  Map? _info;
  List<Edition> _eds = [];
  bool _ready = false, _busy = false;
  String? _error;
  Book? get _first => Content.I.firsts[widget.id];
  Book? get _book => Content.I.byId[widget.id] ?? _first;
  String get _t => '${_info?['t'] ?? _first?.title ?? ''}';
  String get _s => '${_info?['s'] ?? _first?.sub ?? ''}';
  String get _c => '${_info?['c'] ?? _first?.cat ?? ''}';
  bool get _shown => _info?['shown'] != false;
  bool get _own => _info?['own'] == true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Account.I.call('GET', '/shelf');
    if (!mounted) return;
    setState(() {
      _error = r.error;
      if (!r.ok) return;
      _ready = true;
      _info = (r.data!['books'] as List).cast<Map>().where((b) => b['id'] == widget.id).firstOrNull;
      _eds = [for (final e in ((r.data!['eds'] as Map)[widget.id] as List? ?? const [])) Edition.from(e as Map)];
    });
  }

  Future<bool> _do(String m, String p, [Map<String, dynamic>? body, String done = 'حُفظ']) async {
    if (_busy) return false;
    setState(() => _busy = true);
    final r = await Account.I.call(m, p, body);
    if (r.ok) await Live.I.refresh();
    if (!mounted) return false;
    setState(() => _busy = false);
    toast(context, r.ok ? done : r.error!, bad: !r.ok);
    return r.ok;
  }

  Future<void> _save({String? t, String? s, String? c, bool? shown}) async {
    if (await _do('PUT', '/shelf/${widget.id}', {'t': t ?? _t, 's': s ?? _s, 'c': c ?? _c, 'shown': shown ?? _shown})) _load();
  }

  Future<void> _edition(BuildContext at, Edition e) async {
    final v = await showGlassMenuFrom<int>(at, [
      const MenuItem(0, 'افتحها', CupertinoIcons.book),
      if (!e.cur) const MenuItem(1, 'اجعلها النسخة المعروضة', CupertinoIcons.checkmark_seal),
      const MenuItem(2, 'غيّر اسمها', CupertinoIcons.pencil),
      const MenuItem(3, 'اكتب كلمة عنها', CupertinoIcons.text_bubble),
      if (!e.cur && !e.first) const MenuItem(4, 'احذفها نهائيًا', CupertinoIcons.trash, kRed),
    ]);
    if (v == null || !mounted) return;
    final p = '/shelf/ed/${e.id}';
    var ok = false;
    switch (v) {
      case 0:
        final b = _book;
        if (b != null) readBook(context, e.cur ? b : b.as(kApi, e, _first));
        return;
      case 1:
        if (!await confirm(context, 'عرض هذه النسخة', 'يقرؤها الجميع بدل النسخة المعروضة الآن، وتلك تبقى عندك.', yes: 'اعرضها')) return;
        ok = await _do('PUT', p, {'cur': true}, 'صارت هي المعروضة');
      case 2:
        final t = await askText(context, 'اسم النسخة', initial: e.label);
        if (t == null || !mounted) return;
        ok = await _do('PUT', p, {'label': t});
      case 3:
        final t = await askText(context, 'كلمة عن هذه النسخة', initial: e.note, lines: 5, hint: 'ماذا تغيّر فيها؟');
        if (t == null || !mounted) return;
        ok = await _do('PUT', p, {'note': t});
      case 4:
        if (!await confirm(context, 'حذف النسخة', 'يُحذف ملفها من المخزن، ولا يمكن التراجع.', yes: 'حذف', danger: true)) return;
        ok = await _do('DELETE', p, null, 'حُذفت النسخة');
    }
    if (ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final b = _book;
    return Scaffold(
      appBar: AppBar(title: const Text('تعديل الكتاب')),
      body: !_ready
          ? Waiting(failed: _error != null, onRetry: _load, words: _error)
          : ListView(padding: EdgeInsets.only(top: 10, bottom: barRoom(context) + 150), children: [
              if (b != null) Center(child: BookCover(b, width: 110)),
              const SizedBox(height: 14),
              GroupCard(children: [
                GroupTile(
                    icon: CupertinoIcons.textformat,
                    title: 'الاسم',
                    subtitle: _t,
                    onTap: () async {
                      final v = await askText(context, 'اسم الكتاب', initial: _t);
                      if (v != null && v.length >= 2) _save(t: v);
                    }),
                GroupTile(
                    icon: CupertinoIcons.text_alignright,
                    title: 'العنوان الفرعي',
                    subtitle: _s.isEmpty ? 'لا يوجد' : _s,
                    onTap: () async {
                      final v = await askText(context, 'العنوان الفرعي', initial: _s);
                      if (v != null) _save(s: v);
                    }),
                Builder(
                  builder: (at) => GroupTile(
                      icon: CupertinoIcons.square_grid_2x2_fill,
                      title: 'القسم',
                      subtitle: _c,
                      onTap: () async {
                        final v = await showGlassMenuFrom<String>(at, [for (final c in Content.order) MenuItem(c, c, c == _c ? CupertinoIcons.checkmark_alt : null)]);
                        if (v != null) _save(c: v);
                      }),
                ),
                GroupTile(
                    icon: _shown ? CupertinoIcons.eye_fill : CupertinoIcons.eye_slash_fill,
                    title: 'ظاهر للناس',
                    subtitle: _shown ? 'يراه الجميع' : 'مخفي، لا يراه إلا أنت هنا',
                    trailing: Switch.adaptive(value: _shown, onChanged: _busy ? null : (v) => _save(shown: v))),
              ]),
              GroupCard(title: 'نسخ الكتاب', children: [
                for (final e in _eds.reversed)
                  Builder(
                    builder: (at) => GroupTile(
                      icon: e.cur ? CupertinoIcons.checkmark_seal_fill : CupertinoIcons.square_stack_3d_up_fill,
                      title: e.label.isEmpty ? (e.cur ? 'النسخة المعروضة' : 'نسخة سابقة') : e.label,
                      subtitle: [e.cur ? 'هي التي يقرؤها الناس' : (e.shown ? 'قديمة، ظاهرة للناس في صفحة الكتاب' : 'قديمة، مخفية عن الناس'), if (e.pages > 0) pagesOf(e.pages), if (e.at > 0) whenOf(e.at)].join(' · '),
                      trailing: e.cur
                          ? Icon(CupertinoIcons.ellipsis, size: 18, color: mutedOf(context))
                          : Switch.adaptive(value: e.shown, onChanged: _busy ? null : (v) async {
                              if (await _do('PUT', '/shelf/ed/${e.id}', {'shown': v}, v ? 'ظهرت للناس' : 'أُخفيت')) _load();
                            }),
                      onTap: () => _edition(at, e),
                    ),
                  ),
                if (_eds.isEmpty) const GroupTile(icon: CupertinoIcons.book_fill, title: 'النسخة الأولى', subtitle: 'لا نسخ غيرها بعد'),
                if (b != null)
                  GroupTile(
                      icon: CupertinoIcons.plus_circle_fill,
                      title: 'أضف نسخة منقّحة',
                      subtitle: 'تصير هي المعروضة، وهذه تبقى عندك',
                      onTap: () async {
                        await push(context, AddBook(of: b));
                        _load();
                      }),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 2, 26, 10),
                child: Text('المفتاح أمام النسخة القديمة يظهرها للناس أو يخفيها. واضغط على اسمها لتفتحها أو تجعلها المعروضة.', style: TextStyle(fontSize: 13, height: 1.8, color: mutedOf(context))),
              ),
              if (_own)
                GroupCard(children: [
                  GroupTile(
                      icon: CupertinoIcons.trash_fill,
                      color: kRed,
                      titleColor: kRed,
                      title: 'حذف الكتاب',
                      subtitle: 'بكل نسخه، ولا يمكن التراجع',
                      onTap: () async {
                        if (!await confirm(context, 'حذف «$_t»', 'يزول الكتاب بكل نسخه من عند الجميع، ولا يمكن التراجع.', yes: 'حذف', danger: true)) return;
                        if (await _do('DELETE', '/shelf/${widget.id}', null, 'حُذف الكتاب') && context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                      }),
                ]),
            ]),
    );
  }
}

/// «ما نزّلته»: the books kept on this phone, how much room they take, and bringing or removing them all.
class StoragePage extends StatefulWidget {
  const StoragePage({super.key});
  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  Map<String, int> _sizes = {};
  bool _all = false;

  @override
  void initState() {
    super.initState();
    Shelf.I.addListener(_read);
    _read();
  }

  @override
  void dispose() {
    _all = false;
    Shelf.I.removeListener(_read);
    super.dispose();
  }

  Future<void> _read() async {
    final s = await Shelf.I.sizes();
    if (mounted) setState(() => _sizes = s);
  }

  String _mb(int b) => '${(b / 1048576).toStringAsFixed(b < 10485760 ? 1 : 0)} م.ب';

  Future<void> _bringAll() async {
    final left = Content.I.books.where((b) => !Shelf.I.has(b.fileId)).toList();
    final room = left.fold(0, (n, b) => n + b.bytes);
    if (!await confirm(context, 'تنزيل كل الكتب', '${booksOf(left.length)}، نحو ${_mb(room)}. يحسن أن يكون ذلك على الواي فاي، وأن تبقى هذه الصفحة مفتوحة.', yes: 'نزّلها')) return;
    if (!mounted) return;
    setState(() => _all = true);
    var bad = 0;
    for (final b in left) {
      if (!mounted || !_all) break;
      if (!await Shelf.I.fetch(b)) bad++;
    }
    if (!mounted) return;
    final stopped = !_all;
    setState(() => _all = false);
    toast(context, stopped ? 'أُوقف التنزيل' : (bad == 0 ? 'كل الكتب على جوالك' : 'لم يصل ${booksOf(bad)}. حاول مرة أخرى.'), bad: !stopped && bad > 0);
  }

  @override
  Widget build(BuildContext context) {
    final byFile = {for (final b in Content.I.books) b.fileId: b};
    final ids = _sizes.keys.toList()..sort((a, b) => _sizes[b]!.compareTo(_sizes[a]!));
    final total = _sizes.values.fold(0, (a, b) => a + b);
    final left = Content.I.books.where((b) => !Shelf.I.has(b.fileId)).length;
    return Scaffold(
      appBar: AppBar(title: const Text('ما نزّلته')),
      body: ListView(padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 150), children: [
        Sheet(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(ids.isEmpty ? 'لا كتب على جوالك بعد' : '${booksOf(ids.length)} على جوالك', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text(ids.isEmpty ? 'الكتاب الذي تفتحه يُحفظ هنا، فتقرؤه بلا شبكة.' : 'تشغل ${_mb(total)}، وتُقرأ بلا شبكة', style: TextStyle(fontSize: 14, height: 1.8, color: mutedOf(context))),
            const SizedBox(height: 12),
            if (_all) ...[
              ProgressLine(Content.I.books.isEmpty ? 0 : 1 - left / Content.I.books.length, height: 7),
              const SizedBox(height: 10),
              SoftButton(label: 'أوقف التنزيل، بقي ${booksOf(left)}', soft: true, height: 48, onTap: () {
                setState(() => _all = false);
                for (final b in Content.I.books) {
                  Shelf.I.cancel(b.fileId);
                }
              }),
            ] else if (left > 0)
              SoftButton(label: 'نزّل كل الكتب', icon: CupertinoIcons.cloud_download_fill, height: 48, onTap: _bringAll),
          ]),
        ),
        const SizedBox(height: 10),
        if (ids.isNotEmpty) ...[
          GroupCard(children: [
            for (final id in ids)
              GroupTile(
                icon: CupertinoIcons.book_fill,
                title: byFile[id]?.title ?? 'نسخة سابقة من كتاب',
                subtitle: _mb(_sizes[id]!),
                trailing: IconButton(icon: const Icon(CupertinoIcons.trash, size: 19, color: kRed), tooltip: 'إزالة من الجوال', onPressed: () => Shelf.I.remove(id)),
                onTap: byFile[id] == null ? null : () => openBook(context, byFile[id]!),
              ),
          ]),
          GroupCard(children: [
            GroupTile(
                icon: CupertinoIcons.trash_fill,
                color: kRed,
                titleColor: kRed,
                title: 'إزالة كل الكتب من الجوال',
                subtitle: 'تبقى في التطبيق، وتُحضَر حين تفتحها',
                onTap: () async {
                  if (!await confirm(context, 'إزالة الكتب', 'تُزال ملفاتها من جوالك فقط، ولا تذهب محفوظاتك ولا علاماتك.', yes: 'إزالة', danger: true)) return;
                  for (final id in ids) {
                    await Shelf.I.remove(id);
                  }
                }),
          ]),
        ],
      ]),
    );
  }
}
