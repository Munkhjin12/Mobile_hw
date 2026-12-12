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
  bool setup = true, flipped = false;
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
      showResult(
        context,
        title: result,
        reason: Mn.reasons[m.reason]!,
        primary: Mn.analyze,
        secondary: Mn.newGame,
      ).then((choice) {
        if (!mounted) return;
        if (choice == true) {
          openAnalysis(context, widget.db, List.of(m.pos.line));
        } else if (choice == false) {
          setState(() => setup = true);
        }
      });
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
      flush: !setup,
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
              inset(
                PlayerStrip(
                  name: Mn.computer,
                  detail: m.thinking ? Mn.thinking : Mn.levels[m.level - 1],
                  white: m.human == c.Color.BLACK,
                  active: !m.myTurn && m.reason == null,
                ),
              ),
              const SizedBox(height: 10),
              MoveStrip(m.pos),
              Board(
                m.pos,
                black: (m.human == c.Color.BLACK) != flipped,
                onMove: m.myTurn ? m.move : null,
              ),
              const SizedBox(height: 10),
              inset(
                PlayerStrip(
                  name: Mn.you,
                  white: m.human == c.Color.WHITE,
                  active: m.myTurn,
                  detail: m.reason != null
                      ? '$result · ${Mn.reasons[m.reason]}'
                      : '${m.pos.game.in_check ? '${Mn.check} · ' : ''}${m.myTurn ? Mn.turn : Mn.waiting}',
                ),
              ),
              if (m.engineError)
                inset(
                  TextButton(onPressed: m.reply, child: const Text(Mn.retry)),
                ),
              const SizedBox(height: 8),
              inset(
                GameActionBar([
                  GameAction(
                    Icons.flag_outlined,
                    Mn.resign,
                    m.reason != null
                        ? null
                        : () async {
                            if (await confirm(
                                  context,
                                  Mn.resignConfirm,
                                  Mn.resign,
                                ) &&
                                mounted) {
                              m.resign();
                            }
                          },
                  ),
                  GameAction(Icons.undo, Mn.undo, m.canUndo ? m.undo : null),
                  GameAction(
                    Icons.swap_vert,
                    Mn.flipBoard,
                    () => setState(() => flipped = !flipped),
                  ),
                  GameAction(Icons.add, Mn.newGame, () async {
                    if (m.reason != null ||
                        await confirm(context, Mn.replace, Mn.newGame)) {
                      if (mounted) setState(() => setup = true);
                    }
                  }),
                ]),
              ),
              if (m.reason != null)
                inset(
                  AnalyzeButton(
                    widget.db,
                    m.pos.line,
                    key: ValueKey(m.pos.line.join()),
                  ),
                ),
            ],
    ),
  );
}
