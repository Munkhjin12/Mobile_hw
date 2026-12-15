// ╔══════════════════════════════════════════════════════════════════╗
// ║ home_blocks.dart — Нүүр ба Тоглох хуудасны блокууд               ║
// ║                                                                  ║
// ║ Блок бүр бие даан ажиллана. Өөр дэлгэцэд тавихдаа:               ║
// ║   1. файлын эхэнд  import 'home_blocks.dart';                    ║
// ║   2. хүссэн газраа const ComputerTile(), гэж бичнэ.              ║
// ║ Өнгийг нь блок доторх "ӨНГӨ" мөрөөс солино.                      ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../mn.dart';
import 'app_scope.dart';
import 'common.dart';
import 'local_game.dart';
import 'offline_game.dart';
import 'online.dart';
import 'openings.dart';

// ───── БЛОК: Онлайн өрөө нээх үйлдэл ─────
// Онлайн өрөг серверт хадгалагддаг тул нэвтрээгүй хүнийг профайл руу илгээнэ.
void openOnline(BuildContext context) {
  final app = AppScope.of(context);
  if (app.loggedIn) {
    push(context, Lobby(app.db!));
    return;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(Mn.loginForOnline)));
  app.openTab(context, profileTab);
}

// ───── БЛОК: "Онлайн өрөг" ногоон карт ─────
// Зүүн талд гарчиг, тайлбар, товч; баруун талд морины зураг.
class QuickPlayCard extends StatelessWidget {
  const QuickPlayCard({super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final picked = AppColor.of(context); // сонгосон өнгө
    final cardColor = picked.strong;
    const textColor = cream;
    final buttonColor = picked.soft;
    final buttonText = picked.strong;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          // Зүүн тал: гарчиг, тайлбар, товч
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  Mn.quickPlay,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 28,
                    height: 1.1,
                    fontFamily: 'Noto Serif',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                gap,
                const Text(
                  Mn.quickPlayHelp,
                  style: TextStyle(color: textColor),
                ),
                gap,
                MainButton(
                  Mn.find,
                  () => openOnline(context),
                  color: buttonColor,
                  textColor: buttonText,
                ),
              ],
            ),
          ),
          // Баруун тал: зураг
          Expanded(flex: 4, child: SvgPicture.asset('assets/hero.svg')),
        ],
      ),
    );
  }
}

// ───── БЛОК: Зочинд харуулах тайлбар ─────
// Нэвтэрсэн хүнд юу ч харуулахгүй.
class GuestNote extends StatelessWidget {
  const GuestNote({super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final textColor = Theme.of(context).colorScheme.onSurface;

    if (AppScope.of(context).uid != null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(Mn.guestHelp, style: TextStyle(color: textColor)),
    );
  }
}

// ───── БЛОК: "Нэвтэрнэ үү" хэсэг ─────
// Puzzle хуудсанд нэвтрээгүй хүнд гарна.
class LoginPrompt extends StatelessWidget {
  const LoginPrompt({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final buttonColor = colors.primary;
    final buttonText = colors.onPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(Mn.loginForOnline),
        gap,
        MainButton(
          Mn.login,
          () => AppScope.of(context).openTab(context, profileTab),
          color: buttonColor,
          textColor: buttonText,
        ),
      ],
    );
  }
}

// ───── БЛОК: "Онлайн тоглох" мөр ─────
class OnlineTile extends StatelessWidget {
  const OnlineTile({super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;
    final picked = AppColor.of(context); // сонгосон өнгө
    final iconBackground = tone(context, picked.soft, picked.strong);
    final iconColor = tone(context, picked.strong, picked.soft);

    return ActionTile(
      Icons.public,
      Mn.online,
      Mn.onlineSub,
      () => openOnline(context),
      background: background,
      iconBackground: iconBackground,
      iconColor: iconColor,
    );
  }
}

// ───── БЛОК: "Компьютертэй тоглох" мөр ─────
class ComputerTile extends StatelessWidget {
  const ComputerTile({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;
    final picked = AppColor.of(context); // сонгосон өнгө
    final iconBackground = tone(context, picked.soft, picked.strong);
    final iconColor = tone(context, picked.strong, picked.soft);

    return ActionTile(
      Icons.memory,
      Mn.offline,
      Mn.offlineSub,
      () => push(context, OfflineScreen(app.offline, app.db)),
      background: background,
      iconBackground: iconBackground,
      iconColor: iconColor,
    );
  }
}

// ───── БЛОК: "Найзтайгаа тоглох" мөр ─────
class FriendTile extends StatelessWidget {
  const FriendTile({super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;
    final picked = AppColor.of(context); // сонгосон өнгө
    final iconBackground = tone(context, picked.soft, picked.strong);
    final iconColor = tone(context, picked.strong, picked.soft);

    return ActionTile(
      Icons.people_alt_outlined,
      Mn.passPlay,
      Mn.passPlaySub,
      () => push(context, const LocalGameScreen()),
      background: background,
      iconBackground: iconBackground,
      iconColor: iconColor,
    );
  }
}

// ───── БЛОК: "Шатрын бодлого" мөр ─────
class PuzzleTile extends StatelessWidget {
  const PuzzleTile({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;
    final picked = AppColor.of(context); // сонгосон өнгө
    final iconBackground = tone(context, picked.soft, picked.strong);
    final iconColor = tone(context, picked.strong, picked.soft);

    return ActionTile(
      Icons.extension_outlined,
      Mn.puzzles,
      Mn.puzzleDesc,
      () => app.openTab(context, puzzleTab),
      background: background,
      iconBackground: iconBackground,
      iconColor: iconColor,
    );
  }
}

// ───── БЛОК: "Гарааны урхи" мөр ─────
class OpeningsTile extends StatelessWidget {
  const OpeningsTile({super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surfaceContainerLow;
    final picked = AppColor.of(context); // сонгосон өнгө
    final iconBackground = tone(context, picked.soft, picked.strong);
    final iconColor = tone(context, picked.strong, picked.soft);

    return ActionTile(
      Icons.school_outlined,
      Mn.openings,
      Mn.openingsSub,
      () => push(context, const OpeningLibrary()),
      background: background,
      iconBackground: iconBackground,
      iconColor: iconColor,
    );
  }
}
