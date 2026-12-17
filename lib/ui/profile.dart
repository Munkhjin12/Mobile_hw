// ╔══════════════════════════════════════════════════════════════════╗
// ║ profile.dart — нэвтэрсэн хэрэглэгчийн профайл                    ║
// ║                                                                  ║
// ║ ProfilePanel: толгой, найзууд, Premium, ахиц, өргийн түүх        ║
// ║ PlayerHeader: нэр, рейтинг, ID. Найзын профайлд мөн ашиглана.    ║
// ║ GameHistoryScreen: бүх дууссан өрөг                              ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../data/device_store.dart';
import '../i18n/openings_mn.dart';
import '../mn.dart';
import 'app_colors.dart';
import 'app_scope.dart';
import 'common.dart';
import 'friends.dart';
import 'home_blocks.dart';
import 'membership.dart';
import 'online.dart';
import 'openings.dart';
import 'settings.dart';

// ───── БЛОК: Аватар (нэрийн эхний үсэг) ─────
class PlayerAvatar extends StatelessWidget {
  final String name;
  final double radius;
  const PlayerAvatar(this.name, {this.radius = 22, super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.tileIconBackground(context),
      foregroundColor: AppColors.tileIcon(context),
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: TextStyle(fontSize: radius * 0.9, fontWeight: FontWeight.bold),
      ),
    ),
  );
}

// ───── БЛОК: Тоглогчийн ID-г "K7M2 QX9P" хэлбэрт оруулах ─────
String showCode(String code) =>
    code.length == 8 ? '${code.substring(0, 4)} ${code.substring(4)}' : code;

// ───── БЛОК: Профайлын толгой ─────
// Нийтэд харагдах гурван мэдээлэл: нэр, рейтинг, тоглогчийн ID.
class PlayerHeader extends StatelessWidget {
  final String name, code;
  final int rating;
  final bool premium;
  const PlayerHeader({
    required this.name,
    required this.code,
    required this.rating,
    this.premium = false,
    super.key,
  });

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(Mn.idCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InfoCard([
      Row(
        children: [
          PlayerAvatar(name, radius: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text('${Mn.rating} $rating', style: text.titleMedium),
                if (premium)
                  Row(
                    children: [
                      Icon(
                        Icons.workspace_premium,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 4),
                      const Text(Mn.premiumShort),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      const Divider(height: 1),
      Row(
        children: [
          Expanded(child: Text('${Mn.playerId}: ${showCode(code)}')),
          IconButton(
            tooltip: Mn.copyId,
            onPressed: () => _copy(context),
            icon: const Icon(Icons.copy_outlined, size: 20),
          ),
        ],
      ),
    ]);
  }
}

// ───── БЛОК: Тохиргоо нээх мөр ─────
class SettingsTile extends StatelessWidget {
  const SettingsTile({super.key});
  @override
  Widget build(BuildContext context) => ActionTile(
    Icons.settings_outlined,
    Mn.settings,
    Mn.settingsSub,
    () => push(context, SettingsScreen(AppScope.of(context).db)),
  );
}

// ───── БЛОК: Хичээлийн ахиц (энэ төхөөрөмж дээрх) ─────
class LessonProgress extends StatelessWidget {
  const LessonProgress({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: deviceStore,
    builder: (context, _) =>
        InfoCard(onTap: () => push(context, const OpeningLibrary()), [
          ProgressRow(
            Mn.lessons,
            openingLessons.where(lessonFinished).length,
            openingLessons.length,
          ),
        ]),
  );
}

// ═════ БЛОК: Нэвтэрсэн хэрэглэгчийн хэсэг ═════
class ProfilePanel extends StatefulWidget {
  final SupabaseClient db;
  const ProfilePanel(this.db, {super.key});
  @override
  State<ProfilePanel> createState() => _ProfilePanelState();
}

class _ProfilePanelState extends TaskState<ProfilePanel> with ReloadOnTab {
  // ───── БЛОК: Төлөв (бүгд серверээс) ─────
  Json? profile; // өөрийн profiles мөр
  DateTime? until; // Premium дуусах хугацаа
  bool pending = false; // Premium хүсэлт хүлээгдэж байгаа эсэх
  int solved = 0, puzzles = 0; // бодлогын ахиц
  List<Json> friends = [], games = [];

  bool get premium => until?.isAfter(DateTime.now()) == true;

  @override
  AppTab get tab => AppTab.profile;

  // ───── БЛОК: Мэдээллийг зэрэг унших ─────
  @override
  Future<void> load() => run(() async {
    final db = widget.db, user = db.auth.currentUser;
    if (user == null) return;
    profile = await db
        .from('profiles')
        .select('username,rating,player_code')
        .eq('id', user.id)
        .single();
    final [
      paid,
      requests,
      path,
      people,
      finished,
    ] = await Future.wait<dynamic>([
      db.rpc('paid_until'),
      db
          .from('payment_requests')
          .select('status')
          .eq('status', 'pending')
          .limit(1),
      db.rpc('puzzle_path'),
      db.rpc('friend_list'),
      db
          .from('games')
          .select(gameColumns)
          .not('finished_at', 'is', null)
          .order('finished_at', ascending: false)
          .limit(5),
    ]);
    until = membershipDate(paid);
    pending = (requests as List).isNotEmpty;
    final items = path['items'] as List;
    puzzles = items.length;
    solved = items.where((p) => p['state'] == 'solved').length;
    friends = List<Json>.from(people);
    games = List<Json>.from(finished);
  });

  // ───── БЛОК: Дэлгэц нээгээд буцахад шинэчлэх ─────
  Future<void> open(Widget screen) async {
    await push(context, screen);
    if (mounted) await load();
  }

  // ───── БЛОК: Найзууд ─────
  Widget _friendsTile() {
    final count = friends.where((f) => f['relation'] == 'friend').length;
    final waiting = friends.where((f) => f['relation'] == 'incoming').length;
    return ActionTile(
      Icons.group_outlined,
      Mn.friends,
      [
        '$count ${Mn.friendCount}',
        if (waiting > 0) '$waiting ${Mn.requestCount}',
      ].join(' · '),
      () => open(FriendsScreen(widget.db)),
    );
  }

  // ───── БЛОК: Premium ─────
  Widget _premiumTile() => ActionTile(
    Icons.workspace_premium_outlined,
    premium ? Mn.paidActive : Mn.premium,
    premium
        ? '${Mn.validThrough} ${billingDate(until!.subtract(const Duration(microseconds: 1)))}'
        : pending
        ? Mn.paymentPending
        : Mn.premiumSub,
    () => open(MembershipScreen(widget.db)),
  );

  // ───── БЛОК: Бодлогын ахиц ─────
  Widget _puzzleProgress() => InfoCard(
    onTap: () => AppScope.of(context).openTab(context, AppTab.puzzle),
    [ProgressRow(Mn.puzzles, solved, puzzles)],
  );

  // ───── БЛОК: Өргийн түүх ─────
  List<Widget> _history() => [
    const SectionHeading(Mn.gameHistory),
    if (games.isEmpty) ...[
      const Text(Mn.noGames),
      gap,
      SecondButton(Mn.online, () => openOnline(context), icon: Icons.public),
    ] else ...[
      for (final g in games) GameTile(widget.db, g),
      LinkButton(Mn.allGames, () => open(GameHistoryScreen(widget.db))),
    ],
  ];

  // ───── БЛОК: Хэсгийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) {
    final p = profile;
    return BlockGroup([
      const SectionHeading(Mn.profile),
      feedback,
      if (error != null && !busy) ...[SecondButton(Mn.retry, load), gap],
      if (p != null) ...[
        PlayerHeader(
          name: p['username'],
          code: p['player_code'],
          rating: p['rating'],
          premium: premium,
        ),
        _friendsTile(),
        _premiumTile(),
      ],
      const SettingsTile(),
      const SectionHeading(Mn.progress),
      if (p != null) _puzzleProgress(),
      const LessonProgress(),
      if (p != null) ..._history(),
    ]);
  }
}

// ═════ ДЭЛГЭЦ: Бүх дууссан өрөг ═════
class GameHistoryScreen extends StatefulWidget {
  final SupabaseClient db;
  const GameHistoryScreen(this.db, {super.key});
  @override
  State<GameHistoryScreen> createState() => _GameHistoryState();
}

class _GameHistoryState extends TaskState<GameHistoryScreen> {
  static const pageSize = 20;
  List<Json> games = [];
  bool more = true;

  @override
  void initState() {
    super.initState();
    next();
  }

  // ───── БЛОК: Дараагийн 20 өргийг унших ─────
  Future<void> next() => run(() async {
    final rows = await widget.db
        .from('games')
        .select(gameColumns)
        .not('finished_at', 'is', null)
        .order('finished_at', ascending: false)
        .order('id')
        .range(games.length, games.length + pageSize - 1);
    games.addAll(rows);
    more = rows.length == pageSize;
  });

  @override
  Widget build(BuildContext context) => AppPage(
    gradient: true,
    appBar: AppBar(title: const Text(Mn.gameHistory)),
    body: Body([
      for (final g in games) GameTile(widget.db, g),
      feedback,
      if (games.isEmpty && !busy && error == null) const Text(Mn.noGames),
      if (error != null)
        SecondButton(Mn.retry, next)
      else if (more)
        LinkButton(Mn.older, busy ? null : next),
    ]),
  );
}
