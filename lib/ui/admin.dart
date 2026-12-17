// ╔══════════════════════════════════════════════════════════════════╗
// ║ admin.dart — админы удирдлагын хэсэг                             ║
// ║                                                                  ║
// ║ Самбар, Хүсэлтүүд, Хэрэглэгчид, Puzzle гэсэн 4 хуудастай.        ║
// ║ Хүсэлтүүдийн жагсаалт: lib/ui/membership.dart (PaymentInbox)     ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'app_menu.dart';
import 'common.dart';
import 'membership.dart';
import 'puzzle_editor.dart';

// ═════ ДЭЛГЭЦ: Админы үндсэн хүрээ ═════
/// Админ данс нэвтрэхэд тоглох хэсгийн оронд гарах тусдаа удирдлагын interface.
class AdminConsole extends StatefulWidget {
  final SupabaseClient db;
  const AdminConsole(this.db, {super.key});
  @override
  State<AdminConsole> createState() => _AdminConsoleState();
}

enum _AdminTab { dashboard, requests, users, puzzles }

class _AdminConsoleState extends State<AdminConsole> {
  // ───── БЛОК: Төлөв ─────
  _AdminTab tab = _AdminTab.dashboard;
  // Самбараас "Хүсэлтүүд" рүү шилжихэд жагсаалтыг шинээр ачаална.
  int inboxVersion = 0;

  void openRequests() => setState(() {
    tab = _AdminTab.requests;
    inboxVersion++;
  });

  // ───── БЛОК: Дээд мөр (лого, гарах) ─────
  AppBar _appBar() {
    // ӨНГӨ
    final background = Theme.of(context).colorScheme.surface;
    final iconColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return AppBar(
      backgroundColor: background,
      title: const BrandTitle(Mn.adminConsole),
      actions: [
        IconButton(
          tooltip: Mn.logout,
          color: iconColor,
          onPressed: () => widget.db.auth.signOut(),
          icon: const Icon(Icons.logout),
        ),
      ],
    );
  }

  // ───── БЛОК: Админы дэлгэцийг угсрах ─────
  @override
  Widget build(BuildContext context) {
    final db = widget.db;
    // Цэсийг зөөхдөө id, destination, content гуравтай блокийг бүтнээр нь зөөнө.
    final pages = [
      (
        id: _AdminTab.dashboard,
        destination: const NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          label: Mn.dashboard,
        ),
        content: _Dashboard(db, onOpenRequests: openRequests),
      ),
      (
        id: _AdminTab.requests,
        destination: const NavigationDestination(
          icon: Icon(Icons.workspace_premium_outlined),
          label: Mn.requests,
        ),
        content: Body([PaymentInbox(db, key: ValueKey(inboxVersion))]),
      ),
      (
        id: _AdminTab.users,
        destination: const NavigationDestination(
          icon: Icon(Icons.people_alt_outlined),
          label: Mn.users,
        ),
        content: _Members(db),
      ),
      (
        id: _AdminTab.puzzles,
        destination: const NavigationDestination(
          icon: Icon(Icons.extension_outlined),
          label: Mn.addPuzzleShort,
        ),
        content: PuzzleEditor(db), // lib/ui/puzzle_editor.dart
      ),
    ];
    final selectedIndex = pages.indexWhere((page) => page.id == tab);

    return AppPage(
      appBar: _appBar(),
      menu: AppMenu(
        place: AppLayout.adminMenu,
        selectedIndex: selectedIndex,
        onSelected: (index) => setState(() => tab = pages[index].id),
        destinations: [for (final page in pages) page.destination],
      ),
      body: IndexedStack(
        index: selectedIndex,
        children: [
          for (final page in pages)
            KeyedSubtree(key: ValueKey(page.id), child: page.content),
        ],
      ),
    );
  }
}

// ───── БЛОК: Тоон үзүүлэлтийн карт ─────
// Ж: StatCard(Icons.people, 'Хэрэглэгч', 5)
class StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Object? value; // null бол "—" гарна
  const StatCard(this.icon, this.label, this.value, {super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final background = colors.surfaceContainerLow;
    final iconColor = colors.primary;
    final valueColor = colors.onSurface;
    final labelColor = colors.onSurface;

    final text = Theme.of(context).textTheme;
    return Card(
      color: background,
      elevation: 0,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(height: 8),
            Text(
              '${value ?? '—'}',
              style: text.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: valueColor,
              ),
            ),
            Text(label, style: text.bodySmall?.copyWith(color: labelColor)),
          ],
        ),
      ),
    );
  }
}

// ═════ ХУУДАС 1: Самбар ═════
class _Dashboard extends StatefulWidget {
  final SupabaseClient db;
  final VoidCallback onOpenRequests;
  const _Dashboard(this.db, {required this.onOpenRequests});
  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends TaskState<_Dashboard> {
  Json? stats; // серверээс ирсэн тоонууд
  @override
  void initState() {
    super.initState();
    load();
  }

  // ───── БЛОК: Тоонуудыг серверээс унших ─────
  Future<void> load() => run(() async {
    final rows = await widget.db.rpc('admin_stats');
    stats = Json.from((rows as List).single as Map);
  });

  // ───── БЛОК: 4 тоон карт (2 баганаар) ─────
  // Картын байрыг солих бол StatCard мөрүүдийн дарааллыг соль.
  Widget _statGrid() => GridView(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      mainAxisExtent: 144, // картын өндөр
    ),
    children: [
      StatCard(Icons.people_alt_outlined, Mn.statUsers, stats?['users']),
      StatCard(Icons.workspace_premium, Mn.statPremium, stats?['premium']),
      StatCard(Icons.hourglass_top, Mn.statPending, stats?['pending']),
      StatCard(
        Icons.sports_esports_outlined,
        Mn.statGames,
        stats?['games_today'],
      ),
    ],
  );

  // ───── БЛОК: "Хүсэлтүүд (2)" товч ─────
  Widget _requestsButton() {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final buttonColor = colors.primary;
    final buttonText = colors.onPrimary;

    return MainButton(
      '${Mn.requests} (${stats!['pending']})',
      widget.onOpenRequests,
      icon: Icons.workspace_premium_outlined,
      color: buttonColor,
      textColor: buttonText,
    );
  }

  // ───── БЛОК: Хуудсыг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) {
    final email = widget.db.auth.currentUser?.email ?? '';
    return RefreshIndicator(
      onRefresh: load,
      child: Body([
        heading(context, Mn.dashboard),
        Text('${Mn.signedInAs}: $email'),
        gap,
        feedback,
        _statGrid(),
        gap,
        if ((stats?['pending'] ?? 0) > 0) _requestsButton(),
        LinkButton(Mn.checkStatus, busy ? null : load),
      ]),
    );
  }
}

// ───── БЛОК: Нэг хэрэглэгчийн карт ─────
class MemberCard extends StatelessWidget {
  final Json user;
  const MemberCard(this.user, {super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final background = colors.surfaceContainerLow;
    final iconColor = colors.onSurfaceVariant;
    final nameColor = colors.onSurface;
    final detailColor = colors.onSurfaceVariant;

    final u = user, isAdmin = user['is_admin'] == true;
    final details = [
      u['email'] ?? '',
      if (isAdmin) Mn.adminRole else '${Mn.rating} ${u['rating']}',
      if (membershipDate(u['premium_until']) case final until?)
        '${Mn.premiumShort} · ${billingDate(until.subtract(const Duration(microseconds: 1)))}',
    ];
    return Card(
      color: background,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          isAdmin ? Icons.admin_panel_settings_outlined : Icons.person_outline,
          color: iconColor,
        ),
        title: Text(u['username'] ?? '', style: TextStyle(color: nameColor)),
        subtitle: Text(
          details.join('\n'),
          style: TextStyle(color: detailColor),
        ),
        isThreeLine: true,
      ),
    );
  }
}

// ═════ ХУУДАС 3: Хэрэглэгчид ═════
class _Members extends StatefulWidget {
  final SupabaseClient db;
  const _Members(this.db);
  @override
  State<_Members> createState() => _MembersState();
}

class _MembersState extends TaskState<_Members> {
  List<Json> users = []; // уншсан хэрэглэгчид
  bool more = true; // цааш үлдсэн эсэх
  @override
  void initState() {
    super.initState();
    next();
  }

  // ───── БЛОК: Дараагийн 50 хэрэглэгчийг унших ─────
  Future<void> next() => run(() async {
    final data = List<Json>.from(
      await widget.db.rpc(
        'admin_members',
        params: {'page_offset': users.length},
      ),
    );
    users.addAll(data);
    more = data.length == 50;
  });

  Future<void> reload() async {
    users = [];
    await next();
  }

  // ───── БЛОК: Хуудсыг угсрах ─────
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: reload,
    child: Body([
      heading(context, Mn.users),
      feedback,
      for (final u in users) MemberCard(u),
      if (more) LinkButton(Mn.older, busy ? null : next),
    ]),
  );
}
