import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'chess/offline.dart';
import 'data/cloud.dart';
import 'data/device_store.dart';
import 'mn.dart';
import 'ui/admin.dart';
import 'ui/app_colors.dart';
import 'ui/app_menu.dart';
import 'ui/app_scope.dart';
import 'ui/password_recovery.dart';
import 'ui/common.dart';
import 'ui/friend_match.dart';
import 'ui/home_blocks.dart';

// ───── БЛОК: Апп асах цэг ─────
// Supabase-тэй холбогдоод аппыг ажиллуулна. /recover хаягаар орсон бол
// нууц үг сэргээх дэлгэц нээгдэнэ.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final uri = Uri.base;
  final recovery = kIsWeb && uri.path == '/recover';
  await deviceStore.load(); // тохиргоо, хичээлийн ахиц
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
  AppTab tab = AppTab.home; // сонгосон хуудас
  String? uid; // нэвтэрсэн хэрэглэгчийн id, зочин бол null
  bool checkingAdmin = false; // админы эрх шалгаж байх үед дэлгэц солихгүй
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
      if (!mounted || checkingAdmin || next == uid) return;
      final previous = offline;
      setState(() {
        uid = next;
        offline = Offline();
        admin = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      if (next != null) checkAdmin();
    }, onError: (_) {});
    if (Uri.base.path == '/profile') tab = AppTab.profile;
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

  /// Админы формоор нэвтрэх. Нууц үг зөв ч серверийн profiles.is_admin эрхгүй
  /// бол дансыг шууд гаргаж, тайлбарыг формд буцаана.
  Future<String?> loginAdmin(String email, String password) async {
    final db = widget.db!;
    checkingAdmin = true;
    try {
      final result = await db.auth.signInWithPassword(
        email: email,
        password: password,
      );
      final id = result.user!.id;
      final row = await db
          .from('profiles')
          .select('is_admin')
          .eq('id', id)
          .single();
      if (row['is_admin'] == true) {
        if (mounted) {
          setState(() {
            uid = id;
            admin = true;
          });
        }
        return null;
      }
      await db.auth.signOut(scope: SignOutScope.local);
      return Mn.notAdmin;
    } catch (_) {
      if (db.auth.currentUser != null) {
        await db.auth.signOut(scope: SignOutScope.local);
      }
      rethrow;
    } finally {
      checkingAdmin = false;
    }
  }

  /// Цэсний байрлал солигдсон ч хуудасны нэрээр нь сонгоно.
  void select(AppTab newTab) => setState(() => tab = newTab);

  // ───── БЛОК: Тоглогчийн дэлгэцийг угсрах ─────
  Widget _playerApp() {
    final index = _playerTabs.indexWhere((page) => page.id == tab);
    final selectedIndex = index < 0 ? 0 : index;

    return AppPage(
      // Байрлал: AppLayout.appBar. Палитр, горим: AppColors.
      appBar: AppBar(title: const BrandTitle(Mn.brand, letterSpacing: -1)),
      menu: AppMenu(
        // Байрлалыг app_menu.dart дахь AppLayout.playerMenu-ээс солино.
        place: AppLayout.playerMenu,
        selectedIndex: selectedIndex,
        onSelected: (index) => select(_playerTabs[index].id),
        destinations: [for (final page in _playerTabs) page.destination],
      ),
      // Key нь цэсний мөрийг зөөсөн үед тухайн хуудасны төлвийг хадгална.
      body: IndexedStack(
        index: selectedIndex,
        children: [
          for (final page in _playerTabs)
            KeyedSubtree(key: ValueKey(page.id), child: page.content),
        ],
      ),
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
      return AdminConsole(db);
    }
    // Нэвтэрсэн тоглогчид найзын урилгыг аль ч дэлгэц дээр харуулна.
    if (uid != null && db != null) {
      return InviteWatcher(db: db, child: _playerApp());
    }
    return _playerApp();
  }

  // ───── БЛОК: Аппын ерөнхий тохиргоо (нэр, өнгө, хэл) ─────
  @override
  Widget build(BuildContext context) => AppScope(
    db: widget.db,
    uid: uid,
    offline: offline,
    tab: tab,
    selectTab: select,
    loginAdmin: loginAdmin,
    child: MaterialApp(
      key: widget.recoveryUri == null ? ValueKey((uid, admin)) : null,
      title: Mn.brand,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: AppColors.mode,
      debugShowCheckedModeBanner: false,
      locale: const Locale('mn'),
      supportedLocales: const [Locale('mn')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      initialRoute: '/',
      home: _firstScreen(),
    ),
  );
}

// ───── БЛОК: Цэс ба хуудас ─────
// Нэг _PlayerTab дотор тэмдэг, нэр, агуулга хамт байна.
// Цэсний дарааллыг солихдоо тухайн _PlayerTab-ийг бүтнээр нь зөөнө.
// Хуудасны Body жагсаалт доторх блокуудыг мөрөөр зөөж, хуулж, нууж болно.
const _playerTabs = [
  _PlayerTab(
    AppTab.home,
    NavigationDestination(icon: Icon(Icons.home_outlined), label: Mn.home),
    Body([
      SectionHeading(Mn.homeTitle),

      QuickPlayCard(),
      gap,

      GuestNote(),
      ComputerTile(),
      OnlineTile(),
      FriendTile(),
      FriendsTile(),
      SectionHeading(Mn.train),
      OpeningsTile(),
      PuzzleTile(),
    ]),
  ),
  _PlayerTab(
    AppTab.play,
    NavigationDestination(icon: Icon(Icons.grid_view), label: Mn.play),
    Body([
      SectionHeading(Mn.choose),
      ComputerTile(),
      OnlineTile(),
      FriendTile(),
      SectionHeading(Mn.train),
      PuzzleTile(),
      OpeningsTile(),
    ]),
  ),
  _PlayerTab(
    AppTab.puzzle,
    NavigationDestination(
      icon: Icon(Icons.extension_outlined),
      label: Mn.puzzle,
    ),
    GradientBackground(child: Body([PuzzleBlock()])),
  ),
  _PlayerTab(
    AppTab.profile,
    NavigationDestination(icon: Icon(Icons.person_outline), label: Mn.profile),
    GradientBackground(child: Body([ProfileBlock()])),
  ),

  /*
  _PlayerTab(
    AppTab.online,
    NavigationDestination(icon: Icon(Icons.public), label: Mn.live),
    Body([SectionHeading(Mn.online), OnlineTile(),
    FriendTile()]),
  ),*/
];

class _PlayerTab {
  const _PlayerTab(this.id, this.destination, this.content);
  final AppTab id;
  final NavigationDestination destination;
  final Widget content;
}
