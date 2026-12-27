import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../services/account.dart';
import '../services/live.dart';
import '../services/push.dart';
import '../services/store.dart';
import 'kit.dart';
import 'parts.dart';

/// The bell on the first page, with the count of what is new since he last looked.
class NewsBell extends StatelessWidget {
  const NewsBell({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Live.I, Store.I]),
        builder: (context, _) {
          final n = Live.I.unseen;
          return Stack(clipBehavior: Clip.none, children: [
            GlassCircle(CupertinoIcons.bell, size: 44, tip: n > 0 ? 'الجديد، $n لم تره' : 'الجديد', onTap: () => push(context, const NewsPage())),
            if (n > 0)
              Positioned(
                top: -2,
                left: -2,
                child: IgnorePointer(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 19),
                    height: 19,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(color: kRed, borderRadius: BorderRadius.circular(10)),
                    child: Text(n > 9 ? '9+' : '$n', textScaler: TextScaler.noScaling, style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.2, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
          ]);
        },
      );
}

/// «الجديد»: the books, the printings and the durar the sheikh published, newest first.
class NewsPage extends StatefulWidget {
  const NewsPage({super.key});
  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  late final int _was = Store.I.seenNews;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Live.I.refresh();
      if (Live.I.news.isNotEmpty) Store.I.sawNews(Live.I.news.first.id);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الجديد')),
        body: ListenableBuilder(
          listenable: Listenable.merge([Live.I, Push.I]),
          builder: (context, _) {
            final l = Live.I.news;
            return ListView(padding: EdgeInsets.only(top: 8, bottom: barRoom(context) + 150), children: [
              if (Push.I.supported && !Push.I.allowed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Sheet(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Text('أتريد أن يصلك الجديد؟', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text('إشعار حين ينشر الشيخ كتابًا أو درّة، وحين يأتي جواب سؤالك.', style: TextStyle(fontSize: 14, height: 1.7, color: mutedOf(context))),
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
                ),
              if (l.isEmpty)
                const Padding(padding: EdgeInsets.only(top: 60), child: Nothing(CupertinoIcons.bell, 'ما ينشره الشيخ من كتب ودرر تجده هنا'))
              else
                RowsCard(indent: 62, children: [
                  for (final n in l)
                    InkWell(
                      onTap: n.ref.isEmpty
                          ? null
                          : () async {
                              final ok = await openRef(context, n.ref);
                              if (!ok && context.mounted) toast(context, 'لم يعد موجودًا في التطبيق.', bad: true);
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          IconSquare(
                              switch (n.kind) {
                                'book' => CupertinoIcons.book_fill,
                                'edition' => CupertinoIcons.checkmark_seal_fill,
                                'durra' => CupertinoIcons.quote_bubble_fill,
                                _ => CupertinoIcons.bell_fill,
                              },
                              size: 32,
                              color: switch (n.kind) { 'book' => const Color(0xFF2E8B63), 'edition' => const Color(0xFF2C5E8C), 'durra' => const Color(0xFF8A5E24), _ => const Color(0xFF8C2F39) }),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(n.title, style: TextStyle(fontSize: 16, height: 1.5, fontWeight: n.id > _was ? FontWeight.w800 : FontWeight.w600)),
                              if (n.text.isNotEmpty) Text(n.text, style: TextStyle(fontSize: 14, height: 1.7, color: inkOf(context).withValues(alpha: 0.8))),
                              Text(whenOf(n.at), style: TextStyle(fontSize: 12.5, height: 1.7, fontWeight: FontWeight.w600, color: mutedOf(context))),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                ]),
            ]);
          },
        ),
      );
}
