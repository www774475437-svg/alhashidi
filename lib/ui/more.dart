import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/content.dart';
import '../services/account.dart';
import '../services/live.dart';
import '../services/push.dart';
import '../services/store.dart';
import 'ask.dart';
import 'kit.dart';
import 'news.dart';
import 'shelf_edit.dart';
import 'parts.dart';
import 'posts.dart';
import 'staff.dart';
import 'tarjama_page.dart';

const kBuild = String.fromEnvironment('BUILD', defaultValue: '1');
const kVersion = '1.5.1';
const kAppStore = 'https://apps.apple.com/app/id6851147810';
const kPlay = 'https://play.google.com/store/apps/details?id=com.abualathari.alhashidi';
const kTelegram = 'https://t.me/alhsaar4';

class MoreTab extends StatefulWidget {
  final ScrollController controller;
  const MoreTab({super.key, required this.controller});
  @override
  State<MoreTab> createState() => _MoreTabState();
}

class _MoreTabState extends State<MoreTab> {
  int _taps = 0;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  /// Fifteen touches on the version open the room of the developer, of the sheikh, or of a supervisor. Who he is
  /// is known by his e-mail or by his invitation, so the touches alone open nothing for anyone else.
  Future<void> _versionTap() async {
    final now = DateTime.now();
    if (now.difference(_last).inSeconds > 3) _taps = 0;
    _last = now;
    if (++_taps < 15) return;
    _taps = 0;
    HapticFeedback.mediumImpact();
    if (!Account.I.isStaff) {
      await push(context, const StaffDoor());
      if (!mounted || !Account.I.isStaff) return;
    }
    push(context, const StaffPanel());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Store.I, Content.I, Account.I, Live.I, Push.I]),
        builder: (context, _) {
          final controller = widget.controller;
          final acct = Account.I;
          final s = Store.I;
          final lib = Content.I;
          final top = MediaQuery.of(context).padding.top;
          return ListView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
            children: [
              const PageHead(title: 'المزيد'),
              const SizedBox(height: 4),
              _MyCard(onTap: () => push(context, const AccountPage())),
              if (acct.isStaff)
                GroupCard(children: [
                  GroupTile(
                      icon: CupertinoIcons.slider_horizontal_3,
                      title: roomName(),
                      subtitle: acct.isBoss ? 'أضف كتابًا أو درّة، والأسئلة، والمشرفون' : 'ما أذن لك الشيخ فيه',
                      onTap: () => push(context, const StaffPanel())),
                ]),
              GroupCard(title: 'المظهر', children: [
                _Look(items: const [
                  (0, CupertinoIcons.circle_lefthalf_fill, 'حسب الجهاز'),
                  (1, CupertinoIcons.sun_max_fill, 'فاتح'),
                  (2, CupertinoIcons.moon_fill, 'ليلي'),
                  (3, CupertinoIcons.clock_fill, 'في الليل فقط'),
                ], value: s.themeMode, onChanged: s.setTheme),
                GroupTile(icon: CupertinoIcons.paintbrush_fill, title: 'الألوان والخط', subtitle: '${kTones[uiTone].$1} · حجم القراءة ${s.fontSize.round()}', onTap: () => push(context, const LookPage())),
              ]),
              GroupCard(title: 'الإشعارات والتخزين', children: [
                if (Push.I.supported) GroupTile(icon: CupertinoIcons.bell_fill, title: 'الإشعارات', subtitle: 'الكتب الجديدة، والدرر، وجواب الشيخ', onTap: () => push(context, const NotesPage())),
                GroupTile(icon: CupertinoIcons.tray_full_fill, title: 'الجديد', subtitle: 'ما نشره الشيخ في التطبيق', onTap: () => push(context, const NewsPage())),
                if (!kIsWeb) GroupTile(icon: CupertinoIcons.cloud_download_fill, title: 'ما نزّلته', subtitle: 'الكتب على جوالك، وتنزيل الكل', onTap: () => push(context, const StoragePage())),
              ]),
              GroupCard(title: 'الشيخ', children: [
                GroupTile(icon: CupertinoIcons.book_fill, title: 'ترجمة الشيخ', subtitle: 'من كتاب «${lib.tarjama.title}»', onTap: () => push(context, const TarjamaPage())),
                GroupTile(icon: CupertinoIcons.quote_bubble_fill, title: 'درر الشيخ ومنتقياته', subtitle: '${lib.pearls.length} درّة وفائدة', onTap: () => push(context, const PostsPage(first: 0))),
                GroupTile(icon: CupertinoIcons.doc_text_fill, title: 'المقالات', subtitle: '${lib.articles.length} مقالًا', onTap: () => push(context, const PostsPage(first: 2))),
                GroupTile(icon: CupertinoIcons.paperplane_fill, title: 'قناة الشيخ في تيليجرام', onTap: () => openLink(context, 'https://t.me/nnnnaan')),
                GroupTile(icon: CupertinoIcons.chat_bubble_2_fill, title: 'أجوبة الشيخ', subtitle: 'ما نشره من أجوبته', onTap: () => push(context, const FatwasPage())),
              ]),
              GroupCard(title: 'التطبيق', children: [
                if (!kIsWeb) GroupTile(icon: CupertinoIcons.heart_fill, title: 'قيّم التطبيق', subtitle: 'تقييمك يعين غيرك على الوصول إليه', onTap: () => openLink(context, defaultTargetPlatform == TargetPlatform.iOS ? '$kAppStore?action=write-review' : kPlay)),
                Builder(
                  builder: (at) => GroupTile(
                    icon: CupertinoIcons.share,
                    title: 'أرسل التطبيق لصديق',
                    subtitle: 'الدال على الخير كفاعله',
                    onTap: () => shareIt(at, 'تطبيق «$kAppName»: كتب الشيخ وترجمته ودرره في مكان واحد.\n\n${Live.I.site}'),
                  ),
                ),
                GroupTile(icon: CupertinoIcons.qrcode, title: 'رمز التطبيق', subtitle: 'يصوّره صاحبك فيفتح التطبيق', onTap: () => push(context, const QrPage())),
                GroupTile(icon: CupertinoIcons.paperplane_fill, title: 'تواصل مع المطوّر', subtitle: 'اقتراح، أو بلاغ عن خطأ', onTap: () => openLink(context, kTelegram)),
                GroupTile(icon: CupertinoIcons.square_list_fill, title: 'المصادر', onTap: () => push(context, const _Doc('المصادر', kSources))),
                GroupTile(icon: CupertinoIcons.lock_fill, title: 'سياسة الخصوصية', onTap: () => push(context, const _Doc('سياسة الخصوصية', kPrivacy))),
              ]),
              const SizedBox(height: 18),
              Center(child: Text('المطوّر', style: TextStyle(fontSize: 12.5, color: mutedOf(context)))),
              Center(child: Text('أبو عبد الرحمن الأثري', style: TextStyle(fontFamily: 'Ruqaa', fontSize: 22, color: inkOf(context), height: 1.7))),
              Center(child: Text('عفا الله عنه', style: TextStyle(fontFamily: 'Amiri', fontSize: 17, height: 1.6, color: mutedOf(context)))),
              const SizedBox(height: 4),
              Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _versionTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Text('$kAppName $kVersion ($kBuild) · ${booksOf(lib.books.length)}', style: TextStyle(fontSize: 12.5, color: mutedOf(context))),
                  ),
                ),
              ),
            ],
          );
        },
      );
}

/// His account at the head of the page.
class _MyCard extends StatelessWidget {
  final VoidCallback onTap;
  const _MyCard({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final a = Account.I;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Sheet(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(children: [
          if (a.name.isEmpty) const IconSquare(Icons.key_rounded, color: Color(0xFF8A5E24), size: 50) else NameCircle(a.name, size: 50),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name.isEmpty ? 'حسابي' : a.name, style: const TextStyle(fontSize: 18, height: 1.4, fontWeight: FontWeight.w800)),
              Text(a.email ?? (a.has ? 'رقم ${a.id}${a.isStaff ? ' · ${a.roleName}' : ''}' : 'القراءة لا تحتاج حسابًا'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.5, color: mutedOf(context))),
            ]),
          ),
          Icon(CupertinoIcons.chevron_left, size: 18, color: mutedOf(context)),
        ]),
      ),
    );
  }
}

/// A choice among four, each with its mark over its name, sliding like the phone's own.
class _Look extends StatelessWidget {
  final List<(int, IconData, String)> items;
  final int value;
  final ValueChanged<int> onChanged;
  const _Look({required this.items, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Container(
      margin: const EdgeInsets.all(14),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: dark ? Colors.white.withValues(alpha: .10) : const Color(0x1F767680), borderRadius: BorderRadius.circular(24)),
      child: Row(children: [
        for (final it in items)
          Expanded(
            child: Semantics(
              button: true,
              selected: it.$1 == value,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(it.$1);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
                  decoration: BoxDecoration(
                    color: it.$1 == value ? (dark ? const Color(0xFF636366) : Colors.white) : Colors.transparent,
                    borderRadius: BorderRadius.circular(21),
                    boxShadow: it.$1 == value && !dark ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 2))] : null,
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(it.$2, size: 22, color: it.$1 == value ? toneOf(context) : mutedOf(context)),
                    const SizedBox(height: 4),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(it.$3, maxLines: 1, style: TextStyle(fontSize: 12.8, height: 1.3, fontWeight: FontWeight.w700, color: it.$1 == value ? toneOf(context) : mutedOf(context)))),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// «الألوان والخط».
class LookPage extends StatelessWidget {
  const LookPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الألوان والخط')),
        body: ListenableBuilder(
          listenable: Store.I,
          builder: (context, _) {
            final s = Store.I;
            return ListView(padding: EdgeInsets.only(top: 4, bottom: barRoom(context) + 150), children: [
              GroupCard(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Expanded(child: Text('لون التطبيق', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16.5))),
                      Text(kTones[uiTone].$1, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context))),
                    ]),
                    const SizedBox(height: 12),
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      for (var i = 0; i < kTones.length; i++)
                        Tooltip(
                          message: kTones[i].$1,
                          child: Pulse(
                            low: 0.86,
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                uiTone = i;
                                s.setTone(i);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                      begin: Alignment.topRight,
                                      end: Alignment.bottomLeft,
                                      colors: isDark(context) ? [kTones[i].$3, kTones2[i].$2] : [kTones[i].$2, kTones2[i].$1]),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: uiTone == i ? inkOf(context) : Colors.transparent, width: 2.2),
                                ),
                                child: uiTone == i ? Icon(CupertinoIcons.checkmark_alt, size: 16, color: isDark(context) ? Colors.black : Colors.white) : null,
                              ),
                            ),
                          ),
                        ),
                    ]),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 12),
                  child: Row(children: [
                    const Expanded(child: Text('حجم خط القراءة', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16.5))),
                    GlassCircle(CupertinoIcons.minus, size: 38, tip: 'تصغير', onTap: () => s.setFont(s.fontSize - 2)),
                    SizedBox(width: 44, child: Center(child: Text('${s.fontSize.round()}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)))),
                    GlassCircle(CupertinoIcons.plus, size: 38, tip: 'تكبير', onTap: () => s.setFont(s.fontSize + 2)),
                  ]),
                ),
              ]),
              const SizedBox(height: 8),
              Sheet(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('هكذا يظهر النص', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: mutedOf(context))),
                  const SizedBox(height: 6),
                  Text(kBrief[1].$3, textAlign: TextAlign.justify, style: TextStyle(fontFamily: 'Amiri', fontSize: s.fontSize, height: 2.0, color: inkOf(context))),
                ]),
              ),
            ]);
          },
        ),
      );
}

/// «الإشعارات»: what the app may call the reader for.
class NotesPage extends StatelessWidget {
  const NotesPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الإشعارات')),
        body: ListenableBuilder(
          listenable: Listenable.merge([Store.I, Push.I]),
          builder: (context, _) {
            final s = Store.I, on = Push.I.allowed;
            return ListView(padding: EdgeInsets.only(top: 4, bottom: barRoom(context) + 150), children: [
              if (!on)
                Sheet(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('الإشعارات متوقفة على هذا الجوال.', style: TextStyle(fontSize: 14.5, height: 1.7, fontWeight: FontWeight.w600, color: inkOf(context))),
                    const SizedBox(height: 12),
                    SoftButton(
                      label: 'فعّل الإشعارات',
                      icon: CupertinoIcons.bell_fill,
                      height: 48,
                      onTap: () async {
                        final ok = await Push.I.ask();
                        if (context.mounted && !ok) toast(context, 'فعّلها من إعدادات الجوال، ثم الإشعارات، ثم هذا التطبيق.', bad: true);
                      },
                    ),
                  ]),
                ),
              GroupCard(title: 'من الشيخ', children: [
                GroupTile(icon: CupertinoIcons.book_fill, title: 'الكتب', subtitle: 'كتاب جديد، أو نسخة منقّحة، أو تنبيه من الشيخ', trailing: Switch.adaptive(value: on && s.noteBooks, onChanged: on ? (v) => s.setNotes(books: v) : null)),
                GroupTile(icon: CupertinoIcons.quote_bubble_fill, title: 'الدرر', subtitle: 'حين ينشر الشيخ درّة', trailing: Switch.adaptive(value: on && s.noteDurar, onChanged: on ? (v) => s.setNotes(durar: v) : null)),
              ]),
              GroupCard(title: 'اسأل الشيخ', children: [
                GroupTile(icon: CupertinoIcons.chat_bubble_text_fill, title: Account.I.canAnswer ? 'الأسئلة الجديدة' : 'جواب سؤالك', subtitle: on ? 'يصلك دائمًا' : 'يصلك إذا فعّلت الإشعارات'),
              ]),
            ]);
          },
        ),
      );
}

/// «رمز التطبيق»: another phone's camera opens the app's page from it.
class QrPage extends StatelessWidget {
  const QrPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('رمز التطبيق')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
              child: QrImageView(data: Live.I.site, size: 230, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF3A2413)), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF3A2413))),
            ),
            const SizedBox(height: 18),
            const Text(kAppName, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 26)),
            const SizedBox(height: 4),
            Text('وجّه إليه كاميرا الجوال الآخر', style: TextStyle(fontSize: 14, color: mutedOf(context))),
            const SizedBox(height: 90),
          ]),
        ),
      );
}

const kSources = [
  ('ترجمة الشيخ', 'من كتاب «فيض المشاعر مع ترجمة موجزة لتلميذي البار أبي عبد الله فيصل بن عبده قائد الحاشدي» بقلم أبي محمد عبد الكريم بن محمد العماد، دار القمة ودار الإيمان بالإسكندرية، 2015. صفحاته معروضة كما طُبعت، ونصه مكتوب عنها صفحة بصفحة.'),
  ('الكتب', 'كتب الشيخ المنشورة، بأغلفتها المطبوعة كما هي. الكتاب الذي لم يتيسر غلافه المطبوع يظهر بغلاف مرسوم بلون قسمه.'),
  ('الدرر والمقالات', 'مما نُشر في القناة الرسمية للشيخ، بنصّه كما نُشر، ومن كتبه بأرقام صفحاتها. ما كان بتوقيع الشيخ فهو «من درر الشيخ»، وما نقله عن غيره من أهل العلم فهو «من منتقياته».'),
];

const kPrivacy = [
  ('القراءة بلا حساب', 'تصفح الكتب والترجمة والدرر والمقالات لا يحتاج حسابًا، ولا يُجمع فيه شيء عنك.'),
  ('ما الذي يُحفظ في جوالك؟', 'محفوظاتك وعلاماتك وموضع توقفك في القراءة واختيارك للمظهر، وكلها تبقى في جوالك ولا تُرسل إلى أي مكان.'),
  ('«اسأل الشيخ»', 'إذا أرسلت سؤالًا يُنشأ لك حساب: رقم حساب، ومفتاح يبقى في جوالك، والاسم الذي تكتبه إن كتبت اسمًا. يُحفظ نص سؤالك وجوابه في خادم التطبيق، ولا يقرؤه إلا الشيخ ومن يأذن له من مشرفيه.'),
  ('الدخول بالبريد (اختياري)', 'إن سجّلت الدخول ببريدك حُفظ بريدك مع حسابك، ليعود حسابك كما هو إذا غيّرت جوالك. الدخول يتم عبر خدمة Firebase من Google، وكلمة المرور تُحفظ عندها مشفّرة ولا تصل إلى خادم التطبيق. لا نرسل إلى بريدك إلا رسالة التفعيل ورسالة تغيير كلمة المرور إذا طلبتها.'),
  ('الإعجاب والاقتباس والإشعارات', 'حين تضغط الإعجاب على كتاب يُنشأ لك رقم حساب بلا اسم ولا بريد، ليُحسب لك إعجاب واحد؛ ويرى الناس العدد ولا يرون من أعجبه. اقتباساتك تبقى في جوالك وحده. الإشعارات اختيارية، وتصل عبر خدمة Firebase من Google برمز لجوالك يُستعمل للتوصيل فقط، وتوقفها متى شئت.'),
  ('إذا نشر الشيخ جوابًا', 'قد ينشر الشيخ سؤالًا وجوابه لينتفع به الناس، بلا اسمك ولا رقمك ولا بريدك.'),
  ('حذف حسابك', 'من «المزيد» ثم «حسابي» ثم «حذف الحساب»: يُحذف حسابك وبريدك وإعجاباتك وأسئلتك وأجوبتها نهائيًا.'),
  ('ما لا نفعله', 'لا إعلانات، ولا تتبّع، ولا بيع للمعلومات، ولا مشاركة لها مع أحد.'),
  ('الشبكة', 'تُستعمل الشبكة لإحضار الكتاب الذي تفتحه إلى جوالك، ثم يُقرأ بلا شبكة، ولإرسال الأسئلة واستقبال أجوبتها.'),
  ('التواصل', 'لأي سؤال عن الخصوصية تواصل مع المطوّر من صفحة «المزيد».'),
];

class _Doc extends StatelessWidget {
  final String title;
  final List<(String, String)> parts;
  const _Doc(this.title, this.parts);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
          padding: EdgeInsets.only(top: 8, bottom: barRoom(context) + 150),
          children: [
            for (final p in parts)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Sheet(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.$1, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5)),
                    const SizedBox(height: 6),
                    Text(p.$2, style: TextStyle(fontSize: 15, height: 1.9, fontWeight: FontWeight.w500, color: inkOf(context).withValues(alpha: 0.86))),
                  ]),
                ),
              ),
          ],
        ),
      );
}
