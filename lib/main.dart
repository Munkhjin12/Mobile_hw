import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'chess/offline.dart';
import 'data/cloud.dart';
import 'mn.dart';
import 'ui/account.dart';
import 'ui/common.dart';
import 'ui/offline_game.dart';
import 'ui/online.dart';
import 'ui/openings.dart';
import 'ui/practice.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await connectCloud();
  runApp(ShatarPlus(db: db));
}

class ShatarPlus extends StatefulWidget {
  final SupabaseClient? db;
  const ShatarPlus({super.key, this.db});
  @override
  State<ShatarPlus> createState() => _AppState();
}

class _AppState extends State<ShatarPlus> {
  final offline = Offline();
  ThemeMode theme = ThemeMode.system;
  int tab = 0;
  String? uid;
  StreamSubscription<AuthState>? subscription;
  @override
  void initState() {
    super.initState();
    final db = widget.db;
    uid = db?.auth.currentUser?.id;
    subscription = db?.auth.onAuthStateChange.listen((e) {
      final next = e.session?.user.id;
      if (mounted && next != uid) setState(() => uid = next);
    }, onError: (_) {});
    if (Uri.base.path == '/profile') tab = 3;
  }

  @override
  void dispose() {
    subscription?.cancel();
    offline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    key: ValueKey(uid),
    title: Mn.brand,
    theme: appTheme(Brightness.light),
    darkTheme: appTheme(Brightness.dark),
    themeMode: theme,
    debugShowCheckedModeBanner: false,
    locale: const Locale('mn'),
    supportedLocales: const [Locale('mn')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    initialRoute: '/',
    home: Builder(
      builder: (ctx) {
        void select(int n) => setState(() => tab = n);
        void cpu() => push(ctx, OfflineScreen(offline, widget.db));
        void online() {
          if (uid == null) {
            select(3);
          } else {
            push(ctx, Lobby(widget.db!));
          }
        }

        final modes = [
          ActionTile(Icons.memory, Mn.offline, Mn.offlineSub, cpu),
          ActionTile(Icons.public, Mn.online, Mn.onlineSub, online),
        ];
        final lessons = ActionTile(
          Icons.school_outlined,
          Mn.openings,
          Mn.openingsSub,
          () => push(ctx, const OpeningLibrary()),
        );
        final dark = Theme.of(ctx).brightness == Brightness.dark;
        return Scaffold(
          appBar: AppBar(
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset('assets/icon.png', width: 32, height: 32),
                ),
                const SizedBox(width: 9),
                const Text(
                  Mn.brand,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: Mn.theme,
                onPressed: () => setState(
                  () => theme = dark ? ThemeMode.light : ThemeMode.dark,
                ),
                icon: Icon(
                  dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
              ),
            ],
          ),
          body: IndexedStack(
            index: tab,
            children: [
              Body([
                heading(ctx, Mn.homeTitle),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: forest,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 6,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              Mn.heroTitle,
                              style: TextStyle(
                                color: cream,
                                fontSize: 35,
                                height: 1.06,
                                fontFamily: 'Noto Serif',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            gap,
                            const Text(
                              Mn.heroBody,
                              style: TextStyle(color: cream),
                            ),
                            gap,
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: lime,
                                foregroundColor: forest,
                              ),
                              onPressed: () => select(2),
                              child: const Text(Mn.heroButton),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: SvgPicture.asset('assets/hero.svg'),
                      ),
                    ],
                  ),
                ),
                gap,
                heading(ctx, Mn.choose),
                ...modes,
                lessons,
              ]),
              Body([heading(ctx, Mn.choose), ...modes, lessons]),
              uid == null
                  ? Body([
                      heading(ctx, Mn.puzzles),
                      const Text(Mn.puzzleDesc),
                      gap,
                      const Text(Mn.freePuzzle),
                      gap,
                      FilledButton(
                        onPressed: () => select(3),
                        child: const Text(Mn.login),
                      ),
                    ])
                  : PuzzleScreen(widget.db!),
              Account(widget.db, key: ValueKey(uid)),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: select,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: Mn.home,
              ),
              NavigationDestination(
                icon: Icon(Icons.grid_view),
                label: Mn.play,
              ),
              NavigationDestination(
                icon: Icon(Icons.extension_outlined),
                label: Mn.puzzle,
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: Mn.profile,
              ),
            ],
          ),
        );
      },
    ),
  );
}
