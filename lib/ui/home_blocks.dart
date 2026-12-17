// Эдгээр блокуудыг Body([ ... ]) эсвэл BlockGroup([ ... ]) дотор
// байрлуулна. Блокийн мөрийг зөөх, хуулах, // тавьж нуух боломжтой.
// Нэвтрэлт, Supabase, компьютерийн өргийг AppScope-оос авна.
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/device_store.dart';
import '../mn.dart';
import 'account.dart';
import 'app_colors.dart';
import 'app_scope.dart';
import 'common.dart';
import 'local_game.dart';
import 'offline_game.dart';
import 'online.dart';
import 'openings.dart';
import 'friends.dart';
import 'puzzles.dart';

/// Нэг үйлдлийг нүүрийн карт болон ямар ч хуудасны онлайн товч ашиглана.
void openOnline(BuildContext context) {
  final app = AppScope.of(context);
  if (app.loggedIn) {
    push(context, Lobby(app.db!));
    return;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(Mn.loginForOnline)));
  app.openTab(context, AppTab.profile);
}

// ───── БЛОК: Онлайн өргийн танилцуулга ─────
// Гарчиг, тайлбар, товч, морины зураг нь тусдаа виджет.
class QuickPlayCard extends StatelessWidget {
  const QuickPlayCard({super.key});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.selectionOf(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.strong,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          // Зүүн тал: гарчиг, тайлбар, өрсөлдөгч хайх товч.
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  Mn.quickPlay,
                  style: TextStyle(
                    color: AppColors.heroText,
                    fontSize: 28,
                    height: 1.1,
                    fontFamily: 'Noto Serif',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                gap,
                const Text(
                  Mn.quickPlayHelp,
                  style: TextStyle(color: AppColors.heroText),
                ),
                gap,
                MainButton(
                  Mn.find,
                  () => openOnline(context),
                  color: color.soft,
                  textColor: color.strong,
                ),
              ],
            ),
          ),
          // Баруун тал: нүүрийн морины зураг.
          Expanded(flex: 4, child: SvgPicture.asset('assets/hero.svg')),
        ],
      ),
    );
  }
}

// ───── БЛОК: Бүртгэлгүй хэрэглэгчийн тайлбар ─────
class GuestNote extends StatelessWidget {
  const GuestNote({super.key});

  @override
  Widget build(BuildContext context) {
    if (AppScope.of(context).uid != null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        Mn.guestHelp,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      ),
    );
  }
}

// ───── БЛОК: Нэвтрэх товч ─────
// Одоогийн дэлгэцээс профайл руу шилжүүлнэ. Цэсний дугаар хэрэггүй.
class LoginPrompt extends StatelessWidget {
  const LoginPrompt({super.key});

  @override
  Widget build(BuildContext context) => BlockGroup([
    const Text(Mn.loginForOnline),
    gap,
    MainButton(
      Mn.login,
      () => AppScope.of(context).openTab(context, AppTab.profile),
    ),
  ]);
}

// ───── БЛОК: Онлайн тоглох ─────
// Шинэ цэс эсвэл өөр дэлгэцэд const OnlineTile() гэж нэмнэ.
class OnlineTile extends StatelessWidget {
  const OnlineTile({super.key});

  @override
  Widget build(BuildContext context) => ActionTile(
    Icons.public,
    Mn.online,
    Mn.onlineSub,
    () => openOnline(context),
  );
}

// ───── БЛОК: Компьютертэй тоглох ─────
class ComputerTile extends StatelessWidget {
  const ComputerTile({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ActionTile(
      Icons.memory,
      Mn.offline,
      Mn.offlineSub,
      () => push(context, OfflineScreen(app.offline, app.db)),
    );
  }
}

// ───── БЛОК: Найзтайгаа тоглох ─────
class FriendTile extends StatelessWidget {
  const FriendTile({super.key});

  @override
  Widget build(BuildContext context) => ActionTile(
    Icons.people_alt_outlined,
    Mn.passPlay,
    Mn.passPlaySub,
    () => push(context, const LocalGameScreen()),
  );
}

// ───── БЛОК: Найзууд ─────
// Найз хайх, хүсэлт, найзын жагсаалт. Зочныг нэвтрэх хэсэг рүү оруулна.
class FriendsTile extends StatelessWidget {
  const FriendsTile({super.key});

  @override
  Widget build(BuildContext context) => ActionTile(
    Icons.group_add_outlined,
    Mn.friends,
    Mn.friendsSub,
    () => openFriends(context),
  );
}

// ───── БЛОК: Бодлогын хуудсыг нээх товч ─────
class PuzzleTile extends StatelessWidget {
  const PuzzleTile({super.key});

  @override
  Widget build(BuildContext context) => ActionTile(
    Icons.extension_outlined,
    Mn.puzzles,
    Mn.puzzleDesc,
    () => AppScope.of(context).openTab(context, AppTab.puzzle),
  );
}

// ───── БЛОК: Гарааны урхины жагсаалтыг нээх товч ─────
class OpeningsTile extends StatelessWidget {
  const OpeningsTile({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: deviceStore,
    builder: (context, _) {
      final lesson = nextLesson()?.lesson;
      return ActionTile(
        Icons.school_outlined,
        Mn.lessons,
        lesson == null || deviceStore.lastLesson == null
            ? Mn.openingsSub
            : '${Mn.continueAction}: ${lesson.title}',
        () => push(context, const OpeningLibrary()),
      );
    },
  );
}

// ───── БЛОК: Бодлого бодох хэсэг ─────
// Body дотор тавина. Нэвтэрсэн бол бодлого, зочин бол нэвтрэх товч гарна.
class PuzzleBlock extends StatelessWidget {
  const PuzzleBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return BlockGroup([
      const SectionHeading(Mn.puzzles),
      if (app.loggedIn)
        PuzzlePath(app.db!, key: ValueKey(app.uid))
      else ...[
        const Text(Mn.puzzleDesc),
        gap,
        const LoginPrompt(),
      ],
    ]);
  }
}

// ───── БЛОК: Профайл ─────
// Нэвтрэх форм эсвэл хэрэглэгчийн мэдээллийг өөрөө сонгож харуулна.
class ProfileBlock extends StatelessWidget {
  const ProfileBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return AccountPanel(app.db, key: ValueKey(app.uid));
  }
}
