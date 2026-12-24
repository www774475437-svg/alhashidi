import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../data/content.dart';
import 'kit.dart';
import 'parts.dart';

/// The words of the biography that tell who the sheikh is, each as it stands in the book, with its page.
const List<(String, IconData, String, int)> kBrief = [
  ('اسمه ومولده', CupertinoIcons.person_crop_square_fill,
      'هو أبو عبد الله فيصل بن عبده قائد الحاشدي، ولد في قرية (ريد) مديرية (ذي السفال) محافظة (إب) الجمهورية اليمنية، في الساعة الواحدة ظهر الجمعة، ثالث أيام التشريق عام (1389هـ).', 10),
  ('طلبه العلم', CupertinoIcons.book_fill,
      'بدأ دراسته في سن مبكرة على أيدي بعض المشايخ، فحفظ بعضًا من القرآن الكريم، وتعلّم شيئًا من العلوم التي كانت سائدة.', 10),
  ('رحلته إلى دماج', CupertinoIcons.map_fill,
      'فأخذ التجويد عن الشيخ أحمد بن عبد ربه البيضاني - رحمه الله -، ثم شدّ الرحال إلى قلعة العلم (بدماج)، وأخذ العلم واستفاد من شيخه الجليل الشيخ المحدّث العلامة الفاضل/ مقبل بن هادي الوادعي - رحمه الله تعالى -، كما استفاد من طلاب الشيخ كثيرًا من العلوم.', 11),
  ('ثناء الشيخ مقبل الوادعي عليه', CupertinoIcons.quote_bubble_fill,
      '«الأخ فيصل أعرفه محبًّا للسنة، وغيورًا عليها، ومبغضًا للبدعة والحزبية، قد فتح الله عليه ووهبه ذكاءً خارقًا».', 12),
  ('مكتبته', CupertinoIcons.square_stack_3d_up_fill,
      'وكانت أكثر استفادته من الكتب، فلديه مكتبة عامرة بنفائس الكتب القديمة والحديثة، جلّ وقته يقضيه فيها.', 12),
  ('همته', CupertinoIcons.flame_fill,
      'له همة عالية، كأنها جذوة نار، وعزيمة تفلّ الحديد، فهو ما بين طلب العلم ومراجعة وتدريس وتصنيف ونصائح للغادي والرائح، لا يكلّ ولا يملّ.', 20),
];

/// The biography as the first thing on the first page and at the head of the library: its own
/// cover, what it is, and the first words of it.
class TarjamaCard extends StatelessWidget {
  const TarjamaCard({super.key});
  @override
  Widget build(BuildContext context) {
    final t = Content.I.tarjama;
    final dark = isDark(context);
    final tone = toneOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Pulse(
        low: 0.98,
        child: Material(
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          color: dark ? const Color(0xFF1C1C1E) : Colors.white,
          child: InkWell(
            onTap: () => push(context, const TarjamaPage()),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [tone.withValues(alpha: dark ? 0.28 : 0.17), tone2Of(context).withValues(alpha: dark ? 0.1 : 0.05)]),
              ),
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const BookCover(null, asset: 'assets/covers/tarjama.webp', width: 108),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const ToneShade(child: Text('ترجمة الشيخ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
                      const SizedBox(height: 4),
                      const Text('أبو عبد الله فيصل بن عبده قائد الحاشدي', style: TextStyle(fontSize: 19.5, fontWeight: FontWeight.w800, height: 1.5)),
                      const SizedBox(height: 6),
                      Text('من كتاب «${t.title}» بقلم ${t.author}', style: TextStyle(fontSize: 13, height: 1.7, fontWeight: FontWeight.w500, color: mutedOf(context))),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                Text(kBrief[0].$3, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5, height: 1.9, color: inkOf(context))),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: SoftButton(label: 'اقرأ الترجمة', icon: CupertinoIcons.book, height: 48, onTap: () => openTarjama(context))),
                  const SizedBox(width: 10),
                  Expanded(child: SoftButton(label: 'موجزها', icon: CupertinoIcons.list_bullet, soft: true, height: 48, onTap: () => push(context, const TarjamaPage()))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The page of the biography: the book itself, a brief of it in its own words, and its contents.
class TarjamaPage extends StatelessWidget {
  const TarjamaPage({super.key});
  @override
  Widget build(BuildContext context) {
    final t = Content.I.tarjama;
    final tone = toneOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('ترجمة الشيخ')),
      body: ListView(
        padding: EdgeInsets.only(bottom: barRoom(context) + 150),
        children: [
          const SizedBox(height: 14),
          const Center(child: BookCover(null, asset: 'assets/covers/tarjama.webp', width: 168)),
          const SizedBox(height: 22),
          Center(child: Text(t.title, style: const TextStyle(fontFamily: 'Ruqaa', fontSize: 34, height: 1.4))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Text(t.sub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, height: 1.7, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 4),
          Center(child: Text('بقلم ${t.author}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: mutedOf(context)))),
          Center(child: Text('${t.pub} · ${pagesOf(t.pages)}', style: TextStyle(fontSize: 12.5, height: 1.9, fontWeight: FontWeight.w500, color: mutedOf(context)))),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SoftButton(label: 'اقرأ الكتاب', icon: CupertinoIcons.book, onTap: () => openTarjama(context)),
          ),
          const SectionHead('موجز الترجمة'),
          for (final b in kBrief)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Sheet(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                onTap: () => openTarjama(context, page: b.$4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    IconSquare(b.$2, color: rowTint(context, b.$2), size: 30),
                    const SizedBox(width: 10),
                    Expanded(child: Text(b.$1, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800))),
                    Text('ص ${b.$4}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: tone)),
                  ]),
                  const SizedBox(height: 10),
                  Text(b.$3, textAlign: TextAlign.justify, style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5, height: 1.95, color: inkOf(context))),
                ]),
              ),
            ),
          const SectionHead('محتويات الكتاب'),
          RowsCard(indent: 20, children: [
            for (final l in t.toc.where((l) => l.main))
              InkWell(
                onTap: () => openTarjama(context, page: l.page),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Row(children: [
                    Expanded(child: Text(l.title, style: const TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w600))),
                    Text('${l.page}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: mutedOf(context))),
                    const SizedBox(width: 8),
                    Icon(CupertinoIcons.chevron_left, size: 14, color: mutedOf(context).withValues(alpha: 0.6)),
                  ]),
                ),
              ),
          ]),
        ],
      ),
    );
  }
}
