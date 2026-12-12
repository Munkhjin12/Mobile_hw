import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/position.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'common.dart';
import 'board.dart';
import 'practice.dart';

int remainingMs(Json g, String side, DateTime now) {
  final saved = g[side == 'w' ? 'white_ms' : 'black_ms'] as int;
  if (g['finished_at'] != null || g['turn'] != side) return saved;
  final elapsed = now
      .difference(DateTime.parse(g['turn_started_at']))
      .inMilliseconds;
  return (saved - elapsed.clamp(0, saved)).toInt();
}

String clockLabel(int ms) {
  final s = (ms + 999) ~/ 1000;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class Lobby extends StatefulWidget {
  final SupabaseClient db;
  const Lobby(this.db, {super.key});
  @override
  State<Lobby> createState() => _LobbyState();
}

class _LobbyState extends TaskState<Lobby> {
  int control = 300;
  bool seeking = false;
  Timer? timer;
  String? active;
  List<Json> history = [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => run(fetch);
  Future<void> fetch() async {
    final current = await widget.db
        .from('games')
        .select('id')
        .isFilter('finished_at', null)
        .limit(1);
    active = current.firstOrNull?['id'];
    history = await widget.db
        .from('games')
        .select('id,white_name,black_name,reason')
        .not('finished_at', 'is', null)
        .order('finished_at', ascending: false)
        .limit(50);
  }

  Future<void> join() => run(() async {
    final db = widget.db;
    final id = await db.rpc('join_queue', params: {'seconds': control});
    if (!mounted) {
      if (id == null) await db.rpc('leave_queue');
      return;
    }
    if (id != null) {
      seeking = false;
      timer?.cancel();
      timer = null;
      active = id;
      await push(context, OnlineGame(widget.db, id));
      if (mounted) await fetch();
    } else {
      seeking = true;
      timer ??= Timer.periodic(const Duration(seconds: 4), (_) => join());
    }
  });
  Future<void> leave() => run(() async {
    timer?.cancel();
    timer = null;
    final id = await widget.db.rpc('leave_queue');
    seeking = false;
    active = id;
  });
  @override
  void dispose() {
    timer?.cancel();
    if (seeking) {
      widget.db.rpc('leave_queue').then<void>((_) {}).catchError((Object _) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(Mn.online)),
    body: Body([
      heading(context, Mn.control),
      SegmentedButton<int>(
        segments: [
          for (final s in [180, 300, 600])
            ButtonSegment(value: s, label: Text('${s ~/ 60}+0')),
        ],
        selected: {control},
        onSelectionChanged: busy || seeking || active != null
            ? null
            : (v) => setState(() => control = v.first),
      ),
      gap,
      feedback,
      if (active != null)
        FilledButton(
          onPressed: busy
              ? null
              : () async {
                  await push(context, OnlineGame(widget.db, active!));
                  if (mounted) await load();
                },
          child: const Text(Mn.resume),
        )
      else if (seeking) ...[
        const Text(Mn.searching),
        gap,
        OutlinedButton(
          onPressed: busy ? null : leave,
          child: const Text(Mn.stop),
        ),
      ] else
        FilledButton(onPressed: busy ? null : join, child: const Text(Mn.find)),
      gap,
      heading(context, Mn.history),
      if (history.isEmpty) const Text(Mn.none),
      for (final g in history)
        ActionTile(
          Icons.history,
          "${g['white_name']} · ${g['black_name']}",
          Mn.reasons[g['reason']] ?? Mn.finished,
          () => push(context, OnlineGame(widget.db, g['id'])),
        ),
    ]),
  );
}

class OnlineGame extends StatefulWidget {
  final SupabaseClient db;
  final String id;
  const OnlineGame(this.db, this.id, {super.key});
  @override
  State<OnlineGame> createState() => _OnlineState();
}

class _OnlineState extends TaskState<OnlineGame> with WidgetsBindingObserver {
  Json? game;
  Position? pos;
  late final RealtimeChannel channel;
  Timer? polling, tick;
  Duration offset = Duration.zero;
  int sequence = 0;
  bool syncError = false, flipped = false;
  bool? wasDone;
  String? premove;
  DateTime? lastClaim;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    channel = widget.db
        .channel('game:${widget.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'games',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.id,
          ),
          callback: (_) => refresh(),
        )
        .onSystemEvents((event) {
          if (event['extension'] == 'postgres_changes' &&
              event['status'] == 'ok') {
            refresh();
          }
        })
        .subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) refresh();
        });
    refresh();
    polling = Timer.periodic(const Duration(seconds: 5), (_) => refresh());
    tick = Timer.periodic(
      const Duration(milliseconds: 400),
      (_) => updateClock(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final seq = ++sequence, before = DateTime.now();
    try {
      final s = await widget.db.rpc(
        'game_snapshot',
        params: {'gid': widget.id},
      );
      if (!mounted || seq != sequence) return;
      final g = Json.from(s['game']);
      final line = strings(s['line']);
      final board = pos == null || g['ply'] != game?['ply']
          ? Position.replay(line)
          : pos!;
      final middle = before.add(DateTime.now().difference(before) ~/ 2);
      final finished = g['finished_at'] != null;
      final announce = wasDone == false && finished;
      wasDone = finished;
      final uid = widget.db.auth.currentUser?.id;
      final side = g['white_id'] == uid ? 'w' : 'b';
      String? queued;
      if (premove != null && (finished || g['turn'] == side)) {
        // Ээлж ирлээ: хадгалсан premove хууль ёсны бол шууд илгээнэ, үгүй бол цуцална.
        final m = premove!;
        if (!finished && board.game.generate_moves().any((x) => uci(x) == m)) {
          queued = m;
        }
        premove = null;
      }
      setState(() {
        game = g;
        pos = board;
        syncError = false;
        offset = DateTime.parse(s['now']).difference(middle);
      });
      if (announce) announceResult(g);
      if (queued != null) await move(queued);
    } catch (_) {
      if (mounted && seq == sequence) setState(() => syncError = true);
    }
  }

  DateTime get now => DateTime.now().add(offset);
  void updateClock() {
    final g = game;
    if (g == null || g['finished_at'] != null) return;
    setState(() {});
    if (remainingMs(g, g['turn'], now) == 0 &&
        !busy &&
        (lastClaim == null ||
            DateTime.now().difference(lastClaim!).inSeconds >= 4)) {
      lastClaim = DateTime.now();
      action('timeout');
    }
  }

  Future<void> action(String name) => run(() async {
    await widget.db.rpc(
      'game_action',
      params: {'gid': widget.id, 'action': name},
    );
    await refresh();
  });
  Future<void> move(String raw) => run(() async {
    try {
      await widget.db.functions.invoke(
        'play-move',
        body: {'gid': widget.id, 'uci': raw, 'ply': game!['ply']},
      );
    } finally {
      await refresh();
    }
  });
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    polling?.cancel();
    tick?.cancel();
    widget.db.removeChannel(channel);
    super.dispose();
  }

  void announceResult(Json g) {
    final uid = widget.db.auth.currentUser?.id;
    final side = g['white_id'] == uid ? 'w' : 'b';
    final delta = g['rating_delta'] as int?;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final analyze = await showResult(
        context,
        title: g['winner'] == null
            ? Mn.draw
            : g['winner'] == side
            ? Mn.won
            : Mn.lost,
        reason: Mn.reasons[g['reason']] ?? '',
        delta: delta == null ? null : (side == 'w' ? delta : -delta),
        rated: true,
        primary: Mn.analyze,
        secondary: Mn.close,
      );
      if (analyze == true && mounted && pos != null) {
        await openAnalysis(context, widget.db, pos!.line);
      }
    });
  }

  Widget player(Json g, String side) => PlayerStrip(
    name: g[side == 'w' ? 'white_name' : 'black_name'],
    rating: g[side == 'w' ? 'white_rating' : 'black_rating'] as int?,
    detail: side == 'w' ? Mn.white : Mn.black,
    white: side == 'w',
    active: g['finished_at'] == null && g['turn'] == side,
    clock: clockLabel(remainingMs(g, side, now)),
  );
  @override
  Widget build(BuildContext context) {
    final g = game,
        p = pos,
        uid = widget.db.auth.currentUser?.id,
        side = g?['white_id'] == uid ? 'w' : 'b';
    final done = g?['finished_at'] != null, myTurn = g?['turn'] == side;
    return Scaffold(
      appBar: AppBar(title: const Text(Mn.online)),
      body: Body(flush: true, [
        if (syncError)
          inset(TextButton(onPressed: refresh, child: const Text(Mn.tryAgain))),
        inset(feedback),
        if (g == null || p == null)
          inset(const Text(Mn.clockSync))
        else ...[
          inset(player(g, side == 'w' ? 'b' : 'w')),
          const SizedBox(height: 10),
          MoveStrip(p),
          Board(
            p,
            black: (side == 'b') != flipped,
            onMove: !done && myTurn && !busy ? move : null,
            premoveSide: side,
            premove: premove,
            onPremove: !done && !myTurn
                ? (m) => setState(() => premove = m)
                : null,
          ),
          const SizedBox(height: 10),
          inset(player(g, side)),
          const SizedBox(height: 8),
          inset(
            Text(
              done
                  ? "${g['winner'] == null ? Mn.draw : (g['winner'] == side ? Mn.won : Mn.lost)} · ${Mn.reasons[g['reason']]}"
                  : myTurn
                  ? Mn.turn
                  : premove != null
                  ? '${Mn.premoveSet}: ${premove!.substring(0, 2)}–${premove!.substring(2, 4)}'
                  : '${Mn.waiting} · ${Mn.premoveHint}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (!done && g['draw_from'] != null && g['draw_from'] != uid)
            inset(
              Row(
                children: [
                  const Expanded(child: Text(Mn.drawRequest)),
                  TextButton(
                    onPressed: busy ? null : () => action('accept'),
                    child: const Text(Mn.accept),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => action('decline'),
                    child: const Text(Mn.decline),
                  ),
                ],
              ),
            ),
          inset(
            GameActionBar([
              GameAction(
                Icons.flag_outlined,
                Mn.resign,
                done || busy
                    ? null
                    : () async {
                        if (await confirm(
                              context,
                              Mn.resignConfirm,
                              Mn.resign,
                            ) &&
                            mounted) {
                          await action('resign');
                        }
                      },
              ),
              GameAction(
                Icons.handshake_outlined,
                g['draw_from'] == null ? Mn.offer : Mn.offered,
                done || busy || g['draw_from'] != null
                    ? null
                    : () => action('offer'),
              ),
              GameAction(
                Icons.swap_vert,
                Mn.flipBoard,
                () => setState(() => flipped = !flipped),
              ),
            ]),
          ),
          if (done) inset(AnalyzeButton(widget.db, p.line)),
        ],
      ]),
    );
  }
}
