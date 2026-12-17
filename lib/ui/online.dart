// ╔══════════════════════════════════════════════════════════════════╗
// ║ online.dart — онлайн тоглоомын өрөө (Lobby) ба онлайн өрөг       ║
// ║                                                                  ║
// ║ Lobby: хугацаа сонгох, өрсөлдөгч хайх, дууссан өргүүд.           ║
// ║ OnlineGame: хоёр хүний өрөг. Нүүдлийг сервер шалгаж хадгална.    ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/position.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'common.dart';
import 'board.dart';
import 'membership.dart' show billingDate;
import 'practice.dart';

// ───── БЛОК: Цагийн тооцоо ─────
/// [side] талд үлдсэн хугацаа, миллисекундээр.
int remainingMs(Json g, String side, DateTime now) {
  final saved = g[side == 'w' ? 'white_ms' : 'black_ms'] as int;
  if (g['finished_at'] != null || g['turn'] != side) return saved;
  final elapsed = now
      .difference(DateTime.parse(g['turn_started_at']))
      .inMilliseconds;
  return (saved - elapsed.clamp(0, saved)).toInt();
}

/// Миллисекундийг "4:59" хэлбэрт оруулна.
String clockLabel(int ms) {
  final s = (ms + 999) ~/ 1000;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

// ───── БЛОК: Хугацаа сонгох (3, 5, 10 минут) ─────
// onChanged нь null бол сонголт идэвхгүй. Өнгө: common.dart, ChoiceBar.
class TimePicker extends StatelessWidget {
  final int seconds;
  final ValueChanged<int>? onChanged;
  const TimePicker(this.seconds, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => ChoiceBar(
    {
      for (final s in [180, 300, 600]) s: '${s ~/ 60}+0',
    },
    seconds,
    onChanged,
  );
}

// ───── БЛОК: Нэг дууссан өргийн мөр (үр дүн, огноо, өрсөлдөгч) ─────
/// Жагсаалтад хэрэгтэй games хүснэгтийн баганууд.
const gameColumns =
    'id,white_id,black_id,white_name,black_name,white_rating,black_rating,'
    'reason,winner,rating_delta,finished_at';

class GameTile extends StatelessWidget {
  final SupabaseClient db;
  final Json game;
  const GameTile(this.db, this.game, {super.key});
  @override
  Widget build(BuildContext context) {
    final g = game;
    final white = g['white_id'] == db.auth.currentUser?.id;
    final rival = white ? 'black' : 'white';
    final won = g['winner'] == (white ? 'w' : 'b');
    final draw = g['winner'] == null;
    final change = g['rating_delta'] as int?;
    final mine = change == null ? null : (white ? change : -change);
    final rating = g['${rival}_rating'];
    final finished = DateTime.tryParse('${g['finished_at']}')?.toLocal();
    return ActionTile(
      draw
          ? Icons.handshake_outlined
          : won
          ? Icons.emoji_events_outlined
          : Icons.flag_outlined,
      '${g['${rival}_name']}${rating == null ? '' : ' ($rating)'}',
      [
        '${draw
            ? Mn.draw
            : won
            ? Mn.resultWon
            : Mn.resultLost}${mine == null ? '' : ' ${mine < 0 ? '−${-mine}' : '+$mine'}'}',
        Mn.reasons[g['reason']] ?? Mn.finished,
        if (finished != null) billingDate(finished),
      ].join(' · '),
      () => push(context, OnlineGame(db, g['id'])),
    );
  }
}

// ───── БЛОК: Дууссан өргүүдийн жагсаалт ─────
// Мөр дээр дарахад тухайн өрөг нээгдэнэ.
class GameHistory extends StatelessWidget {
  final SupabaseClient db;
  final List<Json> games;
  const GameHistory(this.db, this.games, {super.key});
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(context, Mn.history),
        if (games.isEmpty) const Text(Mn.none),
        for (final g in games) GameTile(db, g),
      ],
    );
  }
}

// ═════ ДЭЛГЭЦ 1: Онлайн тоглоомын өрөө ═════
class Lobby extends StatefulWidget {
  final SupabaseClient db;
  const Lobby(this.db, {super.key});
  @override
  State<Lobby> createState() => _LobbyState();
}

class _LobbyState extends TaskState<Lobby> {
  // ───── БЛОК: Төлөв ─────
  int control = 300; // сонгосон хугацаа, секундээр
  bool seeking = false; // өрсөлдөгч хайж байгаа эсэх
  Timer? timer; // хайлтыг 4 секунд тутам давтана
  String? active; // дуусаагүй өргийн id
  List<Json> history = []; // дууссан өргүүд

  // ───── БЛОК: Эхлүүлэх ба хаах ─────
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    timer?.cancel();
    if (seeking) {
      widget.db.rpc('leave_queue').then<void>((_) {}).catchError((Object _) {});
    }
    super.dispose();
  }

  // ───── БЛОК: Серверээс өргүүдийг унших ─────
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
        .select(gameColumns)
        .not('finished_at', 'is', null)
        .order('finished_at', ascending: false)
        .limit(50);
  }

  // ───── БЛОК: Өрсөлдөгч хайх ─────
  // join_queue нь өрсөлдөгч олдвол өргийн id, олдоогүй бол null буцаана.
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

  // ───── БЛОК: Хайлтыг зогсоох ─────
  Future<void> leave() => run(() async {
    timer?.cancel();
    timer = null;
    final id = await widget.db.rpc('leave_queue');
    seeking = false;
    active = id;
  });
  // ───── БЛОК: Дуусаагүй өрөг рүүгээ буцах ─────
  Future<void> resume() async {
    await push(context, OnlineGame(widget.db, active!));
    if (mounted) await load();
  }

  // ───── БЛОК: Хайх, зогсоох, үргэлжлүүлэх товч ─────
  // Төлвөөс хамаарч гурвын нэгийг нь харуулна.
  Widget _searchArea() {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final buttonColor = colors.primary;
    final buttonText = colors.onPrimary;

    if (active != null) {
      return MainButton(
        Mn.resume,
        busy ? null : resume,
        color: buttonColor,
        textColor: buttonText,
      );
    }
    if (seeking) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(Mn.searching),
          gap,
          SecondButton(Mn.stop, busy ? null : leave),
        ],
      );
    }
    return MainButton(
      Mn.find,
      busy ? null : join,
      color: buttonColor,
      textColor: buttonText,
    );
  }

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppBar(title: const Text(Mn.online)),
    body: Body([
      heading(context, Mn.control),
      TimePicker(
        control,
        busy || seeking || active != null
            ? null
            : (v) => setState(() => control = v),
      ),
      gap,
      feedback,
      _searchArea(),
      gap,
      GameHistory(widget.db, history),
    ]),
  );
}

// ───── БЛОК: Тэнцэх саналд хариулах мөр ─────
class DrawOffer extends StatelessWidget {
  final VoidCallback? onAccept, onDecline;
  const DrawOffer({this.onAccept, this.onDecline, super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final acceptColor = colors.primary;
    final declineColor = colors.primary;

    return Row(
      children: [
        const Expanded(child: Text(Mn.drawRequest)),
        LinkButton(Mn.accept, onAccept, color: acceptColor),
        LinkButton(Mn.decline, onDecline, color: declineColor),
      ],
    );
  }
}

// ═════ ДЭЛГЭЦ 2: Онлайн өрөг ═════
class OnlineGame extends StatefulWidget {
  final SupabaseClient db;
  final String id;
  const OnlineGame(this.db, this.id, {super.key});
  @override
  State<OnlineGame> createState() => _OnlineState();
}

class _OnlineState extends TaskState<OnlineGame> with WidgetsBindingObserver {
  // ───── БЛОК: Төлөв ─────
  Json? game; // серверээс ирсэн өргийн мэдээлэл
  Position? pos; // хөлгийн байрлал
  late final RealtimeChannel channel; // өөрчлөлтийг шууд сонсох суваг
  Timer? polling, tick; // 5 сек тутмын шалгалт, цагийн шинэчлэл
  Duration offset = Duration.zero; // серверийн цагийн зөрүү
  int sequence = 0; // хоцорч ирсэн хариуг ялгах дугаар
  bool syncError = false, flipped = false;
  bool sending = false; // нүүдлийг сервер баталгаажуулж байна
  bool? wasDone;
  String? premove; // урьдчилж тавьсан нүүдэл
  DateTime? lastClaim;

  // ───── БЛОК: Төлвөөс тооцох утгууд ─────
  String? get uid => widget.db.auth.currentUser?.id;
  String get side => game?['white_id'] == uid ? 'w' : 'b'; // миний тал
  bool get done => game?['finished_at'] != null;
  bool get myTurn => game?['turn'] == side;
  DateTime get now => DateTime.now().add(offset); // серверийн цаг

  // ───── БЛОК: Эхлүүлэх ба хаах ─────
  // Realtime сувагт холбогдож, нөөц болгож 5 секунд тутам шалгана.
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
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    polling?.cancel();
    tick?.cancel();
    widget.db.removeChannel(channel);
    super.dispose();
  }

  // Апп руу буцаж ороход өргийг шинэчилнэ.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  // ───── БЛОК: Өргийг серверээс шинэчлэх ─────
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
      final middle = before.add(DateTime.now().difference(before) ~/ 2);
      final finished = g['finished_at'] != null;
      // Миний нүүдэл хадгалагдахаас өмнөх хуучин байрлалыг үл тооно.
      if (sending && !finished && g['ply'] < game!['ply']) return;
      final board = pos?.follow(line) ?? Position.replay(line);
      final announce = wasDone == false && finished;
      wasDone = finished;
      final uid = widget.db.auth.currentUser?.id;
      final side = g['white_id'] == uid ? 'w' : 'b';
      String? queued;
      if (premove != null &&
          !sending &&
          !busy &&
          (finished || g['turn'] == side)) {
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

  // ───── БЛОК: Цаг шинэчлэх ─────
  // Хугацаа дуусахад серверт мэдэгдэнэ.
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

  // ───── БЛОК: Бууж өгөх, тэнцэх, хугацаа дуусах үйлдэл ─────
  Future<void> action(String name) => run(() async {
    await widget.db.rpc(
      'game_action',
      params: {'gid': widget.id, 'action': name},
    );
    await refresh();
  });

  // ───── БЛОК: Нүүдлийг серверт илгээх ─────
  // Дүрсийг шууд нүүлгээд, шалгалтыг ард нь play-move функцээр хийлгэнэ.
  // Сервер татгалзвал refresh() зөв байрлалыг буцааж тавина.
  Future<void> move(String raw) async {
    final g = game, p = pos;
    if (g == null || p == null || sending || busy || done || !myTurn) return;
    final left = remainingMs(g, side, now);
    setState(() {
      sending = true;
      error = null;
      p.play(raw);
      game = {
        ...g,
        'ply': g['ply'] + 1,
        'turn': side == 'w' ? 'b' : 'w',
        side == 'w' ? 'white_ms' : 'black_ms': left,
        'turn_started_at': now.toUtc().toIso8601String(),
      };
    });
    String? problem;
    try {
      await widget.db.functions.invoke(
        'play-move',
        queryParameters: moveRegion,
        body: {'gid': widget.id, 'uci': raw, 'ply': g['ply']},
      );
    } catch (e) {
      problem = message(e);
    }
    if (!mounted) return;
    setState(() {
      sending = false;
      error = problem;
    });
    await refresh();
  }

  // ───── БЛОК: Дүнгийн цонх гаргах ─────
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
        rated: g['rated'] != false, // найзын өрөг рейтинггүй
        primary: Mn.analyze,
        secondary: Mn.close,
      );
      if (analyze == true && mounted && pos != null) {
        await openAnalysis(context, widget.db, pos!.line);
      }
    });
  }

  Future<void> resign() async {
    if (await confirm(context, Mn.resignConfirm, Mn.resign) && mounted) {
      await action('resign');
    }
  }

  // ───── БЛОК: Тоглогчийн мөр (нэр, рейтинг, цаг) ─────
  // Өнгө нь lib/ui/board.dart доторх PlayerStrip блокт байна.
  Widget _player(Json g, String side) => PlayerStrip(
    name: g[side == 'w' ? 'white_name' : 'black_name'],
    rating: g[side == 'w' ? 'white_rating' : 'black_rating'] as int?,
    detail: side == 'w' ? Mn.white : Mn.black,
    white: side == 'w',
    active: g['finished_at'] == null && g['turn'] == side,
    clock: clockLabel(remainingMs(g, side, now)),
  );

  // ───── БЛОК: Шатрын хөлөг (premove дэмжинэ) ─────
  Widget _board(Position p) => Board(
    p,
    black: (side == 'b') != flipped,
    onMove: !done && myTurn && !busy && !sending ? move : null,
    premoveSide: side,
    premove: premove,
    onPremove: !done && !myTurn ? (m) => setState(() => premove = m) : null,
  );

  // ───── БЛОК: Өргийн явцын текст ─────
  Widget _status(Json g) {
    // ӨНГӨ
    final textColor = Theme.of(context).colorScheme.onSurface;

    final String text;
    if (done) {
      final result = g['winner'] == null
          ? Mn.draw
          : (g['winner'] == side ? Mn.won : Mn.lost);
      text = '$result · ${Mn.reasons[g['reason']]}';
    } else if (myTurn) {
      text = Mn.turn;
    } else if (premove != null) {
      text =
          '${Mn.premoveSet}: ${premove!.substring(0, 2)}–${premove!.substring(2, 4)}';
    } else {
      text = '${Mn.waiting} · ${Mn.premoveHint}';
    }
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(color: textColor),
    );
  }

  // ───── БЛОК: Доод товчнууд (бууж өгөх, тэнцэх, эргүүлэх) ─────
  Widget _actions(Json g) => GameActionBar([
    GameAction(Icons.flag_outlined, Mn.resign, done || busy ? null : resign),
    GameAction(
      Icons.handshake_outlined,
      g['draw_from'] == null ? Mn.offer : Mn.offered,
      done || busy || g['draw_from'] != null ? null : () => action('offer'),
    ),
    GameAction(
      Icons.swap_vert,
      Mn.flipBoard,
      () => setState(() => flipped = !flipped),
    ),
  ]);

  // ═════ ХУУДАС: Өргийн блокуудын дараалал ═════
  List<Widget> _gamePage(Json g, Position p) => [
    inset(_player(g, side == 'w' ? 'b' : 'w')), // өрсөлдөгч
    const SizedBox(height: 10),
    MoveStrip(p),
    _board(p),
    const SizedBox(height: 10),
    inset(_player(g, side)), // би
    const SizedBox(height: 8),
    inset(_status(g)),
    if (!done && g['draw_from'] != null && g['draw_from'] != uid)
      inset(
        DrawOffer(
          onAccept: busy ? null : () => action('accept'),
          onDecline: busy ? null : () => action('decline'),
        ),
      ),
    inset(_actions(g)),
    if (done) inset(AnalyzeButton(widget.db, p.line)),
  ];

  // ───── БЛОК: Дэлгэцийг угсрах ─────
  @override
  Widget build(BuildContext context) {
    final g = game, p = pos;
    return AppPage(
      appBar: AppBar(title: const Text(Mn.online)),
      body: Body(flush: true, [
        if (syncError) inset(LinkButton(Mn.tryAgain, refresh)),
        inset(feedback),
        if (g == null || p == null)
          inset(const Text(Mn.clockSync))
        else
          ..._gamePage(g, p),
      ]),
    );
  }
}
