import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/account.dart';
import 'kit.dart';
import 'parts.dart';

/// «اسأل الشيخ»: the reader writes his question and finds its answer here; the sheikh, and whoever he
/// allows, find the questions here and answer them. No one else reads them.
class AskTab extends StatefulWidget {
  final ScrollController controller;
  const AskTab({super.key, required this.controller});
  @override
  State<AskTab> createState() => _AskTabState();
}

class _AskTabState extends State<AskTab> {
  final _text = TextEditingController();
  final _name = TextEditingController();
  List<Map<String, dynamic>>? _mine, _box;
  String? _error;
  bool _sending = false, _loading = false;
  int _tab = 0; // for the sheikh: 0 waiting, 1 answered
  String _as = '';

  @override
  void initState() {
    super.initState();
    _name.text = Account.I.name;
    Account.I.addListener(_changed);
    _as = _who;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String get _who => '${Account.I.id}/${Account.I.role}/${Account.I.perms.join()}';

  /// When the account changes (made, joined by an invitation, deleted) the page is read again.
  void _changed() {
    if (_who == _as) return;
    _as = _who;
    if (_name.text.isEmpty) _name.text = Account.I.name;
    _mine = null;
    _box = null;
    _load();
  }

  @override
  void dispose() {
    Account.I.removeListener(_changed);
    _text.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final a = Account.I;
    if (!a.has || _loading) {
      if (mounted) setState(() {});
      return;
    }
    _loading = true;
    final r = a.canAnswer ? await a.call('GET', '/q/inbox?open=${_tab == 0 ? 1 : 0}') : await a.call('GET', '/q/mine');
    _loading = false;
    if (!mounted) return;
    setState(() {
      _error = r.error;
      if (!r.ok) return;
      if (a.canAnswer) {
        _box = r.list();
        a.setInbox(((r.data!['counts'] as Map?)?['inbox'] as num?)?.toInt() ?? a.inbox);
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
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final e = await Account.I.ask(t, _name.text.trim());
    if (!mounted) return;
    setState(() => _sending = false);
    if (e != null) {
      toast(context, e, bad: true);
      return;
    }
    _text.clear();
    toast(context, 'وصل سؤالك إلى الشيخ');
    _load();
  }

  Future<void> _delete(int id) async {
    if (!await confirm(context, 'حذف السؤال', 'يُحذف سؤالك وجوابه نهائيًا.', yes: 'حذف', danger: true)) return;
    final r = await Account.I.call('DELETE', '/q/$id');
    if (!mounted) return;
    if (!r.ok) toast(context, r.error!, bad: true);
    _load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Account.I,
        builder: (context, _) {
          final a = Account.I;
          final top = MediaQuery.of(context).padding.top;
          return RefreshIndicator(
            color: toneOf(context),
            edgeOffset: top,
            onRefresh: () async {
              await a.refresh();
              await _load();
            },
            child: ListView(
              controller: widget.controller,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
              children: a.canAnswer ? _forSheikh(context) : _forReader(context),
            ),
          );
        },
      );

  // ───────────────────────── the reader ─────────────────────────

  List<Widget> _forReader(BuildContext context) {
    final a = Account.I;
    final mine = _mine ?? const [];
    return [
      const PageHead(title: 'اسأل الشيخ'),
      const SizedBox(height: 6),
      if (!a.askOpen)
        Sheet(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          child: Column(children: [
            const IconSquare(CupertinoIcons.chat_bubble_text_fill, color: Color(0xFF2E8B63), size: 62),
            const SizedBox(height: 14),
            const Text('الأسئلة مغلقة الآن', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.5)),
            const SizedBox(height: 6),
            Text(a.isBoss ? 'افتحها من لوحتك حين يتهيأ الشيخ لاستقبال الأسئلة.' : 'تُفتح حين يتهيأ الشيخ لاستقبال الأسئلة، وتبقى أسئلتك السابقة وأجوبتها هنا.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.8, fontWeight: FontWeight.w500, color: mutedOf(context))),
          ]),
        )
      else
        Sheet(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const IconSquare(CupertinoIcons.chat_bubble_text_fill, color: Color(0xFF2E8B63), size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('اكتب سؤالك للشيخ', style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800)),
                  Text('لا يقرؤه إلا الشيخ ومن يأذن له', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: mutedOf(context))),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            TextField(
              controller: _text,
              minLines: 4,
              maxLines: 10,
              maxLength: 2000,
              textInputAction: TextInputAction.newline,
              style: const TextStyle(fontSize: 16.5, height: 1.8),
              decoration: InputDecoration(
                hintText: 'سؤال واحد واضح في كل رسالة',
                counterText: '',
                fillColor: isDark(context) ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFF5F5F8),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              maxLength: 40,
              textInputAction: TextInputAction.done,
              style: const TextStyle(fontSize: 15.5),
              decoration: InputDecoration(
                hintText: 'اسمك أو كنيتك (إن شئت)',
                counterText: '',
                prefixIcon: Icon(CupertinoIcons.person, size: 19, color: mutedOf(context)),
                fillColor: isDark(context) ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFF5F5F8),
              ),
            ),
            const SizedBox(height: 14),
            SoftButton(label: _sending ? 'يُرسل…' : 'أرسل السؤال', icon: CupertinoIcons.paperplane_fill, onTap: _sending ? null : _send),
          ]),
        ),
      if (_error != null && _mine == null)
        Padding(padding: const EdgeInsets.only(top: 30), child: Waiting(failed: true, onRetry: _load, words: _error))
      else if (mine.isNotEmpty) ...[
        const SectionHead('أسئلتي'),
        for (final q in mine)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _QCard(
              text: '${q['text']}',
              at: (q['at'] as num).toInt(),
              answer: q['ans'] as String?,
              answerAt: (q['ans_at'] as num?)?.toInt(),
              onDelete: () => _delete((q['id'] as num).toInt()),
            ),
          ),
      ] else if (a.askOpen)
        GroupCard(title: 'كيف تكون', children: const [
          GroupTile(icon: CupertinoIcons.pencil, title: 'تكتب سؤالك', subtitle: 'سؤال واحد واضح في كل رسالة'),
          GroupTile(icon: CupertinoIcons.paperplane_fill, title: 'يصل إلى الشيخ', subtitle: 'لا يراه غير الشيخ ومن يأذن له'),
          GroupTile(icon: CupertinoIcons.text_bubble_fill, title: 'يأتيك الجواب', subtitle: 'تجده في هذه الصفحة حين يجيب الشيخ'),
        ]),
    ];
  }

  // ───────────────────────── the sheikh ─────────────────────────

  List<Widget> _forSheikh(BuildContext context) {
    final a = Account.I;
    final box = _box;
    return [
      PageHead(title: 'اسأل الشيخ', actions: [TopAction(CupertinoIcons.refresh, tip: 'تحديث', onTap: _load)]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: LensTabs(
          items: [a.inbox > 0 ? 'تنتظر الجواب (${a.inbox})' : 'تنتظر الجواب', 'أُجيبت'],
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
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text('الأسئلة مغلقة الآن، فلا يصل جديد. ${a.isBoss ? 'تُفتح من لوحتك في «المزيد».' : ''}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedOf(context))),
        ),
      if (box == null)
        Padding(padding: const EdgeInsets.only(top: 50), child: Waiting(failed: _error != null, onRetry: _load, words: _error))
      else if (box.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 50),
          child: Nothing(CupertinoIcons.tray, _tab == 0 ? 'لا أسئلة تنتظر الجواب' : 'الأسئلة التي تجيب عنها تجدها هنا'),
        )
      else
        for (final q in box)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Sheet(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: 'reader'), builder: (_) => AnswerPage(q)));
                _load();
              },
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  NameCircle('${q['name']}'.isEmpty ? 'س' : '${q['name']}', size: 30),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${q['name']}'.isEmpty ? 'سائل' : '${q['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                  Text(whenOf((q['at'] as num).toInt()), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                ]),
                const SizedBox(height: 10),
                Text('${q['text']}', maxLines: 6, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5, height: 1.9, color: inkOf(context))),
                if (q['ans'] != null) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    Icon(CupertinoIcons.checkmark_circle_fill, size: 15, color: toneOf(context)),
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

/// One of the reader's questions, and under it the sheikh's answer when it has come.
class _QCard extends StatelessWidget {
  final String text;
  final int at;
  final String? answer;
  final int? answerAt;
  final VoidCallback onDelete;
  const _QCard({required this.text, required this.at, required this.answer, required this.answerAt, required this.onDelete});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Sheet(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SelectionArea(child: Text(text, style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5, height: 1.9, color: inkOf(context)))),
        const SizedBox(height: 10),
        if (answer != null)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(gradient: toneGrad(context, alpha: dark ? 0.2 : 0.1), borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const ToneShade(child: Text('جواب الشيخ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
                const Spacer(),
                if (answerAt != null) Text(whenOf(answerAt!), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: mutedOf(context))),
              ]),
              const SizedBox(height: 6),
              SelectionArea(child: Text(answer!, style: TextStyle(fontFamily: 'Amiri', fontSize: 19, height: 1.95, color: inkOf(context)))),
            ]),
          ),
        Row(children: [
          Icon(answer == null ? CupertinoIcons.clock : CupertinoIcons.checkmark_circle, size: 14, color: mutedOf(context)),
          const SizedBox(width: 6),
          Expanded(child: Text(answer == null ? 'لم يُجب بعد · ${whenOf(at)}' : 'أرسلته ${whenOf(at)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mutedOf(context)))),
          TextButton(
            onPressed: onDelete,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: mutedOf(context)),
            child: const Text('حذف', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ]),
      ]),
    );
  }
}

/// A question in full, and the place where the sheikh writes its answer.
class AnswerPage extends StatefulWidget {
  final Map<String, dynamic> q;
  const AnswerPage(this.q, {super.key});
  @override
  State<AnswerPage> createState() => _AnswerPageState();
}

class _AnswerPageState extends State<AnswerPage> {
  late final _ans = TextEditingController(text: '${widget.q['ans'] ?? ''}');
  bool _busy = false;
  late bool _blocked = widget.q['blocked'] == 1 || widget.q['blocked'] == true;
  int get _id => (widget.q['id'] as num).toInt();

  @override
  void dispose() {
    _ans.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _ans.text.trim();
    if (t.length < 2) {
      toast(context, 'اكتب الجواب أولًا.', bad: true);
      return;
    }
    setState(() => _busy = true);
    final r = await Account.I.call('POST', '/q/$_id/answer', {'text': t});
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      toast(context, r.error!, bad: true);
      return;
    }
    toast(context, 'وصل الجواب إلى السائل');
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'حذف السؤال', 'يُحذف السؤال وجوابه عندك وعند السائل نهائيًا.', yes: 'حذف', danger: true)) return;
    final r = await Account.I.call('DELETE', '/q/$_id');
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
      appBar: AppBar(title: const Text('السؤال')),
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
              SelectionArea(child: Text('${q['text']}', style: TextStyle(fontFamily: 'Amiri', fontSize: 20, height: 2.0, color: inkOf(context)))),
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
              const SizedBox(height: 14),
              SoftButton(label: _busy ? 'يُرسل…' : (q['ans'] == null ? 'أرسل الجواب' : 'احفظ تعديل الجواب'), icon: CupertinoIcons.paperplane_fill, onTap: _busy ? null : _send),
            ]),
          ),
          GroupCard(children: [
            GroupTile(
              icon: CupertinoIcons.doc_on_doc_fill,
              title: 'نسخ السؤال',
              onTap: () {
                Clipboard.setData(ClipboardData(text: '${q['text']}'));
                toast(context, 'نُسخ السؤال');
              },
            ),
            GroupTile(icon: CupertinoIcons.hand_raised_slash, title: _blocked ? 'رفع الحجب عن السائل' : 'حجب السائل', subtitle: _blocked ? 'محجوب الآن' : 'يُمنع من إرسال الأسئلة', onTap: _block),
            GroupTile(icon: CupertinoIcons.trash_fill, color: kRed, title: 'حذف السؤال', titleColor: kRed, onTap: _delete),
          ]),
        ],
      ),
    );
  }
}
