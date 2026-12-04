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
  bool syncError = false;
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
      setState(() {
        game = g;
        pos = board;
        syncError = false;
        offset = DateTime.parse(s['now']).difference(middle);
      });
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

  Widget player(Json g, String side) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: Text(
          g[side == 'w' ? 'white_name' : 'black_name'],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      Text(
        clockLabel(remainingMs(g, side, now)),
        style: const TextStyle(
          fontSize: 23,
          fontFamily: 'monospace',
          fontWeight: FontWeight.bold,
        ),
      ),
    ],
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
      body: Body([
        if (syncError)
          TextButton(onPressed: refresh, child: const Text(Mn.tryAgain)),
        feedback,
        if (g == null || p == null)
          const Text(Mn.clockSync)
        else ...[
          player(g, side == 'w' ? 'b' : 'w'),
          gap,
          Board(
            p,
            black: side == 'b',
            onMove: !done && myTurn && !busy ? move : null,
          ),
          gap,
          player(g, side),
          gap,
          Text(
            done
                ? "${g['winner'] == null ? Mn.draw : (g['winner'] == side ? Mn.won : Mn.lost)} · ${Mn.reasons[g['reason']]}"
                : myTurn
                ? Mn.turn
                : Mn.waiting,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          gap,
          if (done)
            AnalyzeButton(widget.db, p.line)
          else ...[
            if (g['draw_from'] != null && g['draw_from'] != uid) ...[
              const Text(Mn.drawRequest),
              Wrap(
                children: [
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
            ] else
              OutlinedButton(
                onPressed: busy || g['draw_from'] != null
                    ? null
                    : () => action('offer'),
                child: Text(g['draw_from'] == null ? Mn.offer : Mn.offered),
              ),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (await confirm(context, Mn.resignConfirm, Mn.resign) &&
                          mounted) {
                        await action('resign');
                      }
                    },
              child: const Text(Mn.resign),
            ),
          ],
          MoveSummary(p),
        ],
      ]),
    );
  }
}
