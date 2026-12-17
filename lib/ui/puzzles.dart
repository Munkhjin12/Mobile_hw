// ╔══════════════════════════════════════════════════════════════════╗
// ║ puzzles.dart — дараалсан шатрын бодлого                          ║
// ║                                                                  ║
// ║ PuzzlePath: нийт ахиц, дараагийн бодлого, 20-иор бүлэглэсэн сүлжээ║
// ║ PuzzleScreen: нэг бодлогыг самбар дээр бодох                     ║
// ║ Түгжээ, хариу, өдрийн эрхийг сервер шалгана (009_puzzle_path.sql)║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/position.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'app_scope.dart';
import 'board.dart';
import 'common.dart';
import 'membership.dart';

/// Нэг бүлэгт байх бодлогын тоо.
const puzzlesPerGroup = 20;

// ═════ БЛОК: Бодлогын зам ═════
// Puzzle цэсний үндсэн агуулга. Body дотор PuzzlePath(db) гэж тавина.
class PuzzlePath extends StatefulWidget {
  final SupabaseClient db;
  const PuzzlePath(this.db, {super.key});
  @override
  State<PuzzlePath> createState() => _PuzzlePathState();
}

class _PuzzlePathState extends TaskState<PuzzlePath> with ReloadOnTab {
  // ───── БЛОК: Төлөв ─────
  Json? path; // puzzle_path-ийн хариу
  int? opened; // дэлгэсэн бүлэг, null бол одоогийн бүлэг

  @override
  AppTab get tab => AppTab.puzzle;

  List<Json> get items => List<Json>.from(path!['items'] as List);
  int? get next => path!['next'] as int?; // бүгдийг бодсон бол null

  // ───── БЛОК: Ахицыг серверээс унших ─────
  @override
  Future<void> load() => run(() async {
    path = Json.from(await widget.db.rpc('puzzle_path') as Map);
  });

  // ───── БЛОК: Бодлого нээгээд буцахдаа ахицыг шинэчлэх ─────
  Future<void> open(int? number) async {
    await push(context, PuzzleScreen(widget.db, number));
    opened = null;
    if (mounted) await load();
  }

  void locked() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text(Mn.puzzleLocked)));

  // ───── БЛОК: Нийт ахиц ба "Дараагийн бодлого" товч ─────
  Widget _summary(List<Json> rows) {
    final solved = rows.where((p) => p['state'] == 'solved').length;
    final left = path!['remaining'];
    return InfoCard([
      ProgressRow(Mn.puzzleProgress, solved, rows.length),
      const SizedBox(height: 12),
      Text('${Mn.puzzleFree}: ${left ?? Mn.unlimited}'),
      const SizedBox(height: 12),
      if (next case final int n)
        MainButton(
          '${path!['resume'] == true ? Mn.resumePuzzle : Mn.nextPuzzle} · №$n',
          busy ? null : () => open(n),
          icon: Icons.play_arrow,
        )
      else
        Text(rows.isEmpty ? Mn.noPuzzle : Mn.allSolved),
    ]);
  }

  // ───── БЛОК: Нэг бүлгийн карт ─────
  Widget _group(int index, List<Json> rows, bool open) {
    final colors = Theme.of(context).colorScheme;
    final solved = rows.where((p) => p['state'] == 'solved').length;
    final locked = rows.every((p) => p['state'] == 'locked');
    final done = solved == rows.length;
    return InfoCard([
      InkWell(
        onTap: () => setState(() => opened = open ? -1 : index),
        child: Row(
          children: [
            Icon(
              done
                  ? Icons.check_circle
                  : locked
                  ? Icons.lock_outline
                  : Icons.extension_outlined,
              color: locked ? colors.onSurfaceVariant : colors.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${Mn.puzzleGroup} ${index + 1}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '№${rows.first['number']}–${rows.last['number']} · ${Mn.rating} ${_ratings(rows)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Text('$solved/${rows.length}'),
            Icon(open ? Icons.expand_less : Icons.expand_more),
          ],
        ),
      ),
      if (open) ...[const SizedBox(height: 14), _numbers(rows)],
    ]);
  }

  String _ratings(List<Json> rows) {
    final all = [for (final p in rows) p['rating'] as int]..sort();
    return all.first == all.last ? '${all.first}' : '${all.first}–${all.last}';
  }

  // ───── БЛОК: Дугаарласан сүлжээ (5 баганаар) ─────
  Widget _numbers(List<Json> rows) => GridView.count(
    crossAxisCount: 5,
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 1.15,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    children: [
      for (final p in rows)
        PuzzleNumber(
          p['number'],
          p['state'],
          current: p['number'] == next,
          onTap: busy
              ? null
              : p['state'] == 'locked'
              ? locked
              : () => open(p['number']),
        ),
    ],
  );

  // ───── БЛОК: Хэсгийг угсрах ─────
  @override
  Widget build(BuildContext context) {
    if (path == null) {
      return BlockGroup([feedback, if (!busy) SecondButton(Mn.retry, load)]);
    }
    final rows = items;
    final groups = [
      for (var i = 0; i < rows.length; i += puzzlesPerGroup)
        rows.skip(i).take(puzzlesPerGroup).toList(),
    ];
    final current = next == null
        ? groups.length - 1
        : groups.indexWhere((g) => g.any((p) => p['number'] == next));
    return BlockGroup([
      SizedBox(height: 4, child: busy ? const LinearProgressIndicator() : null),
      if (error != null) ...[ErrorText(error!), LinkButton(Mn.retry, load)],
      _summary(rows),
      const SizedBox(height: 6),
      for (var i = 0; i < groups.length; i++)
        _group(i, groups[i], i == (opened ?? current)),
      const Text(Mn.replayFree),
    ]);
  }
}

// ───── БЛОК: Нэг дугаар ─────
// Төлөв: 'solved', 'open', 'locked'. current нь дараагийн бодлогыг тодруулна.
class PuzzleNumber extends StatelessWidget {
  final int number;
  final String state;
  final bool current;
  final VoidCallback? onTap;
  const PuzzleNumber(
    this.number,
    this.state, {
    this.current = false,
    this.onTap,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // ӨНГӨ
    final background = switch (state) {
      'solved' => colors.secondaryContainer,
      'open' => colors.primary,
      _ => colors.surfaceContainerHighest,
    };
    final foreground = switch (state) {
      'solved' => colors.onSecondaryContainer,
      'open' => colors.onPrimary,
      _ => colors.onSurfaceVariant,
    };
    final name = switch (state) {
      'solved' => Mn.stateSolved,
      'open' => Mn.stateOpen,
      _ => Mn.stateLocked,
    };
    return Semantics(
      label: '$number $name',
      button: true,
      selected: current,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$number',
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Icon(
                switch (state) {
                  'solved' => Icons.check,
                  'open' => Icons.play_arrow,
                  _ => Icons.lock_outline,
                },
                size: 14,
                color: foreground,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═════ ДЭЛГЭЦ: Нэг бодлого бодох ═════
// number нь null бол дарааллын дагуух бодлогыг нээнэ.
class PuzzleScreen extends StatefulWidget {
  final SupabaseClient db;
  final int? number;
  const PuzzleScreen(this.db, [this.number, Key? key]) : super(key: key);
  @override
  State<PuzzleScreen> createState() => _PuzzleState();
}

class _PuzzleState extends TaskState<PuzzleScreen> {
  // ───── БЛОК: Төлөв ─────
  late int? number = widget.number; // бодож буй дугаар
  String? ticket; // серверээс авсан оролдлогын id
  int? left; // өнөөдөр үлдсэн эрх
  bool limited = false; // өдрийн эрх дууссан эсэх
  Json? state; // серверээс ирсэн бодлогын мэдээлэл
  Position? pos; // хөлгийн байрлал
  bool checking = false; // нүүдлийг сервер шалгаж байна
  bool black = false; // хараар бодож байгаа эсэх

  bool get active => state?['status'] == 'active';

  @override
  void initState() {
    super.initState();
    open();
  }

  // ───── БЛОК: Бодлого нээх ─────
  // Өмнө эхлүүлсэн бол сервер тэр оролдлогыг эрх хасахгүй буцаана.
  Future<void> open() => run(() async {
    final rows = await widget.db.rpc(
      'open_puzzle',
      params: {'puzzle_number': number},
    );
    final t = Json.from((rows as List).single as Map);
    left = t['remaining'];
    limited = t['allowed'] != true;
    if (limited) return;
    ticket = t['ticket'];
    await _read();
  });

  void openNext() {
    number = null;
    ticket = null;
    state = null;
    pos = null;
    open();
  }

  // ───── БЛОК: Серверийн хариуг хөлөг дээр буулгах ─────
  void apply(Json s) {
    final line = strings(s['played']);
    final p = Position.replay(line, s['fen']);
    black = Position.replay(line.take(1), s['fen']).game.turn == c.Color.BLACK;
    number = s['number'];
    state = s;
    pos = p;
  }

  Future<void> _read({bool hint = false}) async {
    apply(
      await widget.db.rpc(
        'puzzle_state',
        params: {'attempt': ticket, 'show_hint': hint},
      ),
    );
  }

  Future<void> reload({bool hint = false}) => run(() => _read(hint: hint));

  // ───── БЛОК: Нүүдэл илгээх (null бол нэг нүүдэл буцаана) ─────
  // Дүрсийг шууд нүүлгээд, зөв эсэхийг сервер шалгана.
  Future<void> turn(String? move) => run(() async {
    final p = pos!;
    if (move != null) setState(() => p.play(move));
    checking = move != null;
    try {
      apply(
        await widget.db.rpc(
          'puzzle_turn',
          params: {
            'attempt': ticket,
            'expected_revision': state!['revision'],
            'move_uci': move,
          },
        ),
      );
    } catch (_) {
      if (move != null) p.undo(); // хадгалагдаагүй нүүдлийг буцаана
      rethrow;
    } finally {
      checking = false;
    }
  });

  // ───── БЛОК: Даалгавар, үр дүнгийн мөр ─────
  Widget _status(Json s, Position p) {
    final colors = Theme.of(context).colorScheme;
    final status = s['status'];
    final (icon, text, color) = switch (status) {
      'solved' => (Icons.check_circle, Mn.solved, colors.primary),
      'failed' => (Icons.cancel_outlined, Mn.failed, colors.error),
      _ when checking => (
        Icons.hourglass_empty,
        Mn.checkingMove,
        colors.onSurfaceVariant,
      ),
      _ when p.line.length > 1 => (Icons.check, Mn.correctMove, colors.primary),
      _ => (
        Icons.circle,
        '${black ? Mn.black : Mn.white} ${Mn.sideToMove}. ${Mn.puzzleDesc}',
        black ? Colors.black87 : Colors.white,
      ),
    };
    return Row(
      children: [
        Icon(
          icon,
          color: color,
          shadows: icon == Icons.circle
              ? [Shadow(color: colors.outline, blurRadius: 2)]
              : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );
  }

  // ───── БЛОК: Хөлгийн доорх товчнууд ─────
  Widget _actions(Json s, Position p) {
    final canUndo = !busy && (!active || p.line.length > 1);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        SecondButton(
          Mn.undo,
          canUndo ? () => turn(null) : null,
          icon: Icons.undo,
        ),
        if (active)
          SecondButton(
            s['hint'] == null ? Mn.hint : '${Mn.hintSquare} · ${s['hint']}',
            busy || s['hint'] != null ? null : () => reload(hint: true),
            icon: Icons.lightbulb_outline,
          ),
      ],
    );
  }

  // ───── БЛОК: Үндсэн товч (дахин оролдох, дараагийн бодлого) ─────
  Widget? _mainButton(Json s) => switch (s['status']) {
    'failed' => MainButton(
      Mn.retry,
      busy ? null : () => turn(null),
      icon: Icons.replay,
    ),
    'solved' => MainButton(
      Mn.nextPuzzle,
      busy ? null : openNext,
      icon: Icons.arrow_forward,
    ),
    _ => null,
  };

  // ───── БЛОК: Өдрийн эрх дууссан үед ─────
  Widget _limit() => InfoCard([
    Text(Mn.limitReached, style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8),
    const Text(Mn.limitHelp),
    const SizedBox(height: 8),
    const Text(Mn.replayFree),
    gap,
    MainButton(Mn.premium, () async {
      await push(context, MembershipScreen(widget.db));
      if (mounted) await open();
    }, icon: Icons.workspace_premium_outlined),
    LinkButton(Mn.puzzleList, () => Navigator.pop(context)),
  ]);

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) {
    final s = state, p = pos;
    final group = number == null
        ? ''
        : '${Mn.puzzleGroup} ${(number! - 1) ~/ puzzlesPerGroup + 1} · ';
    return AppPage(
      gradient: true,
      appBar: AppBar(
        title: Text(number == null ? Mn.puzzles : '$group№$number'),
      ),
      body: Body(flush: true, [
        SizedBox(
          height: 4,
          child: busy ? const LinearProgressIndicator() : null,
        ),
        if (error != null)
          inset(
            BlockGroup([
              ErrorText(error!),
              SecondButton(Mn.retry, ticket == null ? open : reload),
            ]),
          ),
        if (limited)
          inset(_limit())
        else if (s != null && p != null) ...[
          const SizedBox(height: 8),
          // Өндрийг тогтмол барина: мөрийн тоо өөрчлөгдөхөд самбар хөдөлвөл
          // хэрэглэгч буруу нүд дарж магадгүй.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: inset(_status(s, p)),
          ),
          const SizedBox(height: 12),
          Board(
            p,
            black: black,
            hint: s['hint'],
            onMove: !active || busy ? null : turn,
          ),
          gap,
          inset(
            BlockGroup([
              ?_mainButton(s),
              const SizedBox(height: 8),
              _actions(s, p),
              gap,
              Text('${Mn.rating} ${s['rating']}'),
              if (left != null) Text('${Mn.puzzleFree}: $left'),
            ]),
          ),
        ],
      ]),
    );
  }
}
