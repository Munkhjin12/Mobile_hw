// ───── app_scope.dart — аппын нийтлэг мэдээлэл ─────
// Блокууд өгөгдлийн сан, хэрэглэгч, офлайн өргийг эндээс өөрөө авдаг.
// Тиймээс блокийг аль ч дэлгэц рүү хуулахад нэмэлт утга дамжуулах шаардлагагүй.
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/offline.dart';

// ───── БЛОК: Доод цэсний дугаар ─────
// Доод цэсний зүүнээс баруун тийш дараалал. Зөвхөн эдгээр тоог сольж цэсний
// байрыг өөрчилнө, хуудас нь дагаж шилжинэ. 0, 1, 2, 3 тус бүр нэг удаа орно.
const homeTab = 0, playTab = 1, puzzleTab = 2, profileTab = 3, newfileTab = 4;

class AppScope extends InheritedWidget {
  final SupabaseClient? db; // Supabase холболт, офлайн бол null
  final String? uid; // нэвтэрсэн хэрэглэгчийн id, зочин бол null
  final Offline offline; // компьютертэй тоглож буй өрөг
  final ValueChanged<int> selectTab; // доод цэсний хуудас солих
  const AppScope({
    required this.db,
    required this.uid,
    required this.offline,
    required this.selectTab,
    required super.child,
    super.key,
  });

  bool get loggedIn => uid != null && db != null;

  /// Нээлттэй дэлгэцүүдийг хаагаад доод цэсний [tab] хуудас руу шилжинэ.
  void openTab(BuildContext context, int tab) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    selectTab(tab);
  }

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) =>
      db != old.db || uid != old.uid || offline != old.offline;
}
