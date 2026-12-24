import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../services/account.dart';
import '../services/mail.dart';
import 'kit.dart';
import 'parts.dart';

/// «الدخول بالبريد»: a new account or an old one, the message that confirms the e-mail, and leaving.
/// Whoever signs in with the developer's e-mail is the developer, and whoever was added by his e-mail
/// takes his place the moment he signs in.
class MailPage extends StatefulWidget {
  /// Said at the top when the page was opened from the version line.
  final bool forStaff;
  const MailPage({super.key, this.forStaff = false});
  @override
  State<MailPage> createState() => _MailPageState();
}

class _MailPageState extends State<MailPage> {
  final _mail = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false, _shown = false;

  @override
  void initState() {
    super.initState();
    // signed in before, and the e-mail may have been confirmed since
    if (Mail.I.signedIn && !Mail.I.linked) WidgetsBinding.instance.addPostFrameCallback((_) => _confirmed(quiet: true));
  }

  @override
  void dispose() {
    _mail.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() f, {String? done}) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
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

  bool _filled() {
    if (!_mail.text.contains('@') || _mail.text.trim().length < 6) {
      toast(context, 'اكتب بريدك الإلكتروني كاملًا.', bad: true);
      return false;
    }
    if (_pass.text.length < 6) {
      toast(context, 'كلمة المرور 6 أحرف على الأقل.', bad: true);
      return false;
    }
    return true;
  }

  Future<void> _in() async {
    if (!_filled()) return;
    await _run(() async {
      final e = await Mail.I.signIn(_mail.text, _pass.text);
      if (e != null) return e;
      _pass.clear();
      final (done, why) = await Mail.I.link();
      if (why != null) return why;
      if (!done) return Mail.I.sendConfirm();
      return null;
    });
    if (mounted && Mail.I.linked) {
      toast(context, 'دخلت بصفة: ${Account.I.roleName}');
      _back();
    }
  }

  /// Opened from the version line: once the developer or the sheikh is in, the way to his panel is open.
  void _back() {
    if (widget.forStaff && Account.I.isBoss && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  Future<void> _new() async {
    if (!_filled()) return;
    await _run(() async {
      final e = await Mail.I.signUp(_mail.text, _pass.text);
      if (e == null) _pass.clear();
      return e;
    });
  }

  Future<void> _forgot() async {
    if (!_mail.text.contains('@')) {
      toast(context, 'اكتب بريدك في الخانة أولًا، ثم اضغط هنا.', bad: true);
      return;
    }
    await _run(() => Mail.I.sendReset(_mail.text), done: 'إن كان لهذا البريد حساب فقد أُرسلت إليه رسالة لتغيير كلمة المرور.');
  }

  Future<void> _confirmed({bool quiet = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final (done, why) = await Mail.I.link();
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) {
      toast(context, 'تم. دخلت بصفة: ${Account.I.roleName}');
      _back();
    } else if (!quiet) {
      toast(context, why ?? 'لم يُفعَّل البريد بعد. افتح الرسالة واضغط الرابط الذي فيها، ثم عد واضغط هنا.', bad: true);
    }
  }

  Future<void> _out() async {
    if (!await confirm(context, 'تسجيل الخروج', 'يخرج هذا الجوال من الحساب، ويبقى الحساب وما فيه محفوظًا. تعود إليه متى سجّلت الدخول ببريدك.', yes: 'خروج')) return;
    await _run(Mail.I.signOut, done: 'خرجت من الحساب');
  }

  Widget _field(TextEditingController c, String hint, IconData icon, {bool secret = false}) => Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: c,
          obscureText: secret && !_shown,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: secret ? TextInputType.visiblePassword : TextInputType.emailAddress,
          textInputAction: secret ? TextInputAction.done : TextInputAction.next,
          autofillHints: secret ? const [AutofillHints.password] : const [AutofillHints.email],
          textAlign: TextAlign.left,
          style: const TextStyle(fontSize: 16.5),
          decoration: InputDecoration(
            hintText: hint,
            hintTextDirection: TextDirection.rtl,
            prefixIcon: Icon(icon, size: 19, color: mutedOf(context)),
            suffixIcon: secret ? IconButton(icon: Icon(_shown ? CupertinoIcons.eye_slash : CupertinoIcons.eye, size: 19, color: mutedOf(context)), tooltip: _shown ? 'إخفاء' : 'إظهار', onPressed: () => setState(() => _shown = !_shown)) : null,
            fillColor: isDark(context) ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFF5F5F8),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الدخول بالبريد')),
        body: ListenableBuilder(
          listenable: Listenable.merge([Mail.I, Account.I]),
          builder: (context, _) {
            final m = Mail.I, a = Account.I;
            final muted = TextStyle(fontSize: 13.5, height: 1.8, fontWeight: FontWeight.w500, color: mutedOf(context));
            return ListView(
              padding: EdgeInsets.only(top: 8, bottom: barRoom(context) + 150),
              children: [
                if (m.linked) ...[
                  Sheet(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(CupertinoIcons.checkmark_seal_fill, color: toneOf(context), size: 22),
                        const SizedBox(width: 10),
                        const Text('دخلت ببريدك', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      ]),
                      const SizedBox(height: 10),
                      Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerRight, child: Text(a.email ?? m.email ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)))),
                      const SizedBox(height: 4),
                      ToneShade(child: Text('صفتك: ${a.roleName} · رقم الحساب ${a.id}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800))),
                      const SizedBox(height: 10),
                      Text('حسابك محفوظ ببريدك: إن غيّرت جوالك فسجّل الدخول به فيعود كما هو.', style: muted),
                    ]),
                  ),
                  GroupCard(children: [GroupTile(icon: CupertinoIcons.square_arrow_left, title: 'تسجيل الخروج', subtitle: 'يبقى الحساب محفوظًا', onTap: _busy ? null : _out)]),
                ] else if (m.signedIn) ...[
                  Sheet(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Icon(CupertinoIcons.envelope_badge_fill, color: toneOf(context), size: 22),
                        const SizedBox(width: 10),
                        const Text('بقيت خطوة: فعّل بريدك', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      ]),
                      const SizedBox(height: 12),
                      Text('أرسلنا رسالة إلى:', style: muted),
                      Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerRight, child: Text(m.email ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)))),
                      const SizedBox(height: 8),
                      Text('1. افتح بريدك، وافتح الرسالة.\n2. اضغط الرابط الذي فيها.\n3. عد إلى هنا واضغط «فعّلت بريدي».\n\nإن لم تجدها فانظر في الرسائل غير المرغوب فيها.', style: muted.copyWith(fontSize: 14.5, color: inkOf(context).withValues(alpha: 0.86))),
                      const SizedBox(height: 16),
                      SoftButton(label: _busy ? 'يُتحقق…' : 'فعّلت بريدي', icon: CupertinoIcons.checkmark_alt, onTap: _busy ? null : _confirmed),
                      const SizedBox(height: 10),
                      SoftButton(label: 'أعد إرسال الرسالة', icon: CupertinoIcons.arrow_clockwise, soft: true, onTap: _busy ? null : () => _run(Mail.I.sendConfirm, done: 'أُرسلت الرسالة من جديد')),
                    ]),
                  ),
                  GroupCard(children: [GroupTile(icon: CupertinoIcons.square_arrow_left, title: 'الدخول ببريد آخر', onTap: _busy ? null : () => _run(Mail.I.signOut))]),
                ] else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
                    child: Text(
                        widget.forStaff
                            ? 'سجّل الدخول ببريدك. المطوّر والشيخ والمشرفون تُعرف صفتهم من بريدهم، فتفتح لهم لوحاتهم بعد الدخول.'
                            : 'الدخول اختياري: يحفظ حسابك وأسئلتك ببريدك، فإن غيّرت جوالك عاد كل شيء كما هو. والقراءة لا تحتاج دخولًا.',
                        style: muted),
                  ),
                  Sheet(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                    child: AutofillGroup(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _field(_mail, 'البريد الإلكتروني', CupertinoIcons.envelope),
                        const SizedBox(height: 10),
                        _field(_pass, 'كلمة المرور', CupertinoIcons.lock, secret: true),
                        const SizedBox(height: 16),
                        SoftButton(label: _busy ? 'لحظة…' : 'دخول', icon: CupertinoIcons.arrow_left_circle_fill, onTap: _busy ? null : _in),
                        const SizedBox(height: 10),
                        SoftButton(label: 'حساب جديد بهذا البريد', icon: CupertinoIcons.person_badge_plus, soft: true, onTap: _busy ? null : _new),
                        const SizedBox(height: 6),
                        Center(child: TextButton(onPressed: _busy ? null : _forgot, child: const Text('نسيت كلمة المرور'))),
                      ]),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                    child: Text('في الحساب الجديد تصلك رسالة إلى بريدك فيها رابط، تضغطه مرة واحدة ليُعرف أن البريد بريدك.', style: muted),
                  ),
                ],
              ],
            );
          },
        ),
      );
}
