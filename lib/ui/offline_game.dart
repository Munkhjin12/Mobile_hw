// ╔══════════════════════════════════════════════════════════════════╗
// ║ offline_game.dart — компьютертэй тоглох дэлгэц                   ║
// ║                                                                  ║
// ║ Өрөг эхлэхээс өмнө _setupPage, эхэлсний дараа _gamePage гарна.   ║
// ║ Мөрийн дарааллыг солиход дэлгэц дээрх байрлал солигдоно.         ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/offline.dart';
import '../chess/position.dart';
import '../mn.dart';
import 'board.dart';
import 'common.dart';
import 'practice.dart';

// ───── БЛОК: Талаа сонгох (цагаан, хар) ─────
// Ж: SidePicker(side, (v) => setState(() => side = v))
class SidePicker extends StatelessWidget {
  final c.Color side;
  final ValueChanged<c.Color> onChanged;
  const SidePicker(this.side, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(Mn.color),
      gap,
      // Өнгө нь common.dart доторх ChoiceBar блокт байна.
      ChoiceBar(
        {c.Color.WHITE: Mn.white, c.Color.BLACK: Mn.black},
        side,
        onChanged,
      ),
    ],
  );
}

// ───── БЛОК: Түвшин сонгох (1–5) ─────
// Ж: LevelPicker(level, (v) => setState(() => level = v))
class LevelPicker extends StatelessWidget {
  final int level;
  final ValueChanged<int> onChanged;
  const LevelPicker(this.level, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) {
    // ӨНГӨ
    final selectedColor = Theme.of(context).colorScheme.secondaryContainer;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(Mn.level),
        gap,
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [
            for (var i = 0; i < 5; i++)
              ChoiceChip(
                selectedColor: selectedColor,
                label: Text('${i + 1} · ${Mn.levels[i]}'),
                selected: level == i + 1,
                onSelected: (_) => onChanged(i + 1),
              ),
          ],
        ),
      ],
    );
  }
}

// ═════ ДЭЛГЭЦ ═════
class OfflineScreen extends StatefulWidget {
  final Offline model;
  final SupabaseClient? db;
  const OfflineScreen(this.model, this.db, {super.key});
  @override
  State<OfflineScreen> createState() => _OfflineState();
}

class _OfflineState extends State<OfflineScreen> {
  // ───── БЛОК: Төлөв ─────
  c.Color side = c.Color.WHITE; // сонгосон тал
  int level = 2; // сонгосон түвшин
  bool setup = true,
      flipped = false; // тохиргоо нээлттэй эсэх, хөлөг эргэсэн эсэх
  String? shown; // дүнгийн цонхыг нэг л удаа гаргахад хэрэглэнэ
  Offline get m => widget.model; // өргийн логик (lib/chess/offline.dart)

  // ───── БЛОК: Эхлүүлэх ба хаах ─────
  @override
  void initState() {
    super.initState();
    setup = !m.started;
    level = m.level;
    side = m.human;
    shown = m.reason;
    m.addListener(update);
  }

  @override
  void dispose() {
    m.removeListener(update);
    super.dispose();
  }

  // ───── БЛОК: Өрөг өөрчлөгдөх бүрд дэлгэцийг шинэчлэх ─────
  // Өрөг дуусахад дүнгийн цонх гаргана.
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

  // ───── БЛОК: Дүнгийн текст (хожсон, хожигдсон, тэнцсэн) ─────
  String get result => m.winner == null
      ? Mn.draw
      : m.winner == colorCode(m.human)
      ? Mn.won
      : Mn.lost;

  // ───── БЛОК: Үйлдлүүд ─────
  void startGame() {
    setState(() => setup = false);
    m.start(side, level);
  }

  Future<void> resign() async {
    if (await confirm(context, Mn.resignConfirm, Mn.resign) && mounted) {
      m.resign();
    }
  }

  Future<void> newGame() async {
    if (m.reason != null || await confirm(context, Mn.replace, Mn.newGame)) {
      if (mounted) setState(() => setup = true);
    }
  }

  // ═════ ХУУДАС 1: Өргийн тохиргоо ═════
  List<Widget> _setupPage() => [
    heading(context, Mn.setup),
    SidePicker(side, (v) => setState(() => side = v)),
    gap,
    LevelPicker(level, (v) => setState(() => level = v)),
    gap,
    MainButton(Mn.start, startGame),
    gap,
    const Text(Mn.offlineResult),
  ];

  // ═════ ХУУДАС 2: Тоглолт ═════
  List<Widget> _gamePage() => [
    inset(_computerStrip()),
    const SizedBox(height: 10),
    MoveStrip(m.pos),
    _board(),
    const SizedBox(height: 10),
    inset(_myStrip()),
    if (m.engineError) inset(LinkButton(Mn.retry, m.reply)),
    const SizedBox(height: 8),
    inset(_actions()),
    if (m.reason != null) inset(_analyzeButton()),
  ];

  // ───── БЛОК: Компьютерийн нэр, түвшин ─────
  Widget _computerStrip() => PlayerStrip(
    name: Mn.computer,
    detail: m.thinking ? Mn.thinking : Mn.levels[m.level - 1],
    white: m.human == c.Color.BLACK,
    active: !m.myTurn && m.reason == null,
  );

  // ───── БЛОК: Шатрын хөлөг ─────
  // Нүднүүдийн өнгө lib/ui/board.dart доторх Board блокт байна.
  Widget _board() => Board(
    m.pos,
    black: (m.human == c.Color.BLACK) != flipped,
    onMove: m.myTurn ? m.move : null,
  );

  // ───── БЛОК: Таны нэр, өргийн явц ─────
  Widget _myStrip() => PlayerStrip(
    name: Mn.you,
    white: m.human == c.Color.WHITE,
    active: m.myTurn,
    detail: m.reason != null
        ? '$result · ${Mn.reasons[m.reason]}'
        : '${m.pos.game.in_check ? '${Mn.check} · ' : ''}${m.myTurn ? Mn.turn : Mn.waiting}',
  );

  // ───── БЛОК: Доод товчнууд (бууж өгөх, буцаах, эргүүлэх, шинэ өрөг) ─────
  // Товчны байрыг солих бол GameAction мөрүүдийн дарааллыг соль.
  Widget _actions() => GameActionBar([
    GameAction(
      Icons.flag_outlined,
      Mn.resign,
      m.reason != null ? null : resign,
    ),
    GameAction(Icons.undo, Mn.undo, m.canUndo ? m.undo : null),
    GameAction(
      Icons.swap_vert,
      Mn.flipBoard,
      () => setState(() => flipped = !flipped),
    ),
    GameAction(Icons.add, Mn.newGame, newGame),
  ]);

  // ───── БЛОК: "Өргөө шинжлэх" товч (өрөг дууссаны дараа) ─────
  Widget _analyzeButton() =>
      AnalyzeButton(widget.db, m.pos.line, key: ValueKey(m.pos.line.join()));

  // ───── БЛОК: Дэлгэцийг угсрах ─────
  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppBar(title: const Text(Mn.offline)),
    body: Body(flush: !setup, setup ? _setupPage() : _gamePage()),
  );
}
