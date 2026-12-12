import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/position.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'common.dart';
import 'membership.dart';

/// Админ данс нэвтрэхэд тоглох хэсгийн оронд гарах тусдаа удирдлагын interface.
class AdminConsole extends StatefulWidget {
  final SupabaseClient db;
  final VoidCallback onToggleTheme;
  const AdminConsole(this.db, {required this.onToggleTheme, super.key});
  @override
  State<AdminConsole> createState() => _AdminConsoleState();
}

class _AdminConsoleState extends State<AdminConsole> {
  int tab = 0;
  // Самбараас "Хүсэлтүүд" рүү шилжихэд жагсаалтыг шинээр ачаална.
  int inboxVersion = 0;

  @override
  Widget build(BuildContext context) {
    final db = widget.db;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/icon.png', width: 32, height: 32),
            ),
            const SizedBox(width: 9),
            const Text(
              Mn.adminConsole,
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: Mn.theme,
            onPressed: widget.onToggleTheme,
            icon: Icon(
              dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            tooltip: Mn.logout,
            onPressed: () => db.auth.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: tab,
        children: [
          _Dashboard(
            db,
            onOpenRequests: () => setState(() {
              tab = 1;
              inboxVersion++;
            }),
          ),
          Body([PaymentInbox(db, key: ValueKey(inboxVersion))]),
          _Members(db),
          _AddPuzzle(db),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (n) => setState(() => tab = n),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: Mn.dashboard,
          ),
          NavigationDestination(
            icon: Icon(Icons.workspace_premium_outlined),
            label: Mn.requests,
          ),
          NavigationDestination(
            icon: Icon(Icons.people_alt_outlined),
            label: Mn.users,
          ),
          NavigationDestination(
            icon: Icon(Icons.extension_outlined),
            label: Mn.puzzle,
          ),
        ],
      ),
    );
  }
}

class _Dashboard extends StatefulWidget {
  final SupabaseClient db;
  final VoidCallback onOpenRequests;
  const _Dashboard(this.db, {required this.onOpenRequests});
  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends TaskState<_Dashboard> {
  Json? stats;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => run(() async {
    final rows = await widget.db.rpc('admin_stats');
    stats = Json.from((rows as List).single as Map);
  });

  Widget tile(IconData icon, String label, Object? value) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colors.primary),
            const SizedBox(height: 8),
            Text(
              '${value ?? '—'}',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final email = widget.db.auth.currentUser?.email ?? '';
    return RefreshIndicator(
      onRefresh: load,
      child: Body([
        heading(context, Mn.dashboard),
        Text('${Mn.signedInAs}: $email'),
        gap,
        feedback,
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.5,
          children: [
            tile(Icons.people_alt_outlined, Mn.statUsers, s?['users']),
            tile(Icons.workspace_premium, Mn.statPremium, s?['premium']),
            tile(Icons.hourglass_top, Mn.statPending, s?['pending']),
            tile(
              Icons.sports_esports_outlined,
              Mn.statGames,
              s?['games_today'],
            ),
          ],
        ),
        gap,
        if ((s?['pending'] ?? 0) > 0)
          FilledButton.icon(
            onPressed: widget.onOpenRequests,
            icon: const Icon(Icons.workspace_premium_outlined),
            label: Text('${Mn.requests} (${s!['pending']})'),
          ),
        TextButton(
          onPressed: busy ? null : load,
          child: const Text(Mn.checkStatus),
        ),
      ]),
    );
  }
}

class _Members extends StatefulWidget {
  final SupabaseClient db;
  const _Members(this.db);
  @override
  State<_Members> createState() => _MembersState();
}

class _MembersState extends TaskState<_Members> {
  List<Json> users = [];
  bool more = true;
  @override
  void initState() {
    super.initState();
    next();
  }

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

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: reload,
    child: Body([
      heading(context, Mn.users),
      feedback,
      for (final u in users)
        Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Icon(
              u['is_admin'] == true
                  ? Icons.admin_panel_settings_outlined
                  : Icons.person_outline,
            ),
            title: Text(u['username'] ?? ''),
            subtitle: Text(
              [
                u['email'] ?? '',
                if (u['is_admin'] == true)
                  Mn.adminRole
                else
                  '${Mn.rating} ${u['rating']}',
                if (membershipDate(u['premium_until']) case final until?)
                  '${Mn.premiumShort} · ${billingDate(until.subtract(const Duration(microseconds: 1)))}',
              ].join('\n'),
            ),
            isThreeLine: true,
          ),
        ),
      if (more)
        TextButton(onPressed: busy ? null : next, child: const Text(Mn.older)),
    ]),
  );
}

class _AddPuzzle extends StatefulWidget {
  final SupabaseClient db;
  const _AddPuzzle(this.db);
  @override
  State<_AddPuzzle> createState() => _AddPuzzleState();
}

class _AddPuzzleState extends TaskState<_AddPuzzle> {
  final fields = List.generate(4, (_) => TextEditingController());
  bool saved = false;

  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> add() => run(() async {
    saved = false;
    final fen = fields[0].text.trim(),
        seq = fields[1].text.trim().split(RegExp(r'\s+')),
        rating = int.tryParse(fields[2].text);
    if (seq.length < 2 || seq.length.isOdd || rating == null || rating < 0) {
      throw const FormatException();
    }
    Position.replay(seq, fen);
    await widget.db.rpc(
      'admin_add_puzzle',
      params: {
        'position_fen': fen,
        'line': seq,
        'difficulty': rating,
        'tags': fields[3].text
            .split(RegExp(r'[,\s]+'))
            .where((s) => s.isNotEmpty)
            .toList(),
      },
    );
    if (mounted) {
      for (final f in fields) {
        f.clear();
      }
      saved = true;
    }
  });

  @override
  Widget build(BuildContext context) => Body([
    heading(context, Mn.addPuzzle),
    const Text(Mn.adminHelp),
    for (var i = 0; i < 4; i++) ...[
      gap,
      TextField(
        controller: fields[i],
        decoration: InputDecoration(
          labelText: [Mn.fen, Mn.sequence, Mn.rating, Mn.themes][i],
        ),
      ),
    ],
    gap,
    feedback,
    if (saved) const Text(Mn.saved),
    FilledButton(onPressed: busy ? null : add, child: const Text(Mn.addPuzzle)),
  ]);
}
