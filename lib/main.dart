import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'chess/offline.dart';
import 'data/cloud.dart';
import 'mn.dart';
import 'ui/account.dart';
import 'ui/admin.dart';
import 'ui/password_recovery.dart';
import 'ui/local_game.dart';
import 'ui/common.dart';
import 'ui/offline_game.dart';
import 'ui/online.dart';
import 'ui/openings.dart';
import 'ui/practice.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final uri = Uri.base;
  final recovery = kIsWeb && uri.path == '/recover';
  final db = await connectCloud(detectSessionInUri: !recovery);
  runApp(ShatarPlus(db: db, recoveryUri: recovery ? uri : null));
}

class ShatarPlus extends StatefulWidget {
  final SupabaseClient? db;
  final Uri? recoveryUri;
  const ShatarPlus({super.key, this.db, this.recoveryUri});
  @override
  State<ShatarPlus> createState() => _AppState();
}

class _AppState extends State<ShatarPlus> {
  var offline = Offline();
  bool admin = false;
  ThemeMode theme = ThemeMode.system;
  int tab = 0;
  String? uid;
  StreamSubscription<AuthState>? subscription;
  @override
  void initState() {
    super.initState();
    final db = widget.db;
    uid = db?.auth.currentUser?.id;
    if (uid != null) checkAdmin();
    subscription = db?.auth.onAuthStateChange.listen((e) {
      final next = e.session?.user.id;
      if (!mounted || next == uid) return;
      final previous = offline;
      setState(() {
        uid = next;
        offline = Offline();
        admin = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      if (next != null) checkAdmin();
    }, onError: (_) {});
    if (Uri.base.path == '/profile') tab = 3;
  }

  /// Админ данс бол тоглох хэсгийн оронд удирдлагын interface харуулна.
  Future<void> checkAdmin() async {
    final db = widget.db, owner = uid;
    if (db == null || owner == null) return;
    try {
      final row = await db
          .from('profiles')
          .select('is_admin')
          .eq('id', owner)
          .single();
      if (mounted && uid == owner) {
        setState(() => admin = row['is_admin'] == true);
      }
    } catch (_) {
      // Профайл уншиж чадаагүй бол энгийн хэрэглэгчийн хэсгийг үзүүлнэ.
    }
  }

  @override
  void dispose() {
    subscription?.cancel();
    offline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    key: widget.recoveryUri == null ? ValueKey((uid, admin)) : null,
    title: Mn.brand,
    theme: appTheme(Brightness.light),
    darkTheme: appTheme(Brightness.dark),
    themeMode: theme,
    debugShowCheckedModeBanner: false,
    locale: const Locale('mn'),
    supportedLocales: const [Locale('mn')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    initialRoute: '/',
    home: widget.recoveryUri != null && widget.db != null
        ? PasswordRecovery(widget.db!, widget.recoveryUri!)
        : admin && uid != null && widget.db != null
        ? Builder(
            builder: (ctx) => AdminConsole(
              widget.db!,
              onToggleTheme: () => setState(
                () => theme = Theme.of(ctx).brightness == Brightness.dark
                    ? ThemeMode.light
                    : ThemeMode.dark,
              ),
            ),
          )
        : Builder(
            builder: (ctx) {
              void select(int n) => setState(() => tab = n);
              // Онлайн өрөг, бодлого нь серверт хадгалагддаг тул үнэгүй бүртгэл шаардана.
              void signIn() {
                ScaffoldMessenger.of(ctx)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(content: Text(Mn.loginForOnline)),
                  );
                select(3);
              }

              void online() {
                if (uid == null || widget.db == null) {
                  signIn();
                } else {
                  push(ctx, Lobby(widget.db!));
                }
              }

              final modes = [
                ActionTile(Icons.public, Mn.online, Mn.onlineSub, online),
                ActionTile(
                  Icons.memory,
                  Mn.offline,
                  Mn.offlineSub,
                  () => push(ctx, OfflineScreen(offline, widget.db)),
                ),
                ActionTile(
                  Icons.people_alt_outlined,
                  Mn.passPlay,
                  Mn.passPlaySub,
                  () => push(ctx, const LocalGameScreen()),
                ),
              ];
              final lessons = ActionTile(
                Icons.school_outlined,
                Mn.openings,
                Mn.openingsSub,
                () => push(ctx, const OpeningLibrary()),
              );
              final puzzleTile = ActionTile(
                Icons.extension_outlined,
                Mn.puzzles,
                Mn.puzzleDesc,
                () => select(2),
              );
              final dark = Theme.of(ctx).brightness == Brightness.dark;
              return Scaffold(
                appBar: AppBar(
                  title: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/icon.png',
                          width: 32,
                          height: 32,
                        ),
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
                        dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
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
                                    Mn.quickPlay,
                                    style: TextStyle(
                                      color: cream,
                                      fontSize: 28,
                                      height: 1.1,
                                      fontFamily: 'Noto Serif',
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  gap,
                                  const Text(
                                    Mn.quickPlayHelp,
                                    style: TextStyle(color: cream),
                                  ),
                                  gap,
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: lime,
                                      foregroundColor: forest,
                                    ),
                                    onPressed: online,
                                    child: const Text(Mn.find),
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
                      if (uid == null) ...[const Text(Mn.guestHelp), gap],
                      modes[1],
                      modes[2],
                      heading(ctx, Mn.train),
                      puzzleTile,
                      lessons,
                    ]),
                    Body([
                      heading(ctx, Mn.choose),
                      ...modes,
                      heading(ctx, Mn.train),
                      puzzleTile,
                      lessons,
                    ]),
                    uid == null || widget.db == null
                        ? Body([
                            heading(ctx, Mn.puzzles),
                            const Text(Mn.puzzleDesc),
                            gap,
                            const Text(Mn.loginForOnline),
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
