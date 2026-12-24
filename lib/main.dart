import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'data/catalog.dart';
import 'services/downloads.dart';
import 'services/store.dart';
import 'ui/explore.dart';
import 'ui/home.dart';
import 'ui/kit.dart';
import 'ui/library_tab.dart';
import 'ui/nav.dart';
import 'ui/player_ui.dart';
import 'ui/search.dart';
import 'ui/shots.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.I.load();
  uiTone = Store.I.tone.clamp(0, kTones.length - 1);
  await Downloads.I.load();
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.abualathari.masmou.audio',
      androidNotificationChannelName: 'تشغيل الكتب',
      androidNotificationOngoing: true,
    );
  } catch (_) {}
  // the list that came with the app shows at once; a newer one follows quietly
  await Library.I.load();
  if (kShots) await seedShots();
  runApp(const MasmouApp());
}

class MasmouApp extends StatelessWidget {
  const MasmouApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          uiTone = Store.I.tone.clamp(0, kTones.length - 1);
          final m = kShots ? shotTheme : Store.I.themeMode;
          return MaterialApp(
            title: 'مسموع',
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

/// The frame of the app: the pages in the middle, and under them the player's strip and the main bar,
/// which stay in place on every page.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _nav = GlobalKey<NavigatorState>();
  final _tabs = GlobalKey<_TabsState>();
  int _i = 0;
  bool _small = false;

  @override
  void initState() {
    super.initState();
    if (kShots) {
      _i = shotTab;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _tabs.currentState?.show(shotTab);
        final nav = _nav.currentState;
        if (nav != null && mounted) openShot(context, nav);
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

  @override
  Widget build(BuildContext context) => PopScope(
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
              onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => _Tabs(key: _tabs, first: _i, onOpen: _show)),
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const MiniPlayer(),
              NavBar(
                selected: _i,
                collapsed: _small,
                onExpand: () => setState(() => _small = false),
                onTap: _show,
                onAdd: () {
                  final nav = _nav.currentState;
                  nav?.push(MaterialPageRoute(builder: (_) => const SearchPage()));
                },
              ),
            ]),
          ),
        ),
      );
}

class _Tabs extends StatefulWidget {
  final ValueChanged<int> onOpen;
  final int first;
  const _Tabs({super.key, required this.onOpen, this.first = 0});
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
            HomeTab(onOpen: widget.onOpen, controller: _scroll[0]),
            BooksTab(controller: _scroll[1]),
            PeopleTab(controller: _scroll[2]),
            SectionsTab(controller: _scroll[3]),
            LibraryTab(controller: _scroll[4]),
          ]),
        ),
      );
}
