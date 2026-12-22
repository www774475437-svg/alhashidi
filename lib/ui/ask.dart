import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import 'kit.dart';
import 'parts.dart';

/// «اسأل الشيخ»: the place of the questions sent to the sheikh. Sending needs the accounts of the
/// app, which are not joined yet, so the page says so plainly and sends nothing.
class AskTab extends StatelessWidget {
  final ScrollController controller;
  const AskTab({super.key, required this.controller});
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    Widget step(IconData i, String t, String s) => GroupTile(icon: i, title: t, subtitle: s);
    return ListView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: EdgeInsets.only(top: top, bottom: barRoom(context) + 150),
      children: [
        const PageHead(title: 'اسأل الشيخ'),
        const SizedBox(height: 6),
        Sheet(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          child: Column(children: [
            const IconSquare(CupertinoIcons.chat_bubble_text_fill, color: Color(0xFF2E8B63), size: 62),
            const SizedBox(height: 14),
            const Text('أسئلتك تصل إلى الشيخ من هنا', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.5)),
            const SizedBox(height: 6),
            Text('تكتب سؤالك، فيصل إلى الشيخ، ويأتيك جوابه في هذه الصفحة.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.8, fontWeight: FontWeight.w500, color: mutedOf(context))),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: toneOf(context).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(CupertinoIcons.clock, size: 17, color: toneOf(context)),
                const SizedBox(width: 8),
                Flexible(child: Text('تُفتح الأسئلة قريبًا', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: toneOf(context)))),
              ]),
            ),
          ]),
        ),
        GroupCard(title: 'كيف تكون', children: [
          step(CupertinoIcons.pencil, 'تكتب سؤالك', 'سؤال واحد واضح في كل رسالة'),
          step(CupertinoIcons.paperplane_fill, 'يصل إلى الشيخ', 'لا يراه غير الشيخ ومن يأذن له'),
          step(CupertinoIcons.bell_fill, 'يأتيك الجواب', 'تجده هنا مع تنبيه حين يجيب الشيخ'),
        ]),
      ],
    );
  }
}
