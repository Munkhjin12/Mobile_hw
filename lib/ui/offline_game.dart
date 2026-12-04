import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/offline.dart';
import '../chess/position.dart';
import '../mn.dart';
import 'board.dart';
import 'common.dart';
import 'practice.dart';

class OfflineScreen extends StatefulWidget {
  final Offline model;
  final SupabaseClient? db;
  const OfflineScreen(this.model, this.db, {super.key});
  @override
  State<OfflineScreen> createState() => _OfflineState();
}

class _OfflineState extends State<OfflineScreen> {
  c.Color side = c.Color.WHITE;
  int level = 2;
  bool setup = true;
  String? shown;
  Offline get m => widget.model;
  @override
  void initState() {
    super.initState();
    setup = !m.started;
    level = m.level;
    side = m.human;
    shown = m.reason;
    m.addListener(update);
  }

  void update() {
    if (!mounted) return;
    setState(() {});
    if (m.reason == null) {
      shown = null;
      return;
    }
    if (shown == m.reason) return;
    shown = m.reason;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          m.reason == null) {
        return;
      }
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(result),
          content: Text(Mn.reasons[m.reason]!),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(Mn.review),
            ),
          ],
        ),
      );
    });
  }

  String get result => m.winner == null
      ? Mn.draw
      : m.winner == colorCode(m.human)
      ? Mn.won
      : Mn.lost;
  @override
  void dispose() {
    m.removeListener(update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(Mn.offline)),
    body: Body(
      setup
          ? [
              heading(context, Mn.setup),
              const Text(Mn.color),
              gap,
              SegmentedButton<c.Color>(
                segments: const [
                  ButtonSegment(value: c.Color.WHITE, label: Text(Mn.white)),
                  ButtonSegment(value: c.Color.BLACK, label: Text(Mn.black)),
                ],
                selected: {side},
                onSelectionChanged: (v) => setState(() => side = v.first),
              ),
              gap,
              const Text(Mn.level),
              gap,
              Wrap(
                spacing: 7,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < 5; i++)
                    ChoiceChip(
                      label: Text('${i + 1} · ${Mn.levels[i]}'),
                      selected: level == i + 1,
                      onSelected: (_) => setState(() => level = i + 1),
                    ),
                ],
              ),
              gap,
              FilledButton(
                onPressed: () {
                  setState(() => setup = false);
                  m.start(side, level);
                },
                child: const Text(Mn.start),
              ),
              gap,
              const Text(Mn.offlineResult),
            ]
          : [
              Text(
                '${Mn.computer}   ·   ${Mn.levels[m.level - 1]}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              gap,
              Board(
                m.pos,
                black: m.human == c.Color.BLACK,
                onMove: m.myTurn ? m.move : null,
              ),
              gap,
              Text(
                m.reason != null
                    ? '$result · ${Mn.reasons[m.reason]}'
                    : m.thinking
                    ? Mn.thinking
                    : '${m.pos.game.in_check ? '${Mn.check} · ' : ''}${Mn.turn}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (m.engineError)
                TextButton(onPressed: m.reply, child: const Text(Mn.retry)),
              gap,
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: m.canUndo ? m.undo : null,
                    icon: const Icon(Icons.undo),
                    label: const Text(Mn.undo),
                  ),
                  if (m.reason == null)
                    TextButton(
                      onPressed: () async {
                        if (await confirm(
                              context,
                              Mn.resignConfirm,
                              Mn.resign,
                            ) &&
                            mounted) {
                          m.resign();
                        }
                      },
                      child: const Text(Mn.resign),
                    ),
                  TextButton(
                    onPressed: () async {
                      if (m.reason != null ||
                          await confirm(context, Mn.replace, Mn.newGame)) {
                        if (mounted) setState(() => setup = true);
                      }
                    },
                    child: const Text(Mn.newGame),
                  ),
                ],
              ),
              if (m.reason != null)
                AnalyzeButton(
                  widget.db,
                  m.pos.line,
                  key: ValueKey(m.pos.line.join()),
                ),
              MoveSummary(m.pos),
            ],
    ),
  );
}
