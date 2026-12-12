import 'package:chess/chess.dart' as c;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/cloud.dart';
import '../mn.dart';
import '../chess/position.dart';
import '../chess/engine.dart';
import 'account.dart';
import 'membership.dart';
import 'board.dart';
import 'common.dart';

class PuzzleScreen extends StatefulWidget {
  final SupabaseClient db;
  const PuzzleScreen(this.db, {super.key});
  @override
  State<PuzzleScreen> createState() => _PuzzleState();
}

class _PuzzleState extends TaskState<PuzzleScreen> {
  String? ticket;
  int? left;
  Json? state;
  Position? pos;
  bool black = false;
  void apply(Json s) {
    final line = strings(s['played']);
    final p = Position.replay(line, s['fen']);
    black = Position.replay(line.take(1), s['fen']).game.turn == c.Color.BLACK;
    state = s;
    pos = p;
  }

  Future<void> reload({bool hint = false}) async {
    apply(
      await widget.db.rpc(
        'puzzle_state',
        params: {'attempt': ticket, 'show_hint': hint},
      ),
    );
  }

  Future<void> turn(String? move) => run(() async {
    final current = state!;
    // Projects still on migration 003 can continue playing on the original RPC.
    final revision = current['revision'];
    final result = revision == null
        ? await widget.db.rpc(
            'puzzle_move',
            params: {
              'attempt': ticket,
              'expected_cursor': pos!.line.length,
              'move_uci': move!,
            },
          )
        : await widget.db.rpc(
            'puzzle_turn',
            params: {
              'attempt': ticket,
              'expected_revision': revision,
              'move_uci': move,
            },
          );
    apply(result);
  });

  Future<void> open() => run(() async {
    if (ticket == null || state != null && state!['status'] != 'active') {
      final t = await quota(widget.db, 'puzzle');
      if (!mounted) return;
      if (!t['allowed']) {
        await showLimit(context, widget.db);
        return;
      }
      ticket = t['ticket'];
      left = t['remaining'];
      state = null;
      pos = null;
    }
    await reload();
  });
  @override
  Widget build(BuildContext context) {
    final s = state, p = pos, active = s?['status'] == 'active';
    return Body([
      heading(context, Mn.puzzles),
      const Text(Mn.puzzleDesc),
      gap,
      feedback,
      if (p != null && s != null) ...[
        Text(
          '${Mn.rating}  ${s['rating']}   ·   ${black ? Mn.black : Mn.white} ${Mn.sideToMove}',
        ),
        gap,
        Board(
          p,
          black: black,
          hint: s['hint'],
          onMove: !active || busy ? null : turn,
        ),
        gap,
        if (active)
          OutlinedButton(
            onPressed: busy ? null : () => run(() => reload(hint: true)),
            child: Text(
              s['hint'] == null ? Mn.hint : '${Mn.hintSquare} · ${s['hint']}',
            ),
          )
        else
          Text(
            s['status'] == 'solved' ? Mn.solved : Mn.failed,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        OutlinedButton.icon(
          onPressed:
              !busy && s['revision'] != null && (!active || p.line.length > 1)
              ? () => turn(null)
              : null,
          icon: const Icon(Icons.undo),
          label: const Text(Mn.undo),
        ),
        if (s['revision'] == null) const Text(Mn.undoUpdate),
      ],
      if (left != null) ...[gap, Text('${Mn.remaining}: $left')],
      if (!active) ...[
        gap,
        if (ticket == null) const Text(Mn.freeHint),
        FilledButton(
          onPressed: busy ? null : open,
          child: Text(
            s != null
                ? Mn.another
                : ticket != null
                ? Mn.retry
                : Mn.openPuzzle,
          ),
        ),
      ],
      if (error != null && s != null)
        TextButton(
          onPressed: () => run(() => reload()),
          child: const Text(Mn.retry),
        ),
    ]);
  }
}

class AnalyzeButton extends StatefulWidget {
  final SupabaseClient? db;
  final List<String> line;
  const AnalyzeButton(this.db, this.line, {super.key});
  @override
  State<AnalyzeButton> createState() => _AnalyzeButtonState();
}

class _AnalyzeButtonState extends TaskState<AnalyzeButton> {
  String? id;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      feedback,
      FilledButton.tonalIcon(
        icon: const Icon(Icons.show_chart),
        label: const Text(Mn.analyze),
        onPressed: busy || widget.line.isEmpty
            ? null
            : () => run(() async {
                final db = widget.db;
                if (db?.auth.currentUser == null) {
                  await push(
                    context,
                    Scaffold(
                      appBar: AppBar(title: const Text(Mn.profile)),
                      body: Account(db),
                    ),
                  );
                  return;
                }
                if (id == null) {
                  final t = await quota(db!, 'analysis');
                  if (!context.mounted) return;
                  if (!t['allowed']) {
                    if (context.mounted) await showLimit(context, db);
                    return;
                  }
                  id = t['ticket'];
                }
                if (context.mounted) {
                  await push(
                    context,
                    AnalysisScreen(db!, id!, List.of(widget.line)),
                  );
                }
              }),
      ),
    ],
  );
}

class AnalysisScreen extends StatefulWidget {
  final SupabaseClient db;
  final String id;
  final List<String> line;
  const AnalysisScreen(this.db, this.id, this.line, {super.key});
  @override
  State<AnalysisScreen> createState() => _AnalysisState();
}

class _AnalysisState extends TaskState<AnalysisScreen> {
  List<Json> rows = [];
  bool saved = false;
  @override
  void initState() {
    super.initState();
    analyze();
  }

  Future<void> analyze() => run(() async {
    final record = await widget.db
        .from('analyses')
        .select('report')
        .eq('id', widget.id)
        .single();
    if (!mounted) return;
    final existing = record['report'];
    if (existing is Map && existing['rows'] is List) {
      rows = List<Json>.from(existing['rows']);
      saved = true;
      return;
    }
    for (var i = rows.length; i < widget.line.length; i++) {
      final row = await compute(analyzePly, {
        'moves': widget.line.sublist(0, i),
        'played': widget.line[i],
      });
      if (!mounted) return;
      setState(() => rows.add(row));
      await Future<void>.delayed(Duration.zero);
    }
    await widget.db
        .from('analyses')
        .update({
          'report': {'line': widget.line, 'rows': rows},
        })
        .eq('id', widget.id);
    saved = true;
  });
  @override
  Widget build(BuildContext context) {
    const grades = {
      'best': Mn.best,
      'good': Mn.good,
      'inaccuracy': Mn.inaccuracy,
      'mistake': Mn.mistake,
      'blunder': Mn.blunder,
    };
    return Scaffold(
      appBar: AppBar(title: const Text(Mn.analysis)),
      body: Body([
        heading(context, Mn.graph),
        Text(Mn.analysisHint),
        gap,
        SizedBox(
          height: 132,
          child: CustomPaint(
            painter: _Chart([
              0,
              ...rows.map((r) => (r['whiteScore'] as num).toDouble()),
            ], Theme.of(context).colorScheme.primary),
          ),
        ),
        gap,
        feedback,
        if (busy)
          Text('${Mn.analyzing} · ${rows.length}/${widget.line.length}'),
        if (!busy && !saved)
          TextButton(onPressed: analyze, child: const Text(Mn.retry)),
        for (final r in rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text("${r['ply']}.  ${r['san']}"),
            subtitle: Text("${Mn.expected} · ${r['best']}"),
            trailing: Text(grades[r['grade']]!),
          ),
      ]),
    );
  }
}

class _Chart extends CustomPainter {
  final List<double> scores;
  final Color color;
  _Chart(this.scores, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height / 2;
    final axis = Paint()..color = color.withValues(alpha: .3);
    canvas.drawLine(Offset(0, h), Offset(size.width, h), axis);
    if (scores.length < 2) return;
    final path = Path();
    for (var i = 0; i < scores.length; i++) {
      final x = i * size.width / (scores.length - 1),
          y = h - h * scores[i].clamp(-600, 600) / 600;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.scores.length != scores.length || color != old.color;
}

/// Үнэгүй өдрийн хязгаар дууссан үед Premium хүсэлт рүү чиглүүлнэ.
Future<void> showLimit(BuildContext context, SupabaseClient db) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text(Mn.limitReached),
      content: const Text(Mn.limitHelp),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text(Mn.close),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text(Mn.premium),
        ),
      ],
    ),
  );
  if (go == true && context.mounted) await push(context, MembershipScreen(db));
}

/// Дүнгийн цонхноос шууд шинжилгээ нээх. Нэвтрээгүй бол профайл, хязгаар дууссан бол Premium руу чиглүүлнэ.
Future<void> openAnalysis(
  BuildContext context,
  SupabaseClient? db,
  List<String> line,
) async {
  if (line.isEmpty) return;
  if (db == null || db.auth.currentUser == null) {
    await push(
      context,
      Scaffold(
        appBar: AppBar(title: const Text(Mn.profile)),
        body: Account(db),
      ),
    );
    return;
  }
  try {
    final t = await quota(db, 'analysis');
    if (!context.mounted) return;
    if (!t['allowed']) {
      await showLimit(context, db);
      return;
    }
    await push(context, AnalysisScreen(db, t['ticket'], List.of(line)));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message(e))));
    }
  }
}
