import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/content.dart';
import '../services/account.dart';
import '../services/mail.dart';
import '../services/store.dart';
import 'kit.dart';
import 'mail.dart';
import 'parts.dart';

/// «حسابي»: the reader's number and name, the place of an invitation's code, and deleting the account.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _busy = false;

  Future<void> _run(Future<String?> Function() f, {String? done}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final e = await f();
    if (!mounted) return;
    setState(() => _busy = false);
    if (e != null) {
      toast(context, e, bad: true);
    } else if (done != null) {
      toast(context, done);
    }
  }

  Future<void> _name() async {
    final n = await askText(context, 'اسمك في التطبيق', initial: Account.I.name, hint: 'اسمك أو كنيتك');
    if (n == null || !mounted) return;
    await _run(() => Account.I.rename(n), done: 'حُفظ الاسم');
  }

  Future<void> _code() async {
    final c = await askText(context, 'رمز الدعوة', hint: 'الصق الرمز أو الرابط هنا');
    if (c == null || c.isEmpty || !mounted) return;
    final was = Account.I.role;
    await _run(() => Account.I.join(c));
    if (!mounted || Account.I.role == was) return;
    toast(context, 'انضممت بصفة: ${Account.I.roleName}');
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'حذف الحساب', 'يُحذف حسابك واسمك وبريدك وأسئلتك وأجوبتها نهائيًا، ولا يمكن التراجع. محفوظاتك تبقى في جوالك.', yes: 'حذف الحساب', danger: true)) return;
    await _run(() async {
      // the sign-in goes first, then the account with all that is in it
      final e = await Mail.I.deleteSignIn();
      return e ?? await Account.I.deleteForever();
    }, done: 'حُذف الحساب');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('حسابي')),
        body: ListenableBuilder(
          listenable: Listenable.merge([Account.I, Mail.I]),
          builder: (context, _) {
            final a = Account.I;
            return ListView(
              padding: EdgeInsets.only(top: 8, bottom: barRoom(context) + 150),
              children: [
                Sheet(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  child: Row(children: [
                    NameCircle(a.name.isEmpty ? 'ق' : a.name, size: 58),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.name.isEmpty ? (a.has ? 'بلا اسم' : 'لا حساب بعد') : a.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.4)),
                        const SizedBox(height: 2),
                        if (a.has) ToneShade(child: Text(a.roleName, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800))) else Text('القراءة لا تحتاج حسابًا', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                      ]),
                    ),
                  ]),
                ),
                if (!a.has)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 4),
                    child: Text('يُنشأ حسابك حين ترسل أول سؤال للشيخ، أو حين تسجّل الدخول ببريدك. والدخول بالبريد اختياري: يحفظ حسابك فيعود كما هو إذا غيّرت جوالك.',
                        style: TextStyle(fontSize: 13.5, height: 1.8, fontWeight: FontWeight.w500, color: mutedOf(context))),
                  ),
                GroupCard(children: [
                  if (a.has)
                    GroupTile(
                      icon: CupertinoIcons.number,
                      title: 'رقم الحساب',
                      subtitle: 'أعطه لمن يريد أن يضيفك مشرفًا',
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${a.id}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 8),
                        Icon(CupertinoIcons.doc_on_doc, size: 17, color: mutedOf(context)),
                      ]),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: '${a.id}'));
                        toast(context, 'نُسخ رقم الحساب');
                      },
                    ),
                  GroupTile(icon: CupertinoIcons.person_fill, title: 'الاسم', subtitle: a.name.isEmpty ? 'لم تكتب اسمًا' : a.name, onTap: _busy ? null : _name),
                  GroupTile(
                    icon: CupertinoIcons.envelope_fill,
                    title: 'الدخول بالبريد',
                    subtitle: Mail.I.linked ? (a.email ?? '') : (Mail.I.signedIn ? 'بقيت خطوة: فعّل بريدك' : 'يحفظ حسابك، ويعرّف بالشيخ ومشرفيه'),
                    onTap: () => push(context, const MailPage()),
                  ),
                  GroupTile(icon: CupertinoIcons.ticket_fill, title: 'لديّ رمز دعوة', subtitle: 'للشيخ ومشرفيه', onTap: _busy ? null : _code),
                ]),
                if (a.has)
                  GroupCard(children: [
                    GroupTile(icon: CupertinoIcons.trash_fill, color: kRed, title: 'حذف الحساب', titleColor: kRed, subtitle: 'يُحذف مع أسئلتك وأجوبتها نهائيًا', onTap: _busy ? null : _delete),
                  ]),
              ],
            );
          },
        ),
      );
}

/// «خانة المطوّر» for the developer, and «لوحة الشيخ» for the sheikh: the figures, the people who run the
/// app with their invitations, the switch of «اسأل الشيخ», and the colour everyone starts with.
class StaffPanel extends StatefulWidget {
  const StaffPanel({super.key});
  @override
  State<StaffPanel> createState() => _StaffPanelState();
}

class _StaffPanelState extends State<StaffPanel> {
  Map<String, dynamic>? _stats;
  List<Map<String, dynamic>>? _staff, _invites, _pending;
  String? _error;
  String? _store;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = Account.I;
    final r = await Future.wait([a.call('GET', '/stats'), a.call('GET', '/staff'), a.call('GET', '/invites')]);
    if (!mounted) return;
    setState(() {
      _error = r.map((x) => x.error).firstWhere((e) => e != null, orElse: () => null);
      if (r[0].ok) _stats = r[0].data;
      if (r[1].ok) {
        _staff = r[1].list();
        _pending = r[1].list('pending');
      }
      if (r[2].ok) _invites = r[2].list();
    });
  }

  Future<void> _do(Future<Reply> f, {String? done}) async {
    final r = await f;
    if (!mounted) return;
    toast(context, r.ok ? (done ?? 'تم') : r.error!, bad: !r.ok);
    _load();
  }

  String _words(String role, String link) => role == 'sheikh'
      ? 'دعوة الشيخ إلى تطبيق «$kAppName»\n\nافتح الرابط وانسخ الرمز، ثم في التطبيق: المزيد، ثم حسابي، ثم «لديّ رمز دعوة».\n\n$link\n\nالدعوة لشخص واحد، وتنتهي بعد استعمالها.'
      : 'دعوة للإشراف في تطبيق «$kAppName»\n\nافتح الرابط وانسخ الرمز، ثم في التطبيق: المزيد، ثم حسابي، ثم «لديّ رمز دعوة».\n\n$link\n\nالدعوة لشخص واحد، وتنتهي بعد استعمالها.';

  Future<void> _invite(String role) async {
    final r = await Account.I.call('POST', '/invites', {'role': role, 'perms': ['ask']});
    if (!mounted) return;
    if (!r.ok) {
      toast(context, r.error!, bad: true);
      return;
    }
    _load();
    _showInvite(role, '${r.data!['link']}');
  }

  void _showInvite(String role, String link) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(role == 'sheikh' ? 'رابط دعوة الشيخ' : 'رابط دعوة مشرف', textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('لشخص واحد، وينتهي بعد استعماله. أرسله لصاحبه وحده.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: mutedOf(ctx))),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: isDark(ctx) ? Colors.white10 : Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Directionality(textDirection: TextDirection.ltr, child: SelectableText(link, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: SoftButton(label: 'مشاركة', icon: CupertinoIcons.share, onTap: () => Share.share(_words(role, link)))),
              const SizedBox(width: 10),
              Expanded(
                child: SoftButton(
                  label: 'نسخ',
                  icon: CupertinoIcons.doc_on_doc,
                  soft: true,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _words(role, link)));
                    Navigator.pop(ctx);
                    toast(context, 'نُسخت الدعوة');
                  },
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Future<void> _addByNumber() async {
    final n = await askText(context, 'إضافة مشرف برقم حسابه', hint: 'رقم الحساب من 7 أرقام', type: TextInputType.number);
    final id = int.tryParse((n ?? '').trim());
    if (id == null || !mounted) return;
    await _do(Account.I.call('POST', '/staff', {'id': id, 'role': 'mod', 'perms': ['ask']}), done: 'أُضيف مشرفًا');
  }

  /// Adds the sheikh or a supervisor by his e-mail: he takes his place the moment he signs in with it.
  Future<void> _addByMail(String role) async {
    final n = await askText(context, role == 'sheikh' ? 'إضافة الشيخ ببريده' : 'إضافة مشرف ببريده', hint: 'name@example.com', type: TextInputType.emailAddress);
    final mail = (n ?? '').trim();
    if (mail.isEmpty || !mounted) return;
    final r = await Account.I.call('POST', '/staff', {'email': mail, 'role': role, 'perms': ['ask']});
    if (!mounted) return;
    toast(context, r.ok ? (r.data!['pending'] == true ? 'أُضيف. يأخذ صفته حين يسجّل الدخول بهذا البريد.' : 'أُضيف') : r.error!, bad: !r.ok);
    _load();
  }

  Future<void> _person(Map<String, dynamic> p) async {
    final a = Account.I;
    final role = '${p['role']}';
    if (role == 'dev' || (role == 'sheikh' && !a.isDev)) return;
    final perms = [for (final x in (p['perms'] as List? ?? const [])) '$x'];
    final name = '${p['name']}'.isEmpty ? 'بلا اسم' : '${p['name']}';
    final pick = await showGlassMenuFrom<String>(context, [
      if (role == 'mod') MenuItem('ask', perms.contains('ask') ? 'امنعه من الجواب عن الأسئلة' : 'ائذن له بالجواب عن الأسئلة', CupertinoIcons.chat_bubble_text),
      MenuItem('out', role == 'sheikh' ? 'أزل صفة الشيخ عن هذا الحساب' : 'أزله من الإشراف', CupertinoIcons.person_badge_minus, kRed),
    ]);
    if (pick == null || !mounted) return;
    if (pick == 'ask') {
      await _do(a.call('POST', '/staff', {'id': p['id'], 'role': 'mod', 'perms': perms.contains('ask') ? <String>[] : ['ask']}));
    } else if (await confirm(context, 'إزالة $name', role == 'sheikh' ? 'يعود حسابًا عاديًّا، ولا يرى الأسئلة بعدها.' : 'يعود حسابًا عاديًّا.', yes: 'إزالة', danger: true)) {
      await _do(a.call('POST', '/staff', {'id': p['id'], 'role': ''}), done: 'أُزيل');
    }
  }

  Future<void> _checkStore() async {
    setState(() => _store = 'يُفحص…');
    final t = DateTime.now();
    final r = await Account.I.call('GET', '~/status');
    if (!mounted) return;
    final ms = DateTime.now().difference(t).inMilliseconds;
    setState(() => _store = r.ok ? 'يعمل · ${r.data!['stored']} من ${r.data!['books']} كتابًا · ${(ms / 1000).toStringAsFixed(1)} ث' : 'لا يجيب');
  }

  String _n(String k) => _stats == null ? '…' : '${_stats![k] ?? 0}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Account.I, Store.I]),
        builder: (context, _) {
          final a = Account.I;
          final dev = a.isDev;
          final staff = _staff ?? const [];
          final sheikhs = staff.where((p) => p['role'] == 'sheikh').toList();
          final mods = staff.where((p) => p['role'] == 'mod').toList();
          final waiting = (_invites ?? const []).where((i) => i['used_by'] == null).toList();
          final used = (_invites ?? const []).where((i) => i['used_by'] != null).toList();
          final pending = _pending ?? const [];
          Widget waits(Map<String, dynamic> g) => GroupTile(
                icon: CupertinoIcons.envelope,
                title: '${g['email']}',
                subtitle: 'ينتظر أن يسجّل الدخول ببريده',
                trailing: IconButton(
                  icon: const Icon(CupertinoIcons.trash, size: 19, color: kRed),
                  tooltip: 'حذف',
                  onPressed: () async {
                    if (await confirm(context, 'حذف ${g['email']}', 'لا يأخذ هذه الصفة إن سجّل الدخول بعد الحذف.', yes: 'حذف', danger: true)) {
                      await _do(a.call('DELETE', '/grant?email=${Uri.encodeQueryComponent('${g['email']}')}'), done: 'حُذف');
                    }
                  },
                ),
              );
          Widget person(Map<String, dynamic> p) {
            final perms = [for (final x in (p['perms'] as List? ?? const [])) '$x'];
            final name = '${p['name']}'.isEmpty ? 'بلا اسم' : '${p['name']}';
            final can = p['role'] != 'dev' && (dev || p['role'] == 'mod');
            return InkWell(
              onTap: can ? () => _person(p) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(children: [
                  NameCircle(name, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(
                          [
                            if (p['email'] != null) '${p['email']}' else 'رقم ${p['id']}',
                            if (p['role'] == 'mod') perms.contains('ask') ? 'يجيب عن الأسئلة' : 'لا يجيب عن الأسئلة',
                            if (p['seen'] != null) 'آخر دخول ${whenOf((p['seen'] as num).toInt())}',
                          ].join(' · '),
                          style: TextStyle(fontSize: 12.5, height: 1.6, color: mutedOf(context))),
                    ]),
                  ),
                  if (can) Icon(CupertinoIcons.ellipsis, size: 18, color: mutedOf(context)),
                ]),
              ),
            );
          }

          return Scaffold(
            appBar: AppBar(title: Text(dev ? 'خانة المطوّر' : 'لوحة الشيخ'), actions: [TopAction(CupertinoIcons.refresh, tip: 'تحديث', onTap: _load), const SizedBox(width: 12)]),
            body: !a.isBoss
                ? const Nothing(CupertinoIcons.lock, 'هذه الصفحة للمطوّر والشيخ')
                : ListView(
                    padding: EdgeInsets.only(top: 4, bottom: barRoom(context) + 150),
                    children: [
                      if (_error != null && _stats == null) Padding(padding: const EdgeInsets.all(20), child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: mutedOf(context), fontWeight: FontWeight.w600))),
                      // the figures first, in green, as in the other apps
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(26),
                            gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF2E8B63), Color(0xFF1F6B5A)]),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Row(children: [
                              Icon(CupertinoIcons.chart_bar_alt_fill, color: Colors.white, size: 20),
                              SizedBox(width: 8),
                              Text('الإحصائيات', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                            ]),
                            const SizedBox(height: 12),
                            Row(children: [
                              _Fig(_n('seen'), 'دخلوا اليوم'),
                              _Fig(_n('today'), 'حسابات اليوم'),
                              _Fig(_n('week'), 'في 7 أيام'),
                              _Fig(_n('accounts'), 'كل الحسابات'),
                            ]),
                            const SizedBox(height: 10),
                            Row(children: [
                              _Fig(_n('open'), 'تنتظر الجواب'),
                              _Fig(_n('qToday'), 'أسئلة اليوم'),
                              _Fig(_n('answered'), 'أُجيبت'),
                              _Fig(_n('q'), 'كل الأسئلة'),
                            ]),
                            const SizedBox(height: 10),
                            Text('الحساب يُنشأ لمن يرسل سؤالًا أو يدخل بدعوة، فالأرقام لا تعدّ كل من يقرأ. ${Content.I.books.length} كتابًا في التطبيق.',
                                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.6, fontWeight: FontWeight.w500)),
                          ]),
                        ),
                      ),
                      GroupCard(title: 'اسأل الشيخ', children: [
                        GroupTile(
                          icon: CupertinoIcons.chat_bubble_text_fill,
                          title: 'استقبال الأسئلة',
                          subtitle: a.askOpen ? 'مفتوح: يظهر للجميع في الشريط السفلي' : 'مغلق: لا يظهر للقرّاء',
                          trailing: Switch.adaptive(value: a.askOpen, onChanged: (v) async {
                            final e = await a.setConfig({'ask': v});
                            if (context.mounted && e != null) toast(context, e, bad: true);
                          }),
                        ),
                        GroupTile(
                          icon: CupertinoIcons.lock_fill,
                          title: 'من يقرأ الأسئلة؟',
                          subtitle: sheikhs.isEmpty ? 'لم ينضم الشيخ بعد، فلا يقرؤها أحد' : 'الشيخ ومن يأذن له من المشرفين${dev ? '، ولا يقرؤها المطوّر' : ''}',
                        ),
                      ]),
                      if (dev)
                        GroupCard(title: 'الشيخ', children: [
                          for (final p in sheikhs) person(p),
                          for (final g in pending.where((g) => g['role'] == 'sheikh')) waits(g),
                          GroupTile(icon: CupertinoIcons.envelope_fill, title: 'إضافة الشيخ ببريده', subtitle: 'يسجّل الدخول ببريده فيصير حسابه حساب الشيخ', onTap: () => _addByMail('sheikh')),
                          GroupTile(icon: CupertinoIcons.link, title: 'رابط دعوة للشيخ', subtitle: 'لشخص واحد: يفتحه الشيخ فيصير حسابه حساب الشيخ', onTap: () => _invite('sheikh')),
                        ]),
                      GroupCard(title: 'المشرفون', children: [
                        for (final p in mods) person(p),
                        for (final g in pending.where((g) => g['role'] == 'mod')) waits(g),
                        GroupTile(icon: CupertinoIcons.envelope_fill, title: 'إضافة مشرف ببريده', subtitle: 'يسجّل الدخول ببريده فيصير مشرفًا', onTap: () => _addByMail('mod')),
                        GroupTile(icon: CupertinoIcons.link, title: 'رابط دعوة لمشرف', subtitle: 'لشخص واحد', onTap: () => _invite('mod')),
                        GroupTile(icon: CupertinoIcons.number, title: 'إضافة مشرف برقم حسابه', subtitle: 'الرقم يظهر له في «حسابي»', onTap: _addByNumber),
                      ]),
                      if (waiting.isNotEmpty || used.isNotEmpty)
                        GroupCard(title: 'الدعوات', children: [
                          for (final i in waiting)
                            GroupTile(
                              icon: CupertinoIcons.ticket_fill,
                              title: i['role'] == 'sheikh' ? 'دعوة الشيخ' : 'دعوة مشرف',
                              subtitle: 'لم تُستعمل · ${whenOf((i['created'] as num).toInt())}',
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(icon: const Icon(CupertinoIcons.share, size: 19), tooltip: 'إرسال', onPressed: () => _showInvite('${i['role']}', '$kApi/j/${i['code']}')),
                                IconButton(
                                  icon: const Icon(CupertinoIcons.trash, size: 19, color: kRed),
                                  tooltip: 'حذف',
                                  onPressed: () async {
                                    if (await confirm(context, 'حذف الدعوة', 'لا يعمل رابطها بعد الحذف.', yes: 'حذف', danger: true)) await _do(a.call('DELETE', '/invites/${i['code']}'), done: 'حُذفت');
                                  },
                                ),
                              ]),
                            ),
                          for (final i in used.take(10))
                            GroupTile(
                              icon: CupertinoIcons.checkmark_seal_fill,
                              title: i['role'] == 'sheikh' ? 'دعوة الشيخ' : 'دعوة مشرف',
                              subtitle: 'استعملها ${'${i['used_name'] ?? ''}'.isEmpty ? 'الحساب ${i['used_by']}' : i['used_name']} · ${whenOf((i['used_at'] as num).toInt())}',
                            ),
                        ]),
                      GroupCard(title: 'اللون الذي يبدأ به التطبيق عند الجميع', children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(a.defTone == null ? 'لم يُحدَّد: يبدأ بالبنّي' : 'المحدَّد: ${kTones[a.defTone!.clamp(0, kTones.length - 1)].$1}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                            const SizedBox(height: 12),
                            Wrap(spacing: 12, runSpacing: 12, children: [
                              for (var i = 0; i < kTones.length; i++)
                                GestureDetector(
                                  onTap: () async {
                                    HapticFeedback.selectionClick();
                                    final e = await a.setConfig({'tone': a.defTone == i ? null : i});
                                    if (context.mounted && e != null) toast(context, e, bad: true);
                                  },
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: isDark(context) ? [kTones[i].$3, kTones2[i].$2] : [kTones[i].$2, kTones2[i].$1]),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: a.defTone == i ? inkOf(context) : Colors.transparent, width: 2.2),
                                    ),
                                    child: a.defTone == i ? Icon(CupertinoIcons.checkmark_alt, size: 16, color: isDark(context) ? Colors.black : Colors.white) : null,
                                  ),
                                ),
                            ]),
                            const SizedBox(height: 10),
                            Text('من اختار لونًا لنفسه من «المزيد» يبقى له لونه.', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: mutedOf(context))),
                          ]),
                        ),
                      ]),
                      if (dev)
                        GroupCard(title: 'الخدمة', children: [
                          GroupTile(icon: CupertinoIcons.tray_full_fill, title: 'مخزن الكتب', subtitle: _store ?? 'اضغط للفحص', onTap: _checkStore),
                          GroupTile(icon: CupertinoIcons.person_crop_circle_badge_checkmark, title: 'حسابك', subtitle: '${a.email ?? 'رقم ${a.id}'} · المطوّر'),
                        ]),
                    ],
                  ),
          );
        },
      );
}

class _Fig extends StatelessWidget {
  final String n, label;
  const _Fig(this.n, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(n, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.2))),
          const SizedBox(height: 2),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600))),
        ]),
      );
}
