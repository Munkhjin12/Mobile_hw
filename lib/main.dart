import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'chess/offline.dart';
import 'data/cloud.dart';
import 'mn.dart';
import 'ui/account.dart';
import 'ui/admin.dart';
import 'ui/app_scope.dart';
import 'ui/password_recovery.dart';
import 'ui/common.dart';
import 'ui/home_blocks.dart';
import 'ui/practice.dart';


// ───── БЛОК: Апп асах цэг ─────
// Supabase-тэй холбогдоод аппыг ажиллуулна. /recover хаягаар орсон бол
// нууц үг сэргээх дэлгэц нээгдэнэ.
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
  // ───── БЛОК: Төлөв (санаж байх утгууд) ─────
  var offline = Offline(); // компьютертэй тоглож буй өрөг
  bool admin = false; // нэвтэрсэн хүн админ эсэх
  ThemeMode theme = ThemeMode.system; // цайвар эсвэл бараан горим
  BarPlace place = barPlace; // мөрийн байрлал: дээр, доор, зүүн, баруун
  AppColor color = appColor; // аппын өнгө, палитрын товчоор солино
  int tab = homeTab; // сонгосон хуудас
  String? uid; // нэвтэрсэн хэрэглэгчийн id, зочин бол null
  StreamSubscription<AuthState>? subscription;

  // ───── БЛОК: Эхлүүлэх ба хаах ─────
  // Нэвтрэх, гарах үйлдлийг сонсож, хэрэглэгч солигдоход төлвийг шинэчилнэ.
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
    if (Uri.base.path == '/profile') tab = profileTab;
  }

  @override
  void dispose() {
    subscription?.cancel();
    offline.dispose();
    super.dispose();
  }

  // ───── БЛОК: Үйлдлүүд ─────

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

  /// Доод цэсний хуудас солих.
  void select(int n) => setState(() => tab = n);

  /// Цайвар, бараан горимыг солих.
  void toggleTheme(BuildContext ctx) => setState(
    () => theme = Theme.of(ctx).brightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark,
  );

  // ═════ ХУУДАСНУУД ═════
  // Блокийг зөөх: мөрийг нь дээш, доош шилжүүл.
  // Блокийг хуулах: мөрийг нь өөр хуудас руу хуулж тавь.
  // Блокийг нуух: мөрийн урд // тавь.
  // Блокуудын код, өнгө: lib/ui/home_blocks.dart

  // ───── ХУУДАС 1: Нүүр ─────
  Widget _homePage(BuildContext ctx) => Body([
    heading(ctx, Mn.homeTitle),
    const QuickPlayCard(),
    gap,
   const GuestNote(),
    const ComputerTile(),
    const OnlineTile(),
    const FriendTile(),
    heading(ctx, Mn.train),
     const OpeningsTile(),
    const PuzzleTile(),
   
  ]);

  // ───── ХУУДАС 2: Тоглох ─────
  Widget _playPage(BuildContext ctx) => Body([
    heading(ctx, Mn.choose),
   
    const ComputerTile(),
     const OnlineTile(),
    const FriendTile(),
    heading(ctx, Mn.train),
    const PuzzleTile(),
    const OpeningsTile(),
  ]);

  // ───── ХУУДАС 3: Puzzle ─────
  // Нэвтэрсэн бол бодлого (lib/ui/practice.dart), үгүй бол нэвтрэх товч.
  Widget _puzzlePage(BuildContext ctx) => uid == null || widget.db == null
      ? Body([
          heading(ctx, Mn.puzzles),
          const Text(Mn.puzzleDesc),
          gap,
          const LoginPrompt(),
        ])
      : PuzzleScreen(widget.db!);

  // ───── ХУУДАС 4: Профайл ─────
  // Доторх нь lib/ui/account.dart файлд байна.
  Widget _profilePage() => Account(widget.db, key: ValueKey(uid));

  // ───── ХУУДАС 5: Шинэ цэс (одоогоор унтраалттай) ─────
  // Асаах бол энэ файлын "ШИНЭ ЦЭС 1/3, 2/3, 3/3" гурван хэсгийн код мөрийн
  // урдах // тэмдгийг ГУРВУУЛАНГ нь арилгана (VS Code: мөрүүдээ сонгоод Cmd + /).
  // Дугаар нь lib/ui/app_scope.dart (newfileTab), нэр нь lib/mn.dart (newfile).

  // ШИНЭ ЦЭС 1/3: хуудасны агуулга
 /* Widget _newMenuPage(BuildContext ctx) => Body([
    heading(ctx, Mn.newfile),
   const Text('Энд шинэ хуудасны агуулга орно.'),
  ]);*/

  // ───── БЛОК: Дээд мөр (лого, нэр, горим солих товч) ─────
  AppBar _appBar(BuildContext ctx) {
    // ӨНГӨ
    final background = Theme.of(ctx).colorScheme.surface;

    return AppBar(
      backgroundColor: background,
      title: const BrandTitle(Mn.brand, letterSpacing: -1),
      actions: [
        PlaceButton(place, (p) => setState(() => place = p)),
        ColorButton(color, (c) => setState(() => color = c)),
        ThemeButton(() => toggleTheme(ctx)),
      ],
    );
  }

  // ───── БЛОК: Доод цэс ─────
  // Цэсний байрыг солих бол зөвхөн lib/ui/app_scope.dart доторх дугаарыг соль.
  static const _menu = {
    homeTab: NavigationDestination(
      icon: Icon(Icons.home_outlined),
      label: Mn.home,
    ),
    playTab: NavigationDestination(icon: Icon(Icons.grid_view), label: Mn.play),
    puzzleTab: NavigationDestination(
      icon: Icon(Icons.extension_outlined),
      label: Mn.puzzle,
    ),
    profileTab: NavigationDestination(
      icon: Icon(Icons.person_outline),
      label: Mn.profile,
    ),
    // ШИНЭ ЦЭС 2/3: доод цэсний товч
    // newfileTab: NavigationDestination(
    //   icon: Icon(Icons.star_outline),
    //   label: Mn.newfile,
    // ),
  };

  Widget _bottomNav(BuildContext ctx) {
    final colors = Theme.of(ctx).colorScheme;
    // ӨНГӨ
    final background = colors.surfaceContainer;
    final selectedColor = colors.secondaryContainer;

    return NavigationBar(
      backgroundColor: background,
      indicatorColor: selectedColor,
      selectedIndex: tab,
      onDestinationSelected: select,
      destinations: [for (var n = 0; n < _menu.length; n++) _menu[n]!],
    );
  }

  // ═════ УГСРАХ ХЭСЭГ ═════

  // ───── БЛОК: Тоглогчийн апп (дээд мөр + хуудас + доод цэс) ─────
  // IndexedStack нь хуудас солиход бусад хуудасны төлвийг хадгална.
  Widget _playerApp(BuildContext ctx) {
    // Сонгосон цэсийг унтраасан (comment болгосон) бол Нүүр рүү буцна.
    if (tab >= _menu.length) tab = homeTab;

    final pages = {
      homeTab: _homePage(ctx),
      playTab: _playPage(ctx),
      puzzleTab: _puzzlePage(ctx),
      profileTab: _profilePage(),
      // ШИНЭ ЦЭС 3/3: хуудсыг цэстэй холбох
      // newfileTab: _newMenuPage(ctx),
    };
    return AppPage(
      appBar: _appBar(ctx),
      body: IndexedStack(
        index: tab,
        children: [for (var n = 0; n < pages.length; n++) pages[n]!],
      ),
      bottomNav: _bottomNav(ctx),
    );
  }

  // ───── БЛОК: Аль интерфэйсийг харуулахыг сонгох ─────
  // Нууц үг сэргээх → админ → энгийн тоглогч гэсэн дарааллаар шалгана.
  Widget _firstScreen() {
    final db = widget.db, recoveryUri = widget.recoveryUri;
    if (recoveryUri != null && db != null) {
      return PasswordRecovery(db, recoveryUri);
    }
    if (admin && uid != null && db != null) {
      return Builder(
        builder: (ctx) =>
            AdminConsole(db, onToggleTheme: () => toggleTheme(ctx)),
      );
    }
    return Builder(builder: _playerApp);
  }

  // ───── БЛОК: Аппын ерөнхий тохиргоо (нэр, өнгө, хэл) ─────
  @override
  Widget build(BuildContext context) => AppScope(
    db: widget.db,
    uid: uid,
    offline: offline,
    selectTab: select,
    child: MaterialApp(
      key: widget.recoveryUri == null ? ValueKey((uid, admin)) : null,
      title: Mn.brand,
      theme: appTheme(Brightness.light, color, place),
      darkTheme: appTheme(Brightness.dark, color, place),
      themeMode: theme,
      debugShowCheckedModeBanner: false,
      locale: const Locale('mn'),
      supportedLocales: const [Locale('mn')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      initialRoute: '/',
      home: _firstScreen(),
    ),
  );
}
