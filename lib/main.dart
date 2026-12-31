import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/content.dart';
import 'services/account.dart';
import 'services/live.dart';
import 'services/mail.dart';
import 'services/push.dart';
import 'services/shelf.dart';
import 'services/store.dart';
import 'ui/ask.dart';
import 'ui/book_page.dart';
import 'ui/home.dart';
import 'ui/kit.dart';
import 'ui/news.dart';
import 'ui/quote.dart';
import 'ui/shelf_edit.dart';
import 'ui/library_tab.dart';
import 'ui/more.dart';
import 'ui/nav.dart';
import 'ui/parts.dart';
import 'ui/posts.dart';
import 'ui/reader.dart';
import 'ui/saved.dart';
import 'ui/search.dart';
import 'ui/mail.dart';
import 'ui/staff.dart';
import 'ui/tarjama_page.dart';

/// On the website a page can be opened straight from its address (?tab=1&open=reader&mode=1&p=10),
/// which is how its pages are pictured and checked.
final Map<String, String> _ask = kIsWeb ? Uri.base.queryParameters : const {};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.I.load();
  await Mail.I.load();
  await Account.I.load();
  _look();
  await Content.I.load();
  await Shelf.I.load();
  await Live.I.load();
  runApp(const HashidiApp());
}

/// The colour is the reader's own choice; until he chooses, the one the sheikh set for everyone, or the brown.
void _look() {
  uiTone = (Store.I.toneSet ? Store.I.tone : (Account.I.defTone ?? Store.I.tone)).clamp(0, kTones.length - 1);
  uiAsk = Account.I.askShown;
}

class HashidiApp extends StatelessWidget {
  const HashidiApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Store.I, Account.I]),
        builder: (context, _) {
          _look();
          final h = DateTime.now().hour;
          // «في الليل فقط»: dark from six in the evening until five in the morning
          final m = _ask['theme'] == 'dark' ? 2 : (Store.I.themeMode == 3 ? (h >= 18 || h < 5 ? 2 : 1) : Store.I.themeMode);
          return MaterialApp(
            title: kAppName,
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: buildTheme(false),
            darkTheme: buildTheme(true),
            themeMode: m == 1 ? ThemeMode.light : (m == 2 ? ThemeMode.dark : ThemeMode.system),
            builder: (context, child) {
              // a wide screen keeps a phone's comfortable width in the middle
              final mq = MediaQuery.of(context);
              const maxW = 720.0;
              if (child == null || mq.size.width <= maxW) return child ?? const SizedBox.shrink();
              return ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: Center(
                  child: SizedBox(
                    width: maxW,
                    child: MediaQuery(data: mq.copyWith(size: Size(maxW, mq.size.height)), child: ClipRect(child: child)),
                  ),
                ),
              );
            },
            home: const Shell(),
          );
        },
      );
}

/// The frame of the app: the pages in the middle, and under them the main bar, which stays in
/// place on every page.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  final _nav = GlobalKey<NavigatorState>();
  final _tabs = GlobalKey<_TabsState>();
  int _i = (int.tryParse(_ask['tab'] ?? '') ?? 0).clamp(0, 4);
  bool _small = false;
  bool _bar = true;

  StreamSubscription<Uri>? _links;
  Timer? _ear; // while the app is open before him, the sheikh sees a new question by itself

  /// Opens what a link or a notice speaks of, once the pages are there to open it.
  Future<void> _openRef(String ref) async {
    for (var i = 0; i < 40 && (!Content.I.ready || _nav.currentState == null); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    if (!mounted) return;
    if (ref == 'ask') {
      if (NavBar.shown.contains(2)) _show(2);
      unawaited(Account.I.refresh());
      return;
    }
    final c = _nav.currentState?.overlay?.context;
    if (c == null || !c.mounted) return;
    if (!await openRef(c, ref) && c.mounted) unawaited(push(c, const NewsPage()));
  }

  void _openLink(Uri u) {
    // https://…/k/b05/12 and alhashidi://k/b05/12 say the same
    final ref = [if (!u.scheme.startsWith('http')) u.host, ...u.pathSegments].where((x) => x.isNotEmpty).join('/');
    if (ref.startsWith('k/') || ref.startsWith('d/')) _openRef(ref);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) _ear?.cancel();
    if (s != AppLifecycleState.resumed) return;
    _listen();
    Live.I.refresh();
    Account.I.refresh();
    if (Store.I.themeMode == 3) setState(() {});
  }

  void _listen() {
    _ear?.cancel();
    _ear = Timer.periodic(const Duration(seconds: 45), (_) {
      if (Account.I.canAnswer) Account.I.refresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _links?.cancel();
    _ear?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listen();
    if (!kIsWeb) {
      _links = AppLinks().uriLinkStream.listen(_openLink, onError: (_) {});
      Push.I.onOpen = (r) => _openRef(r.isEmpty ? 'news' : r);
      Push.I.start();
    }
    final open = _ask['open'];
    final mode = int.tryParse(_ask['mode'] ?? '');
    if (mode != null) Store.I.readMode = mode.clamp(0, 2);
    if (open != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final lib = Content.I;
        final Widget? page = switch (open) {
          'tarjama' => const TarjamaPage(),
          'reader' => ReaderPage(page: int.tryParse(_ask['p'] ?? '')),
          'book' => lib.byId[_ask['id'] ?? 'b01'] == null ? null : BookPage(lib.byId[_ask['id'] ?? 'b01']!),
          'section' => SectionPage(lib.cats.isEmpty ? '' : lib.cats[(int.tryParse(_ask['n'] ?? '') ?? 0).clamp(0, lib.cats.length - 1)]),
          'posts' => PostsPage(first: int.tryParse(_ask['n'] ?? '') ?? 0),
          'post' => lib.articles.isEmpty ? null : PostPage(lib.articles[(int.tryParse(_ask['n'] ?? '') ?? 0).clamp(0, lib.articles.length - 1)]),
          'search' => const SearchPage(),
          'all' => const AllBooksPage(),
          'news' => const NewsPage(),
          'look' => const LookPage(),
          'fatwas' => const FatwasPage(),
          'door' => const StaffDoor(),
          'add' => const AddBook(),
          'shelf' => const ShelfRoom(),
          'edit' => BookEdit(_ask['id'] ?? 'b01'),
          'durra' => DurraEditor(forAll: true, book: lib.byId[_ask['id'] ?? ''], page: 12),
          'quote' => QuotePage(lib.byId[_ask['id'] ?? 'b79']!, int.tryParse(_ask['p'] ?? '') ?? 43),
          'qr' => const QrPage(),
          'account' => const AccountPage(),
          'mail' => const MailPage(),
          'staff' => const StaffPanel(),
          _ => null,
        };
        if (page != null) _nav.currentState?.push(MaterialPageRoute(settings: RouteSettings(name: open == 'reader' ? 'reader' : null), builder: (_) => page));
      });
    }
  }

  void _show(int i) {
    final nav = _nav.currentState;
    final deep = nav?.canPop() ?? false;
    if (deep) nav!.popUntil((r) => r.isFirst);
    if (i == _i && !deep) _tabs.currentState?.toTop(i);
    setState(() {
      _i = i;
      _small = false;
    });
    _tabs.currentState?.show(i);
    if (i == 2 && Account.I.canAnswer) Account.I.refresh();
  }

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n.direction == ScrollDirection.reverse && !_small && n.metrics.pixels > 40) {
      setState(() => _small = true);
    } else if (n.direction == ScrollDirection.forward && _small) {
      setState(() => _small = false);
    }
    return false;
  }

  /// The reader fills the whole screen and has its own bar, so the main bar steps aside for it.
  void _watch(Route<dynamic>? top) {
    final want = top?.settings.name != 'reader';
    if (want != _bar) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() => _bar = want) : null);
  }

  @override
  Widget build(BuildContext context) {
    if (!NavBar.shown.contains(_i)) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _show(0) : null);
    return _frame(context);
  }

  Widget _frame(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (did) return;
          final nav = _nav.currentState;
          if (nav != null && nav.canPop()) {
            nav.pop();
          } else if (_i != 0) {
            _show(0);
          }
        },
        child: Scaffold(
          extendBody: true,
          body: NotificationListener<UserScrollNotification>(
            onNotification: _onScroll,
            child: Navigator(
              key: _nav,
              observers: [_Watch(_watch)],
              onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => _Tabs(key: _tabs, first: _i, go: _show)),
            ),
          ),
          bottomNavigationBar: !_bar
              ? null
              : SafeArea(
                  // «اسأل الشيخ» may enter the bar or leave it at any moment, and the lit place must move with the rest
                  child: ListenableBuilder(
                    listenable: Account.I,
                    builder: (context, _) => NavBar(
                      selected: NavBar.shown.contains(_i) ? NavBar.shown.indexOf(_i) : 0,
                      collapsed: _small,
                      onExpand: () => setState(() => _small = false),
                      onTap: (v) => _show(NavBar.shown[v]),
                      onAdd: () => _nav.currentState?.push(MaterialPageRoute(builder: (_) => const SearchPage())),
                    ),
                  ),
                ),
        ),
      );
}

class _Watch extends NavigatorObserver {
  final void Function(Route<dynamic>? top) on;
  _Watch(this.on);
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => on(route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => on(previousRoute);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => on(previousRoute);
}

class _Tabs extends StatefulWidget {
  final ValueChanged<int> go;
  final int first;
  const _Tabs({super.key, required this.go, this.first = 0});
  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> with SingleTickerProviderStateMixin {
  late int _i = widget.first;
  final _scroll = [for (var i = 0; i < 5; i++) ScrollController()];
  late final AnimationController _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);

  void show(int i) {
    if (i == _i) return;
    setState(() => _i = i);
    _fade.forward(from: 0.3);
  }

  void toTop(int i) {
    final c = _scroll[i];
    if (c.hasClients) c.animateTo(0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    for (final c in _scroll) {
      c.dispose();
    }
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: FadeTransition(
          opacity: _fade,
          child: IndexedStack(index: _i, children: [
            HomeTab(onLibrary: () => widget.go(1), onAsk: () => widget.go(2), controller: _scroll[0]),
            LibraryTab(controller: _scroll[1]),
            AskTab(controller: _scroll[2]),
            SavedTab(controller: _scroll[3]),
            MoreTab(controller: _scroll[4]),
          ]),
        ),
      );
}
