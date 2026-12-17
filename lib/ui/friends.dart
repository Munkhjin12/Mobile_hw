// ╔══════════════════════════════════════════════════════════════════╗
// ║ friends.dart — найз хайх, хүсэлт, найзын жагсаалт                ║
// ║                                                                  ║
// ║ FriendsScreen: хайлт, ирсэн ба илгээсэн хүсэлт, найзууд          ║
// ║ FriendProfile: нийтэд харагдах нэр, рейтинг, тоглогчийн ID       ║
// ║ Эрх, давхар хүсэлтийг сервер шалгана (010_friends.sql)           ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'app_colors.dart';
import 'app_scope.dart';
import 'common.dart';
import 'friend_match.dart';
import 'profile.dart';

/// Найзуудын дэлгэцийг хаанаас ч нээнэ. Зочныг нэвтрэх хэсэг рүү оруулна.
void openFriends(BuildContext context) {
  final app = AppScope.of(context);
  if (app.loggedIn) {
    push(context, FriendsScreen(app.db!));
    return;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(Mn.loginForFriends)));
  app.openTab(context, AppTab.profile);
}

// ───── БЛОК: Нэг тоглогчийн мөр ─────
// Доор нь actions товчнууд орно. Ж: PlayerRow(user, [MainButton(...)])
class PlayerRow extends StatelessWidget {
  final Json player; // username, player_code, rating
  final List<Widget> actions;
  final VoidCallback? onTap;
  const PlayerRow(this.player, this.actions, {this.onTap, super.key});
  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: AppColors.tileBackground(context),
    margin: const EdgeInsets.only(bottom: 10),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: BlockGroup([
          Row(
            children: [
              PlayerAvatar(player['username']),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player['username'],
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${Mn.rating} ${player['rating']} · ID ${showCode(player['player_code'])}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (onTap != null) const Icon(Icons.chevron_right),
            ],
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            ),
          ],
        ]),
      ),
    ),
  );
}

// ═════ ДЭЛГЭЦ 1: Найзууд ═════
class FriendsScreen extends StatefulWidget {
  final SupabaseClient db;
  const FriendsScreen(this.db, {super.key});
  @override
  State<FriendsScreen> createState() => _FriendsState();
}

class _FriendsState extends TaskState<FriendsScreen> {
  // ───── БЛОК: Төлөв ─────
  final query = TextEditingController();
  bool byCode = true; // ID-аар эсвэл нэрээр хайх
  List<Json>? found; // хайлтын үр дүн, хайгаагүй бол null
  List<Json>? people; // миний найз ба хүсэлтүүд

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  // ───── БЛОК: Жагсаалтыг серверээс унших ─────
  Future<void> fetch() async =>
      people = List<Json>.from(await widget.db.rpc('friend_list'));
  Future<void> load() => run(fetch);

  List<Json> having(String relation) => [
    for (final p in people ?? const <Json>[])
      if (p['relation'] == relation) p,
  ];

  // ───── БЛОК: Хайх ─────
  Future<void> search() => run(() async {
    final text = query.text.trim();
    found = null;
    final code = text.replaceAll(RegExp('[^A-Za-z0-9]'), '');
    if (byCode ? code.length != 8 : text.length < 2 || text.length > 24) {
      error = byCode ? Mn.idHelp : Mn.nameHelp;
      return;
    }
    found = List<Json>.from(
      await widget.db.rpc(
        'find_players',
        params: {'query': text, 'by_code': byCode},
      ),
    );
  });

  // ───── БЛОК: Хүсэлтийн үйлдлүүд ─────
  // Алдаа гарсан ч жагсаалтыг шинэчилж, бодит төлөвийг харуулна.
  Future<void> act(String rpc, Json player, [Json extra = const {}]) =>
      run(() async {
        try {
          final result = await widget.db.rpc(
            rpc,
            params: {'code': player['player_code'], ...extra},
          );
          if (rpc == 'friend_request' && mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    result == 'accepted' ? Mn.nowFriends : Mn.requestSent,
                  ),
                ),
              );
          }
        } finally {
          await fetch();
        }
      });

  // ───── БЛОК: Төлөвт тохирох товчнууд ─────
  List<Widget> _actions(Json player) {
    final relation = people
        ?.where((p) => p['player_code'] == player['player_code'])
        .firstOrNull?['relation'];
    VoidCallback? tap(String rpc, [Json extra = const {}]) =>
        busy ? null : () => act(rpc, player, extra);
    return switch (relation) {
      'friend' => [
        const Chip(
          avatar: Icon(Icons.check, size: 18),
          label: Text(Mn.isFriend),
        ),
      ],
      'incoming' => [
        MainButton(Mn.accept, tap('friend_respond', {'accept': true})),
        SecondButton(Mn.decline, tap('friend_respond', {'accept': false})),
      ],
      'outgoing' => [
        const Chip(
          avatar: Icon(Icons.hourglass_top, size: 18),
          label: Text(Mn.pendingRequest),
        ),
        SecondButton(Mn.cancelRequest, tap('friend_cancel')),
      ],
      _ => [
        MainButton(
          Mn.sendRequest,
          people == null ? null : tap('friend_request'),
          icon: Icons.person_add_alt,
        ),
      ],
    };
  }

  // ───── БЛОК: Найз хайх ─────
  Widget _search() => InfoCard([
    Text(Mn.findFriend, style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 12),
    ChoiceBar<bool>(
      const {true: Mn.byId, false: Mn.byName},
      byCode,
      busy
          ? null
          : (v) => setState(() {
              byCode = v;
              found = null;
              error = null;
              query.clear();
            }),
    ),
    gap,
    TextField(
      controller: query,
      autocorrect: false,
      textCapitalization: byCode
          ? TextCapitalization.characters
          : TextCapitalization.none,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => search(),
      decoration: InputDecoration(
        labelText: byCode ? Mn.playerId : Mn.username,
        helperText: byCode ? Mn.idHelp : Mn.nameHelp,
        helperMaxLines: 2,
        prefixIcon: const Icon(Icons.search),
      ),
    ),
    gap,
    MainButton(Mn.search, busy ? null : search, icon: Icons.search),
    if (found case final rows?) ...[
      gap,
      if (rows.isEmpty) const Text(Mn.notFound),
      for (final p in rows) PlayerRow(p, _actions(p)),
    ],
  ]);

  // ───── БЛОК: Найзын жагсаалт ─────
  List<Widget> _friends() {
    final friends = having('friend');
    return [
      SectionHeading('${Mn.friends} (${friends.length})'),
      if (friends.isEmpty) const Text(Mn.noFriends),
      for (final f in friends)
        PlayerRow(
          f,
          [PlayFriendButton(widget.db, f)],
          onTap: () async {
            await push(context, FriendProfile(widget.db, f));
            if (mounted) await load();
          },
        ),
    ];
  }

  // ───── БЛОК: Хүсэлтийн хэсэг (хоосон бол харагдахгүй) ─────
  List<Widget> _requests(String title, String relation) {
    final rows = having(relation);
    return [
      if (rows.isNotEmpty) SectionHeading('$title (${rows.length})'),
      for (final p in rows) PlayerRow(p, _actions(p)),
    ];
  }

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) => AppPage(
    gradient: true,
    appBar: AppBar(title: const Text(Mn.friends)),
    body: RefreshIndicator(
      onRefresh: load,
      child: Body([
        feedback,
        if (people == null && !busy) SecondButton(Mn.retry, load),
        ..._requests(Mn.incoming, 'incoming'),
        _search(),
        ..._requests(Mn.outgoing, 'outgoing'),
        if (people != null) ..._friends(),
      ]),
    ),
  );
}

// ═════ ДЭЛГЭЦ 2: Найзын товч профайл ═════
class FriendProfile extends StatefulWidget {
  final SupabaseClient db;
  final Json friend;
  const FriendProfile(this.db, this.friend, {super.key});
  @override
  State<FriendProfile> createState() => _FriendProfileState();
}

class _FriendProfileState extends TaskState<FriendProfile> {
  Future<void> remove() async {
    if (!await confirm(context, Mn.removeFriendConfirm, Mn.removeFriend)) {
      return;
    }
    await run(() async {
      await widget.db.rpc(
        'friend_remove',
        params: {'code': widget.friend['player_code']},
      );
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.friend;
    return AppPage(
      gradient: true,
      appBar: AppBar(title: const Text(Mn.profile)),
      body: Body([
        PlayerHeader(
          name: f['username'],
          code: f['player_code'],
          rating: f['rating'],
        ),
        feedback,
        PlayFriendButton(widget.db, f),
        const SizedBox(height: 8),
        SecondButton(
          Mn.removeFriend,
          busy ? null : remove,
          icon: Icons.person_remove_outlined,
        ),
      ]),
    );
  }
}
