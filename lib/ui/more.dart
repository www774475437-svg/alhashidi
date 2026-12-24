import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/content.dart';
import '../services/account.dart';
import '../services/mail.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';
import 'posts.dart';
import 'mail.dart';
import 'staff.dart';
import 'tarjama_page.dart';

const kBuild = String.fromEnvironment('BUILD', defaultValue: '1');
const kVersion = '1.4';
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

  /// Fifteen touches on the version open «خانة المطوّر», for the developer's account alone.
  Future<void> _versionTap() async {
    final now = DateTime.now();
    if (now.difference(_last).inSeconds > 3) _taps = 0;
    _last = now;
    if (++_taps < 15) return;
    _taps = 0;
    HapticFeedback.mediumImpact();
    if (!Account.I.isDev) {
      // the developer is known by his e-mail: he signs in, and the panel opens
      if (Mail.I.linked) {
        toast(context, 'هذه الخانة لحساب المطوّر فقط.', bad: true);
        return;
      }
      await push(context, const MailPage(forStaff: true));
      if (!mounted || !Account.I.isDev) return;
    }
    push(context, const StaffPanel());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Store.I, Content.I, Account.I]),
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
              GroupCard(children: [
                GroupTile(icon: CupertinoIcons.person_crop_square_fill, title: 'ترجمة الشيخ', subtitle: 'من كتاب «${lib.tarjama.title}»', onTap: () => push(context, const TarjamaPage())),
                GroupTile(icon: CupertinoIcons.quote_bubble_fill, title: 'درر الشيخ ومنتقياته', subtitle: '${lib.pearls.length} درّة وفائدة', onTap: () => push(context, const PostsPage(first: 0))),
                GroupTile(icon: CupertinoIcons.doc_text_fill, title: 'المقالات', subtitle: '${lib.articles.length} مقالًا', onTap: () => push(context, const PostsPage(first: 2))),
              ]),
              GroupCard(title: 'الحساب', children: [
                GroupTile(
                  icon: CupertinoIcons.person_crop_circle_fill,
                  title: 'حسابي',
                  subtitle: acct.has ? '${acct.name.isEmpty ? 'بلا اسم' : acct.name} · رقم ${acct.id}${acct.isStaff ? ' · ${acct.roleName}' : ''}' : 'رقم حسابك، واسمك، ورمز الدعوة',
                  onTap: () => push(context, const AccountPage()),
                ),
                if (acct.isSheikh) GroupTile(icon: CupertinoIcons.slider_horizontal_3, title: 'لوحة الشيخ', subtitle: 'المشرفون، والدعوات، واستقبال الأسئلة', onTap: () => push(context, const StaffPanel())),
              ]),
              GroupCard(title: 'المظهر', children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: LensTabs(items: const ['حسب الجهاز', 'فاتح', 'ليلي'], selected: s.themeMode, onChanged: s.setTheme),
                ),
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
              GroupCard(title: 'التطبيق', children: [
                GroupTile(
                  icon: CupertinoIcons.share,
                  title: 'شارك التطبيق',
                  subtitle: 'الدال على الخير كفاعله',
                  onTap: () => Share.share('تطبيق «$kAppName»: كتب الشيخ وترجمته ودرره ومقالاته في مكان واحد.'),
                ),
                GroupTile(icon: CupertinoIcons.paperplane_fill, title: 'تواصل مع المطوّر', subtitle: 'اقتراح، أو بلاغ عن خطأ', onTap: () => openLink(context, kTelegram)),
                GroupTile(icon: CupertinoIcons.book_fill, title: 'المصادر', onTap: () => push(context, const _Doc('المصادر', kSources))),
                GroupTile(icon: CupertinoIcons.hand_raised_fill, title: 'سياسة الخصوصية', onTap: () => push(context, const _Doc('سياسة الخصوصية', kPrivacy))),
              ]),
              const SizedBox(height: 18),
              Center(child: Text('المطوّر', style: TextStyle(fontSize: 12.5, color: mutedOf(context)))),
              Center(child: Text('أبو عبد الرحمن الأثري', style: TextStyle(fontFamily: 'Ruqaa', fontSize: 22, color: inkOf(context), height: 1.7))),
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

const kSources = [
  ('ترجمة الشيخ', 'من كتاب «فيض المشاعر مع ترجمة موجزة لتلميذي البار أبي عبد الله فيصل بن عبده قائد الحاشدي» بقلم أبي محمد عبد الكريم بن محمد العماد، دار القمة ودار الإيمان بالإسكندرية، 2015. صفحاته معروضة كما طُبعت، ونصه مكتوب عنها صفحة بصفحة.'),
  ('الكتب', 'كتب الشيخ المنشورة، بأغلفتها المطبوعة كما هي. الكتاب الذي لم يتيسر غلافه المطبوع يظهر بغلاف مرسوم بلون قسمه.'),
  ('الدرر والمقالات', 'مما نُشر في القناة الرسمية للشيخ، بنصّه كما نُشر. ما كان بتوقيع الشيخ فهو «من درر الشيخ»، وما نقله عن غيره من أهل العلم فهو «من منتقياته».'),
];

const kPrivacy = [
  ('القراءة بلا حساب', 'تصفح الكتب والترجمة والدرر والمقالات لا يحتاج حسابًا، ولا يُجمع فيه شيء عنك.'),
  ('ما الذي يُحفظ في جوالك؟', 'محفوظاتك وعلاماتك وموضع توقفك في القراءة واختيارك للمظهر، وكلها تبقى في جوالك ولا تُرسل إلى أي مكان.'),
  ('«اسأل الشيخ»', 'إذا أرسلت سؤالًا يُنشأ لك حساب: رقم حساب، ومفتاح يبقى في جوالك، والاسم الذي تكتبه إن كتبت اسمًا. يُحفظ نص سؤالك وجوابه في خادم التطبيق، ولا يقرؤه إلا الشيخ ومن يأذن له من مشرفيه.'),
  ('الدخول بالبريد (اختياري)', 'إن سجّلت الدخول ببريدك حُفظ بريدك مع حسابك، ليعود حسابك كما هو إذا غيّرت جوالك. الدخول يتم عبر خدمة Firebase من Google، وكلمة المرور تُحفظ عندها مشفّرة ولا تصل إلى خادم التطبيق. لا نرسل إلى بريدك إلا رسالة التفعيل ورسالة تغيير كلمة المرور إذا طلبتها.'),
  ('حذف حسابك', 'من «المزيد» ثم «حسابي» ثم «حذف الحساب»: يُحذف حسابك وبريدك وأسئلتك وأجوبتها نهائيًا.'),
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
