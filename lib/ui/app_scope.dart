// ───── app_scope.dart — аппын нийтлэг мэдээлэл ─────
// Блокууд өгөгдлийн сан, хэрэглэгч, офлайн өргийг эндээс өөрөө авдаг.
// Тиймээс блокийг аль ч дэлгэц рүү хуулахад нэмэлт утга дамжуулах шаардлагагүй.
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/offline.dart';

// Цэсний дараалал өөрчлөгдсөн ч эдгээр нэрээр нь зөв хуудсыг нээнэ.
enum AppTab { home, play, puzzle, profile, online }

class AppScope extends InheritedWidget {
  final SupabaseClient? db; // Supabase холболт, офлайн бол null
  final String? uid; // нэвтэрсэн хэрэглэгчийн id, зочин бол null
  final Offline offline; // компьютертэй тоглож буй өрөг
  final AppTab tab; // одоо нээлттэй үндсэн хуудас
  final ValueChanged<AppTab> selectTab; // үндсэн цэсний хуудас солих

  /// Админаар нэвтэрнэ. Эрхгүй бол тайлбар буцааж, дансыг гаргана.
  final Future<String?> Function(String email, String password) loginAdmin;
  const AppScope({
    required this.db,
    required this.uid,
    required this.offline,
    required this.tab,
    required this.selectTab,
    required this.loginAdmin,
    required super.child,
    super.key,
  });

  bool get loggedIn => uid != null && db != null;

  /// Нэмэлт дэлгэцүүдийг хаагаад үндсэн цэсний [tab] хуудас руу шилжинэ.
  void openTab(BuildContext context, AppTab tab) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    selectTab(tab);
  }

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) =>
      db != old.db ||
      uid != old.uid ||
      offline != old.offline ||
      tab != old.tab;
}

// ───── БЛОК: Цэсний хуудас нээгдэх бүрд өгөгдлөө шинэчлэх ─────
// IndexedStack хуудсуудыг санаж байдаг тул буцаж ороход load() дахин дуудна.
mixin ReloadOnTab<T extends StatefulWidget> on State<T> {
  AppTab get tab;
  Future<void> load();
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = AppScope.of(context).tab == tab;
    if (shown && !_shown) load();
    _shown = shown;
  }
}
