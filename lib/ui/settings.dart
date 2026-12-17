// ╔══════════════════════════════════════════════════════════════════╗
// ║ settings.dart — Профайл → Тохиргоо                               ║
// ║                                                                  ║
// ║ Тоглолтын тохиргоо төхөөрөмж дээр хадгалагдана (device_store).   ║
// ║ AppBar, цэсний байрлал, палитр, горимыг кодоос солино:           ║
// ║ app_menu.dart (AppLayout), app_colors.dart (AppColors).          ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/device_store.dart';
import '../mn.dart';
import 'app_scope.dart';
import 'common.dart';
import 'password_recovery.dart';

// ═════ ДЭЛГЭЦ ═════
class SettingsScreen extends StatefulWidget {
  final SupabaseClient? db;
  const SettingsScreen(this.db, {super.key});
  @override
  State<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends TaskState<SettingsScreen> {
  // ───── БЛОК: Нэг унтраалга ─────
  Widget _switch(
    String title,
    String help,
    bool value,
    ValueChanged<bool> onChanged,
  ) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(help),
    value: value,
    onChanged: onChanged,
  );

  // ───── БЛОК: Тоглолт ─────
  Widget _gameplay() => ListenableBuilder(
    listenable: deviceStore,
    builder: (context, _) => InfoCard([
      _switch(
        Mn.showCoordinates,
        Mn.showCoordinatesSub,
        deviceStore.coordinates,
        (v) => deviceStore.coordinates = v,
      ),
      _switch(
        Mn.showLegalMoves,
        Mn.showLegalMovesSub,
        deviceStore.legalMoves,
        (v) => deviceStore.legalMoves = v,
      ),
      _switch(
        Mn.autoFlipDefault,
        Mn.autoFlipDefaultSub,
        deviceStore.autoFlip,
        (v) => deviceStore.autoFlip = v,
      ),
    ]),
  );

  // ───── БЛОК: Бүртгэл ─────
  // Имэйл зөвхөн эзэмшигчид энд харагдана.
  Widget _account(SupabaseClient db) {
    final user = db.auth.currentUser;
    return InfoCard([
      if (user == null)
        MainButton(
          Mn.login,
          () => AppScope.of(context).openTab(context, AppTab.profile),
        )
      else ...[
        Text('${Mn.signedInAs}: ${user.email ?? ''}'),
        gap,
        SecondButton(
          Mn.recoverPassword,
          busy ? null : () => run(openPasswordRecovery),
          icon: Icons.lock_reset,
        ),
        const SizedBox(height: 8),
        SecondButton(
          Mn.logout,
          busy ? null : () => _logout(db),
          icon: Icons.logout,
        ),
      ],
      feedback,
    ]);
  }

  Future<void> _logout(SupabaseClient db) async {
    if (!await confirm(context, Mn.logoutConfirm, Mn.logout)) return;
    await run(() => db.auth.signOut());
  }

  // ───── БЛОК: Аппын тухай ─────
  Widget _about() => const InfoCard([
    BrandTitle(Mn.brand),
    SizedBox(height: 12),
    Text('${Mn.version} ${Mn.appVersion}'),
  ]);

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) => AppPage(
    gradient: true,
    appBar: AppBar(title: const Text(Mn.settings)),
    body: Body([
      const SectionHeading(Mn.gameplay),
      _gameplay(),
      if (widget.db case final db?) ...[
        const SectionHeading(Mn.accountSection),
        _account(db),
      ],
      const SectionHeading(Mn.about),
      _about(),
    ]),
  );
}
