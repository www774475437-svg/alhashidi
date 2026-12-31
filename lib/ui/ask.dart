import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../services/account.dart';
import '../services/live.dart';
import '../services/push.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

const kDoors = ['لا أدري', 'العقيدة', 'الطهارة والصلاة', 'الزكاة والصيام', 'الحج والعمرة', 'المعاملات', 'الأسرة', 'الآداب والأخلاق', 'طلب العلم', 'كتب الشيخ'];

/// «اسأل الشيخ», in the manner of the app of الشيخ سلمان العماد: the published answers first, then a private
/// talk between the reader and the sheikh, and the place to write at the foot. The sheikh, and whoever he
/// allows, find the questions here and answer them. No one else reads them.
class AskTab extends StatefulWidget {
  final ScrollController controller;
  const AskTab({super.key, required this.controller});
  @override
  State<AskTab> createState() => _AskTabState();
}

class _AskTabState extends State<AskTab> {
  final _text = TextEditingController();
  final _find = TextEditingController();
  final _talk = ScrollController();
  List<Map<String, dynamic>>? _mine, _box;
  List<String> _ready = const [];
  String? _error;
  bool _sending = false, _loading = false, _stale = false;
  int _tab = 0; // for the sheikh: 0 waiting, 1 answered, 2 marked
  String _door = kDoors.first;
  String _as = '';

  @override
  void initState() {
    super.initState();
    Account.I.addListener(_changed);
    _text.addListener(() => setState(() {}));
    _as = _who;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String get _who => '${Account.I.id}/${Account.I.role}/${Account.I.perms.join()}';
  int _answers = 0;
  int _inbox = 0; // the waiting questions his list was read with

  /// When the account changes, or an answer or a question comes, the page is read again.
  void _changed() {
    final came = Account.I.answers > _answers;
    _answers = Account.I.answers;
    final more = Account.I.canAnswer && Account.I.inbox != _inbox;
    _inbox = Account.I.inbox;
    if (_who == _as) {
      if (came || more) _load();
      return;
    }
    _as = _who;
    _mine = null;
    _box = null;
    _load();
  }

  @override
  void dispose() {
    Account.I.removeListener(_changed);
    _text.dispose();
    _find.dispose();
    _talk.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final a = Account.I;
    if (!a.has) {
      if (mounted) setState(() {});
      return;
    }
    if (_loading) {
      _stale = true;
      return;
    }
    _loading = true;
    final find = _find.text.trim();
    final r = a.canAnswer
        ? await a.call('GET', find.isNotEmpty ? '/q/inbox?find=${Uri.encodeQueryComponent(find)}' : (_tab == 2 ? '/q/inbox?star=1' : '/q/inbox?open=${_tab == 0 ? 1 : 0}'))
        : await a.call('GET', '/q/mine');
    _loading = false;
    if (!mounted) return;
    if (_stale) {
      _stale = false;
      return _load();
    }
    setState(() {
      _error = r.error;
      if (!r.ok) return;
      if (a.canAnswer) {
        _box = r.list();
        _ready = [for (final x in (r.data!['ready'] as List? ?? const [])) '$x'];
        _inbox = ((r.data!['counts'] as Map?)?['inbox'] as num?)?.toInt() ?? a.inbox;
        a.setInbox(_inbox);
      } else {
        _mine = r.list();
        a.sawAnswers();
      }
    });
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.length < 5) {
      toast(context, 'اكتب سؤالك أولًا.', bad: true);
      return;
    }
    final first = !Account.I.has || Account.I.name.isEmpty;
    var name = Account.I.name;
    if (first && !Store.I.closed.contains('ask_name')) {
      // asked once, and only whoever wishes answers
      final n = await askText(context, 'اسمك أو كنيتك', hint: 'اختياري، يراه الشيخ وحده');
      if (!mounted) return;
      Store.I.closeHint('ask_name');
      name = n ?? '';
    }
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final e = await Account.I.ask(t, name, ch: _door == kDoors.first ? '' : _door);
    if (!mounted) return;
    setState(() => _sending = false);
    if (e != null) {
      toast(context, e, bad: true);
      return;
    }
    _text.clear();
    toast(context, 'وصل سؤالك، ويظهر الجواب هنا');
    await _load();
    if (_talk.hasClients) _talk.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    if (Push.I.supported && !Push.I.allowed && mounted && !Store.I.closed.contains('ask_push')) {
      Store.I.closeHint('ask_push');
      if (await confirm(context, 'إشعار عند الجواب', 'أتريد أن يصلك إشعار حين يجيبك الشيخ؟', yes: 'نعم')) await Push.I.ask();
    }
  }

  Future<void> _delete(int id) async {
    if (!await confirm(context, 'حذف السؤال', 'يُحذف سؤالك وجوابه من عندك وعند الشيخ نهائيًا.', yes: 'حذف', danger: true)) return;
    final r = await Account.I.call('DELETE', '/q/$id');
    if (!mounted) return;
    if (!r.ok) toast(context, r.error!, bad: true);
    _load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Account.I, Live.I]),
        builder: (context, _) {
          final a = Account.I;
          // the keyboard takes its room from the page, which is how the page knows he is writing
          if (!a.canAnswer) return LayoutBuilder(builder: (context, box) => _forReader(context, box.maxHeight < MediaQuery.of(context).size.height * 0.8));
          return RefreshIndicator(
            color: toneOf(context),
            edgeOffset: MediaQuery.of(context).padding.top,
            onRefresh: () async {
              await a.refresh();
              await _load();
            },
            child: ListView(
              controller: widget.controller,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top, bottom: barRoom(context) + 150),
              children: _forSheikh(context),
            ),
          );
        },
      );

  // ───────────────────────── the reader ─────────────────────────

  Widget _forReader(BuildContext context, bool typing) {
    final a = Account.I;
    final mq = MediaQuery.of(context);
    final mine = _mine ?? const [];
    final dark = isDark(context);
    final Widget talk;
    if (_error != null && _mine == null) {
      talk = ListView(controller: widget.controller, children: [Waiting(failed: true, onRetry: _load, words: _error)]);
    } else if (a.has && _mine == null) {
      talk = const Waiting();
    } else if (mine.isEmpty) {
      talk = ListView(controller: widget.controller, padding: const EdgeInsets.only(top: 6), children: [
        const Padding(padding: EdgeInsets.fromLTRB(40, 26, 40, 8), child: Icon(CupertinoIcons.chat_bubble_2, size: 52, color: Color(0xFF2E8B63))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 34),
          child: Text(
              a.askOpen
                  ? 'اكتب سؤالك في الأسفل.\nيصلك جواب الشيخ هنا، ولا يراه غيرك إلا إذا نشره الشيخ بلا اسمك.'
                  : 'تُفتح الأسئلة حين يتهيأ الشيخ لاستقبالها.${a.isBoss ? '\nافتحها من خانتك في «المزيد».' : ''}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15.5, height: 1.9, fontWeight: FontWeight.w500, color: mutedOf(context))),
        ),
      ]);
    } else {
      // the newest at the foot, by the place of writing
      talk = ListView.builder(
        controller: _talk,
        reverse: true,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        itemCount: mine.length,
        itemBuilder: (c, i) => _Talk(mine[i], onDelete: () => _delete((mine[i]['id'] as num).toInt())),
      );
    }
    return Column(children: [
      SizedBox(height: mq.padding.top),
      PageHead(title: 'اسأل الشيخ', actions: [
        if (a.has) TopAction(CupertinoIcons.refresh, tip: 'تحديث', onTap: _load),
        if (a.has) const SizedBox(width: 8),
      ]),
      if (!typing)
        Sheet(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          onTap: () => push(context, const FatwasPage()),
          child: Row(children: [
            const IconSquare(CupertinoIcons.chat_bubble_2_fill, color: Color(0xFFFF9500), size: 36),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('أجوبة الشيخ', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.35)),
                Text(Live.I.fatwas.isEmpty ? 'ما ينشره الشيخ من أجوبته تجده هنا' : 'أجوبة نشرها الشيخ لينتفع بها الناس (${Live.I.fatwas.length})', style: TextStyle(fontSize: 12.8, height: 1.5, color: mutedOf(context))),
              ]),
            ),
            Icon(CupertinoIcons.chevron_left, size: 16, color: mutedOf(context).withValues(alpha: .6)),
          ]),
        ),
      if (!typing && a.word.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(gradient: toneGrad(context, alpha: dark ? 0.2 : 0.1), borderRadius: BorderRadius.circular(18)),
            child: Text(a.word, style: TextStyle(fontSize: 14, height: 1.75, fontWeight: FontWeight.w600, color: inkOf(context))),
          ),
        ),
      if (!typing && a.has && mine.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text('رقمك عند الشيخ: ${a.id} · محادثتك معه خاصة بك', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: mutedOf(context))),
        ),
      Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: talk)),
      if (a.askOpen) _writer(context) else if (mine.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('استقبال الأسئلة متوقف الآن.', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: mutedOf(context)))),
      SizedBox(height: mq.padding.bottom + 2),
    ]);
  }

  /// The place of writing: the door of the question, the words, and answers that look like it.
  Widget _writer(BuildContext context) {
    final dark = isDark(context);
    final like = _alike(_text.text);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: dark ? null : const [BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 3))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_text.text.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Builder(
              builder: (at) => TextButton(
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6)),
                onPressed: () async {
                  final v = await showGlassMenuFrom<String>(at, [for (final d in kDoors) MenuItem(d, d, d == _door ? CupertinoIcons.checkmark_alt : null)]);
                  if (v != null && mounted) setState(() => _door = v);
                },
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('الباب: $_door', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 4),
                  const Icon(CupertinoIcons.chevron_up_chevron_down, size: 12),
                ]),
              ),
            ),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: TextField(
              controller: _text,
              minLines: 1,
              maxLines: 6,
              maxLength: 2000,
              textInputAction: TextInputAction.newline,
              style: const TextStyle(fontSize: 16.5, height: 1.6),
              decoration: const InputDecoration(
                hintText: 'اكتب سؤالك هنا…',
                counterText: '',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: 'أرسل السؤال',
            child: Pulse(
              low: 0.9,
              child: GestureDetector(
                onTap: _sending ? null : _send,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: toneGrad(context)),
                  child: _sending
                      ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                      : Icon(CupertinoIcons.arrow_up, size: 22, color: dark ? Colors.black : Colors.white),
                ),
              ),
            ),
          ),
        ]),
        if (like.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(6, 4, 6, 0), child: Text('ربما تجد جوابك هنا:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: toneOf(context)))),
          for (final f in like)
            InkWell(
              onTap: () => push(context, FatwaPage(f)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                child: Row(children: [
                  Icon(CupertinoIcons.text_bubble, size: 17, color: toneOf(context)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(f.q, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))),
                  Icon(CupertinoIcons.chevron_left, size: 14, color: mutedOf(context)),
                ]),
              ),
            ),
        ],
      ]),
    );
  }

  /// Published answers whose words are those of the question being written.
  static const _common = {'ما', 'هل', 'في', 'من', 'علي', 'عن', 'حكم', 'الي', 'هو', 'هي', 'ان', 'او', 'اذا', 'كيف', 'يجوز', 'السلام', 'عليكم', 'ورحمه', 'الله', 'شيخنا', 'الشيخ', 'هذا', 'مع', 'لا', 'التي', 'الذي', 'كان', 'سوال'};
  List<Fatwa> _alike(String t) {
    if (t.trim().length < 10) return const [];
    final w = norm(t).split(RegExp(r'[^\u0621-\u064A]+')).where((x) => x.length > 2 && !_common.contains(x)).toSet();
    if (w.isEmpty) return const [];
    final hits = <(int, Fatwa)>[
      for (final f in Live.I.fatwas) (w.where(f.key.contains).length, f),
    ].where((h) => h.$1 >= (w.length == 1 ? 1 : 2)).toList()
      ..sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final h in hits.take(2)) h.$2];
  }

  // ───────────────────────── the sheikh ─────────────────────────

  List<Widget> _forSheikh(BuildContext context) {
    final a = Account.I;
    final box = _box;
    final finding = _find.text.trim().isNotEmpty;
    return [
      PageHead(title: 'اسأل الشيخ', actions: [
        Builder(
          builder: (at) => TopAction(CupertinoIcons.ellipsis, tip: 'خيارات', onTap: () async {
            final v = await showGlassMenuFrom<int>(at, const [
              MenuItem(0, 'تحديث', CupertinoIcons.refresh),
              MenuItem(1, 'الأجوبة الجاهزة', CupertinoIcons.text_badge_checkmark),
              MenuItem(2, 'الأجوبة المنشورة', CupertinoIcons.chat_bubble_2),
            ]);
            if (!context.mounted) return;
            if (v == 0) _load();
            if (v == 1) {
              await push(context, ReadyPage(_ready));
              _load();
            }
            if (v == 2) push(context, const FatwasPage());
          }),
        ),
        const SizedBox(width: 8),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: SearchPill(controller: _find, hint: 'ابحث في الأسئلة والأجوبة', autofocus: false, onChanged: (_) {
          setState(() {});
          _load();
        }),
      ),
      if (!finding)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: LensTabs(
            items: [a.inbox > 0 ? 'تنتظر (${a.inbox})' : 'تنتظر', 'أُجيبت', 'المميّزة'],
            selected: _tab,
            onChanged: (i) {
              setState(() {
                _tab = i;
                _box = null;
              });
              _load();
            },
          ),
        ),
      if (!a.askOpen)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text('الأسئلة مغلقة الآن، فلا يصل جديد. ${a.isBoss ? 'تُفتح من خانتك في «المزيد».' : ''}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedOf(context))),
        ),
      if (box == null)
        Padding(padding: const EdgeInsets.only(top: 50), child: Waiting(failed: _error != null, onRetry: _load, words: _error))
      else if (box.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 50),
          child: Nothing(CupertinoIcons.tray, finding ? 'لا شيء بهذه الكلمة' : const ['لا أسئلة تنتظر الجواب', 'الأسئلة التي تجيب عنها تجدها هنا', 'ما تميّزه من الأسئلة تجده هنا'][_tab]),
        )
      else
        for (final q in box)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Sheet(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: 'reader'), builder: (_) => AnswerPage(q, ready: _ready)));
                _load();
              },
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  NameCircle('${q['name']}'.isEmpty ? 'س' : '${q['name']}', size: 30),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${q['name']}'.isEmpty ? 'سائل' : '${q['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                  if (q['pin'] == 1) const Padding(padding: EdgeInsetsDirectional.only(end: 6), child: Icon(CupertinoIcons.pin_fill, size: 15, color: Color(0xFFFF9500))),
                  if (q['star'] == 1) const Padding(padding: EdgeInsetsDirectional.only(end: 6), child: Icon(CupertinoIcons.flag_fill, size: 15, color: Color(0xFFFF9500))),
                  Text(whenOf((q['at'] as num).toInt()), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                ]),
                if ('${q['ch'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${q['ch']}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: toneOf(context)))),
                const SizedBox(height: 8),
                Text(q['first'] == 1 ? 'رسالة منك إليه' : '${q['text']}', maxLines: 6, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5, height: 1.9, color: inkOf(context))),
                if (q['ans'] != null) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    Icon(q['pub'] != null ? CupertinoIcons.globe : CupertinoIcons.checkmark_circle_fill, size: 15, color: toneOf(context)),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${q['ans']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.7, fontWeight: FontWeight.w500, color: mutedOf(context)))),
                  ]),
                ],
              ]),
            ),
          ),
    ];
  }
}

/// One question and its answer as in a private talk: his words on one side, the sheikh's on the other.
class _Talk extends StatelessWidget {
  final Map<String, dynamic> q;
  final VoidCallback onDelete;
  const _Talk(this.q, {required this.onDelete});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final first = q['first'] == 1, ans = q['ans'] as String?;
    final width = MediaQuery.of(context).size.width.clamp(0, 720) * 0.86;
    Widget side(bool mine, List<Widget> children) => Align(
          alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
          child: Container(
            constraints: BoxConstraints(maxWidth: width),
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
            decoration: BoxDecoration(
              color: mine ? (dark ? const Color(0xFF1C1C1E) : Colors.white) : null,
              gradient: mine ? null : toneGrad(context, alpha: dark ? 0.26 : 0.15),
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(20),
                topEnd: const Radius.circular(20),
                bottomStart: Radius.circular(mine ? 5 : 20),
                bottomEnd: Radius.circular(mine ? 20 : 5),
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: children),
          ),
        );
    final small = TextStyle(fontSize: 12, height: 1.6, fontWeight: FontWeight.w600, color: mutedOf(context));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!first)
          side(true, [
            if ('${q['ch'] ?? ''}'.isNotEmpty) Text('${q['ch']}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: toneOf(context))),
            SelectionArea(child: Text('${q['text']}', style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5, height: 1.85, color: inkOf(context)))),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(ans != null ? CupertinoIcons.checkmark_circle_fill : (q['read_at'] != null ? CupertinoIcons.eye : CupertinoIcons.clock), size: 13, color: mutedOf(context)),
              const SizedBox(width: 5),
              Text('${ans != null ? 'أُجيب' : (q['read_at'] != null ? 'قرأه الشيخ' : 'بانتظار الشيخ')} · ${whenOf((q['at'] as num).toInt())}', style: small),
              const SizedBox(width: 10),
              GestureDetector(behavior: HitTestBehavior.opaque, onTap: onDelete, child: Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4), child: Text('حذف', style: small.copyWith(color: kRed)))),
            ]),
          ]),
        if (ans != null)
          side(false, [
            ToneShade(child: Text(first ? 'رسالة من الشيخ' : 'جواب الشيخ', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
            const SizedBox(height: 2),
            SelectionArea(child: Text(ans, style: TextStyle(fontFamily: 'Amiri', fontSize: 19, height: 1.9, color: inkOf(context)))),
            if (q['ans_at'] != null) Text(whenOf((q['ans_at'] as num).toInt()), style: small),
            if (q['pub'] != null) Text('نشره الشيخ لينتفع به الناس، بلا اسمك', style: small),
          ]),
      ]),
    );
  }
}

/// «أجوبة الشيخ»: the answers he published, found by a word or by their door.
class FatwasPage extends StatefulWidget {
  const FatwasPage({super.key});
  @override
  State<FatwasPage> createState() => _FatwasPageState();
}

class _FatwasPageState extends State<FatwasPage> {
  final _c = TextEditingController();
  String _door = 'الكل';
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('أجوبة الشيخ')),
        body: ListenableBuilder(
          listenable: Live.I,
          builder: (context, _) {
            final all = Live.I.fatwas;
            final doors = ['الكل', for (final d in kDoors) if (all.any((f) => f.ch == d)) d];
            final words = norm(_c.text).split(' ');
            final list = all.where((f) => (_door == 'الكل' || f.ch == _door) && words.every(f.key.contains)).toList();
            if (all.isEmpty) return const Nothing(CupertinoIcons.chat_bubble_2, 'لم يُنشر جواب بعد\nما ينشره الشيخ من أجوبته تجده هنا');
            return ListView(padding: EdgeInsets.only(bottom: barRoom(context) + 150), children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), child: SearchPill(controller: _c, hint: 'ابحث في الأجوبة', autofocus: false, onChanged: (_) => setState(() {}))),
              if (doors.length > 2) Padding(padding: const EdgeInsets.only(bottom: 10), child: Pills<String>(values: doors, selected: doors.contains(_door) ? _door : 'الكل', label: (d) => d, scroll: true, onChanged: (d) => setState(() => _door = d))),
              if (list.isEmpty) const Padding(padding: EdgeInsets.only(top: 40), child: Nothing(CupertinoIcons.search, 'لا جواب بهذه الكلمة')),
              for (final f in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Sheet(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                    onTap: () => push(context, FatwaPage(f)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (f.ch.isNotEmpty) Text(f.ch, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: toneOf(context))),
                      Text(f.q, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.6, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(f.a, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Amiri', fontSize: 17.5, height: 1.8, color: inkOf(context).withValues(alpha: 0.85))),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      );
}

class FatwaPage extends StatelessWidget {
  final Fatwa f;
  const FatwaPage(this.f, {super.key});
  @override
  Widget build(BuildContext context) {
    final words = 'السؤال: ${f.q}\n\nالجواب: ${f.a}\n\nالشيخ فيصل الحاشدي\n${Live.I.site}';
    return Scaffold(
      appBar: AppBar(title: const Text('جواب الشيخ'), actions: [
        TopAction(CupertinoIcons.doc_on_doc, tip: 'نسخ', onTap: () {
          Clipboard.setData(ClipboardData(text: words));
          toast(context, 'نُسخ السؤال وجوابه');
        }),
        Builder(builder: (at) => TopAction(CupertinoIcons.share, tip: 'مشاركة', onTap: () => shareIt(at, words))),
        if (Account.I.canAnswer)
          TopAction(CupertinoIcons.trash, tip: 'إلغاء النشر', color: kRed, onTap: () async {
            if (!await confirm(context, 'إلغاء النشر', 'يزول من أجوبة الشيخ عند الجميع، ويبقى عند السائل.', yes: 'ألغِ النشر', danger: true)) return;
            final r = await Account.I.call('DELETE', '/fatwa/${f.id}');
            if (r.ok) await Live.I.refresh();
            if (!context.mounted) return;
            toast(context, r.ok ? 'أُلغي النشر' : r.error!, bad: !r.ok);
            if (r.ok) Navigator.of(context).pop();
          }),
        const SizedBox(width: 14),
      ]),
      body: ListView(padding: EdgeInsets.only(top: 8, bottom: barRoom(context) + 150), children: [
        Sheet(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.ch.isEmpty ? 'السؤال' : 'السؤال · ${f.ch}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: mutedOf(context))),
            const SizedBox(height: 6),
            SelectionArea(child: Text(f.q, style: TextStyle(fontFamily: 'Amiri', fontSize: Store.I.fontSize, height: 1.9, color: inkOf(context)))),
          ]),
        ),
        const SizedBox(height: 12),
        Sheet(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const ToneShade(child: Text('جواب الشيخ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
            const SizedBox(height: 6),
            SelectionArea(child: Text(f.a, style: TextStyle(fontFamily: 'Amiri', fontSize: Store.I.fontSize, height: 1.95, color: inkOf(context)))),
          ]),
        ),
      ]),
    );
  }
}

/// The sheikh's ready answers: written once, and put in an answer with one press.
class ReadyPage extends StatefulWidget {
  final List<String> list;
  const ReadyPage(this.list, {super.key});
  @override
  State<ReadyPage> createState() => _ReadyPageState();
}

class _ReadyPageState extends State<ReadyPage> {
  late List<String> _l = [...widget.list];
  Future<void> _save(List<String> l) async {
    final r = await Account.I.call('PUT', '/ready', {'list': l});
    if (!mounted) return;
    if (r.ok) {
      setState(() => _l = [for (final x in r.data!['ready'] as List) '$x']);
    } else {
      toast(context, r.error!, bad: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الأجوبة الجاهزة')),
        body: ListView(padding: EdgeInsets.only(top: 8, bottom: barRoom(context) + 150), children: [
          Padding(padding: const EdgeInsets.fromLTRB(24, 4, 24, 10), child: Text('عبارات تتكرر في أجوبتك: تكتبها مرة، ثم تضعها في الجواب بضغطة.', style: TextStyle(fontSize: 14, height: 1.8, color: mutedOf(context)))),
          GroupCard(children: [
            for (var i = 0; i < _l.length; i++)
              GroupTile(
                icon: CupertinoIcons.text_bubble_fill,
                title: _l[i],
                trailing: IconButton(icon: const Icon(CupertinoIcons.trash, size: 19, color: kRed), tooltip: 'حذف', onPressed: () => _save([..._l]..removeAt(i))),
                onTap: () async {
                  final v = await askText(context, 'تعديل العبارة', initial: _l[i], lines: 6);
                  if (v != null && v.isNotEmpty) _save([..._l]..[i] = v);
                },
              ),
            GroupTile(
              icon: CupertinoIcons.plus_circle_fill,
              title: 'أضف عبارة',
              onTap: () async {
                final v = await askText(context, 'عبارة جاهزة', lines: 6, hint: 'مثل: راجع كتابي كذا');
                if (v != null && v.isNotEmpty) _save([..._l, v]);
              },
            ),
          ]),
        ]),
      );
}

/// A question in full, and the place where the sheikh writes its answer.
class AnswerPage extends StatefulWidget {
  final Map<String, dynamic> q;
  final List<String> ready;
  const AnswerPage(this.q, {super.key, this.ready = const []});
  @override
  State<AnswerPage> createState() => _AnswerPageState();
}

class _AnswerPageState extends State<AnswerPage> {
  late final _ans = TextEditingController(text: '${widget.q['ans'] ?? ''}');
  bool _busy = false;
  late bool _blocked = widget.q['blocked'] == 1 || widget.q['blocked'] == true;
  late bool _star = widget.q['star'] == 1, _pin = widget.q['pin'] == 1, _publish = widget.q['pub'] != null;
  late final _q = TextEditingController(text: '${widget.q['text']}');
  List<Map<String, dynamic>> _past = [];
  int get _id => (widget.q['id'] as num).toInt();

  @override
  void initState() {
    super.initState();
    Account.I.call('POST', '/q/$_id/mark', {'read': true});
    // what he asked before: it helps in the answer
    Account.I.call('GET', '/q/inbox?of=${widget.q['by']}').then((r) {
      if (mounted && r.ok) setState(() => _past = r.list().where((x) => x['id'] != widget.q['id']).toList());
    });
  }

  Future<void> _mark(String k, bool v) async {
    setState(() => k == 'star' ? _star = v : _pin = v);
    final r = await Account.I.call('POST', '/q/$_id/mark', {k: v});
    if (!mounted || r.ok) return;
    setState(() => k == 'star' ? _star = !v : _pin = !v);
    toast(context, r.error!, bad: true);
  }

  Future<void> _write() async {
    final t = await askText(context, 'رسالة إلى السائل', lines: 8, hint: 'تصل إليه في محادثته معك');
    if (t == null || t.length < 2 || !mounted) return;
    final r = await Account.I.call('POST', '/q/to', {'id': widget.q['by'], 'text': t});
    if (mounted) toast(context, r.ok ? 'وصلت الرسالة' : r.error!, bad: !r.ok);
  }

  @override
  void dispose() {
    _ans.dispose();
    _q.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _ans.text.trim();
    if (t.length < 2) {
      toast(context, 'اكتب الجواب أولًا.', bad: true);
      return;
    }
    setState(() => _busy = true);
    final r = await Account.I.call('POST', '/q/$_id/answer', {'text': t, 'publish': _publish, 'q': _q.text.trim()});
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      toast(context, r.error!, bad: true);
      return;
    }
    if (_publish || widget.q['pub'] != null) Live.I.refresh();
    toast(context, _publish ? 'وصل الجواب إلى السائل، ونُشر بلا اسمه' : 'وصل الجواب إلى السائل');
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'حذف السؤال', 'يُحذف السؤال وجوابه عندك وعند السائل نهائيًا.', yes: 'حذف', danger: true)) return;
    final r = await Account.I.call('DELETE', '/q/$_id?pub=1');
    if (r.ok) Live.I.refresh();
    if (!mounted) return;
    if (!r.ok) {
      toast(context, r.error!, bad: true);
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _block() async {
    final on = !_blocked;
    if (on && !await confirm(context, 'حجب السائل', 'لا يستطيع هذا الحساب أن يرسل أسئلة بعد الآن. ويمكنك رفع الحجب متى شئت.', yes: 'حجب', danger: true)) return;
    final r = await Account.I.call('POST', '/block', {'id': widget.q['by'], 'on': on});
    if (!mounted) return;
    if (!r.ok) {
      toast(context, r.error!, bad: true);
      return;
    }
    setState(() => _blocked = on);
    toast(context, on ? 'حُجب السائل' : 'رُفع الحجب');
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    final name = '${q['name']}'.isEmpty ? 'سائل' : '${q['name']}';
    return Scaffold(
      appBar: AppBar(title: const Text('السؤال'), actions: [
        TopAction(_pin ? CupertinoIcons.pin_fill : CupertinoIcons.pin, tip: 'تثبيت في الأعلى', color: _pin ? const Color(0xFFFF9500) : null, onTap: () => _mark('pin', !_pin)),
        TopAction(_star ? CupertinoIcons.flag_fill : CupertinoIcons.flag, tip: 'تمييز', color: _star ? const Color(0xFFFF9500) : null, onTap: () => _mark('star', !_star)),
        const SizedBox(width: 14),
      ]),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: 8, bottom: 60),
        children: [
          Sheet(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                NameCircle(name, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                    Text('رقم الحساب ${q['by']} · ${whenOf((q['at'] as num).toInt())}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              if ('${q['ch'] ?? ''}'.isNotEmpty) Text('${q['ch']}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: toneOf(context))),
              SelectionArea(child: Text(q['first'] == 1 ? 'رسالة منك إليه' : '${q['text']}', style: TextStyle(fontFamily: 'Amiri', fontSize: 20, height: 2.0, color: inkOf(context)))),
            ]),
          ),
          const SizedBox(height: 12),
          Sheet(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const ToneShade(child: Text('الجواب', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
              const SizedBox(height: 10),
              TextField(
                controller: _ans,
                minLines: 6,
                maxLines: 18,
                maxLength: 6000,
                style: const TextStyle(fontSize: 16.5, height: 1.85),
                decoration: InputDecoration(
                  hintText: 'اكتب الجواب هنا',
                  counterText: '',
                  fillColor: isDark(context) ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFF5F5F8),
                ),
              ),
              if (widget.ready.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Builder(
                    builder: (at) => TextButton(
                      onPressed: () async {
                        final v = await showGlassMenuFrom<int>(at, [for (var i = 0; i < widget.ready.length; i++) MenuItem(i, widget.ready[i].length > 46 ? '${widget.ready[i].substring(0, 46)}…' : widget.ready[i])]);
                        if (v == null) return;
                        _ans.text = '${_ans.text.trim()}${_ans.text.trim().isEmpty ? '' : '\n'}${widget.ready[v]}';
                      },
                      child: const Text('ضع عبارة جاهزة'),
                    ),
                  ),
                ),
              if (q['first'] != 1) ...[
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('انشره لينتفع به الناس', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                      Text('يظهر في «أجوبة الشيخ» بلا اسم السائل', style: TextStyle(fontSize: 12.8, color: mutedOf(context))),
                    ]),
                  ),
                  Switch.adaptive(value: _publish, onChanged: (v) => setState(() => _publish = v)),
                ]),
                if (_publish) ...[
                  const SizedBox(height: 8),
                  Text('السؤال كما سيُنشر. احذف منه ما يعرّف بصاحبه.', style: TextStyle(fontSize: 12.8, height: 1.7, color: mutedOf(context))),
                  const SizedBox(height: 6),
                  TextField(controller: _q, minLines: 2, maxLines: 8, maxLength: 2000, style: const TextStyle(fontSize: 15.5, height: 1.8), decoration: InputDecoration(counterText: '', fillColor: isDark(context) ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFF5F5F8))),
                ],
              ],
              const SizedBox(height: 14),
              SoftButton(label: _busy ? 'يُرسل…' : (q['ans'] == null ? 'أرسل الجواب' : 'احفظ تعديل الجواب'), icon: CupertinoIcons.paperplane_fill, onTap: _busy ? null : _send),
            ]),
          ),
          if (_past.isNotEmpty)
            GroupCard(title: 'محادثته السابقة', children: [
              for (final x in _past.take(10))
                GroupTile(
                  icon: x['ans'] != null ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.clock_fill,
                  title: x['first'] == 1 ? '${x['ans']}' : '${x['text']}',
                  subtitle: x['ans'] != null && x['first'] != 1 ? '${x['ans']}' : whenOf((x['at'] as num).toInt()),
                ),
            ]),
          GroupCard(children: [
            GroupTile(icon: CupertinoIcons.pencil, title: 'اكتب إليه رسالة', subtitle: 'تصل في محادثته معك، بلا سؤال قبلها', onTap: _write),
            GroupTile(
              icon: CupertinoIcons.doc_on_doc_fill,
              title: 'نسخ السؤال',
              onTap: () {
                Clipboard.setData(ClipboardData(text: '${q['text']}'));
                toast(context, 'نُسخ السؤال');
              },
            ),
            GroupTile(icon: CupertinoIcons.nosign, title: _blocked ? 'رفع الحجب عن السائل' : 'حجب السائل', subtitle: _blocked ? 'محجوب الآن' : 'يُمنع من إرسال الأسئلة', onTap: _block),
            GroupTile(icon: CupertinoIcons.trash_fill, color: kRed, title: 'حذف السؤال', titleColor: kRed, onTap: _delete),
          ]),
        ],
      ),
    );
  }
}
