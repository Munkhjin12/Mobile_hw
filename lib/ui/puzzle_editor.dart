// ╔══════════════════════════════════════════════════════════════════╗
// ║ puzzle_editor.dart — админ самбараас бодлого үүсгэх              ║
// ║                                                                  ║
// ║ 1. Хоёр талаар нүүж (эсвэл FEN-ээр) байрлалаа сонгоно.           ║
// ║ 2. Бэлтгэх нүүдэл, зөв нүүдэл, автомат хариуг самбарт бүртгэнэ.  ║
// ║ 3. Шийдлийг алхмаар үзээд хадгална.                              ║
// ║ Админ эрх, дүрмийг add-puzzle Edge Function дахин шалгана.       ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../chess/position.dart';
import '../data/cloud.dart';
import '../mn.dart';
import 'board.dart';
import 'common.dart';

enum _Step { position, solution, preview }

class PuzzleEditor extends StatefulWidget {
  final SupabaseClient db;
  const PuzzleEditor(this.db, {super.key});
  @override
  State<PuzzleEditor> createState() => _PuzzleEditorState();
}

class _PuzzleEditorState extends TaskState<PuzzleEditor> {
  // ───── БЛОК: Төлөв ─────
  _Step step = _Step.position;
  Position setup = Position(); // 1-р алхмын самбар
  late Position solution; // сонгосон байрлалаас хойших шийдэл
  late String start; // бодлого эхлэх байрлал, FEN
  int shown = 0; // урьдчилж үзэхэд харагдах нүүдлийн тоо
  bool flipped = false;
  final fen = TextEditingController();
  final rating = TextEditingController(text: '1200');
  final themes = TextEditingController();
  String? saved; // хадгалсны дараах мэдээлэл

  @override
  void dispose() {
    fen.dispose();
    rating.dispose();
    themes.dispose();
    super.dispose();
  }

  // ───── БЛОК: Хэний нүүдэл болохыг тодорхойлох ─────
  // 0 бол бэлтгэх нүүдэл, сондгой бол бодогчийн нүүдэл, тэгш бол автомат хариу.
  String role(int ply) => ply == 0
      ? Mn.setupMove
      : ply.isOdd
      ? Mn.solverMove
      : Mn.autoReply;

  bool get ready => solution.line.isNotEmpty && solution.line.length.isEven;

  // Бодогч нь бэлтгэх нүүдэл хийсэн талын эсрэг тал.
  bool get solverBlack =>
      Position(start).game.turn == c.Color.WHITE ? !flipped : flipped;

  // ───── БЛОК: Алхам хоорондын шилжилт ─────
  void create() => setState(() {
    start = setup.game.fen;
    solution = Position(start);
    step = _Step.solution;
    flipped = false;
    saved = null;
    error = null;
  });

  void go(_Step next) => setState(() {
    step = next;
    shown = next == _Step.preview ? 1 : 0;
    error = null;
  });

  void restart() => setState(() {
    setup = Position();
    step = _Step.position;
    flipped = false;
    fen.clear();
    themes.clear();
    saved = null;
    error = null;
  });

  // ───── БЛОК: FEN-ээс байрлал ачаалах ─────
  void loadFen() => setState(() {
    error = null;
    final text = fen.text.trim(), board = text.split(' ').first;
    try {
      if ('K'.allMatches(board).length != 1 ||
          'k'.allMatches(board).length != 1) {
        throw const FormatException('kings');
      }
      setup = Position(text);
    } catch (_) {
      error = Mn.invalidPosition;
    }
  });

  // ───── БЛОК: Серверт хадгалах ─────
  Future<void> save() => run(() async {
    final level = int.tryParse(rating.text.trim());
    if (level == null || level < 100 || level > 4000) {
      error = Mn.ratingRule;
      return;
    }
    final response = await widget.db.functions.invoke(
      'add-puzzle',
      body: {
        'fen': start,
        'line': solution.line,
        'rating': level,
        'themes': themes.text
            .split(RegExp(r'[,\s]+'))
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList(),
      },
    );
    final result = Json.from(response.data as Map);
    saved =
        '${result['created'] == true ? Mn.puzzleSaved : Mn.puzzleExists} №${result['number']}.';
  });

  // ───── БЛОК: Хэний ээлж вэ ─────
  Widget _turn(Position p) =>
      Text(p.game.turn == c.Color.WHITE ? Mn.whiteToMove : Mn.blackToMove);

  // ═════ АЛХАМ 1: Байрлал сонгох ═════
  List<Widget> _positionPage() {
    final over = setup.ending != null;
    return [
      const SectionHeading(Mn.pickPosition),
      const Text(Mn.pickPositionHelp),
      gap,
      _turn(setup),
      const SizedBox(height: 8),
      Board(
        setup,
        black: flipped,
        onMove: (m) => setState(() => setup.play(m)),
      ),
      MoveStrip(setup),
      GameActionBar([
        GameAction(
          Icons.undo,
          Mn.undo,
          setup.line.isEmpty ? null : () => setState(setup.undo),
        ),
        GameAction(Icons.restart_alt, Mn.resetBoard, restart),
        GameAction(
          Icons.swap_vert,
          Mn.flipBoard,
          () => setState(() => flipped = !flipped),
        ),
      ]),
      gap,
      if (over) ...[const ErrorText(Mn.gameOverHere), gap],
      MainButton(
        Mn.createFromPosition,
        over ? null : create,
        icon: Icons.extension_outlined,
      ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text(Mn.useFen),
        childrenPadding: const EdgeInsets.only(top: 8, bottom: 12),
        children: [
          TextField(
            controller: fen,
            autocorrect: false,
            decoration: const InputDecoration(labelText: Mn.fen),
          ),
          gap,
          Align(
            alignment: Alignment.centerLeft,
            child: SecondButton(Mn.loadFen, loadFen),
          ),
        ],
      ),
      if (error != null) ErrorText(error!),
    ];
  }

  // ═════ АЛХАМ 2: Шийдэл бүртгэх ═════
  List<Widget> _solutionPage() {
    final ply = solution.line.length, over = solution.ending != null;
    return [
      const SectionHeading(Mn.recordSolution),
      InfoCard([
        if (!over) ...[
          Text(
            '${Mn.nowRecording}: ${role(ply)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          _turn(solution),
        ],
        if (ready)
          const Text(Mn.solutionReady)
        else if (over)
          const ErrorText(Mn.solutionNeedsSolver)
        else if (ply > 0)
          const Text(Mn.solutionNeedsSolver),
      ]),
      Board(
        solution,
        black: solverBlack,
        onMove: over ? null : (m) => setState(() => solution.play(m)),
      ),
      GameActionBar([
        GameAction(
          Icons.undo,
          Mn.undo,
          ply == 0 ? null : () => setState(solution.undo),
        ),
        GameAction(
          Icons.swap_vert,
          Mn.flipBoard,
          () => setState(() => flipped = !flipped),
        ),
        GameAction(
          Icons.arrow_back,
          Mn.changePosition,
          () => go(_Step.position),
        ),
      ]),
      gap,
      _moves(),
      MainButton(
        Mn.preview,
        ready ? () => go(_Step.preview) : null,
        icon: Icons.visibility_outlined,
      ),
    ];
  }

  // ───── БЛОК: Хадгалагдах нүүдлийн жагсаалт ─────
  Widget _moves() => InfoCard([
    const Text(Mn.recordedMoves, style: TextStyle(fontWeight: FontWeight.bold)),
    const SizedBox(height: 6),
    if (solution.line.isEmpty) const Text('—'),
    for (var i = 0; i < solution.line.length; i++)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Text('${i + 1}. ${solution.notation[i]} · ${role(i)}'),
      ),
  ]);

  // ═════ АЛХАМ 3: Урьдчилж үзэх, хадгалах ═════
  List<Widget> _previewPage() {
    final total = solution.line.length;
    return [
      const SectionHeading(Mn.previewSolution),
      Text(
        shown == 0
            ? Mn.startPosition
            : '$shown/$total · ${solution.notation[shown - 1]} · ${role(shown - 1)}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      Board(
        Position.replay(solution.line.take(shown), start),
        black: solverBlack,
      ),
      GameActionBar([
        GameAction(
          Icons.chevron_left,
          Mn.previous,
          shown == 0 ? null : () => setState(() => shown--),
        ),
        GameAction(
          Icons.chevron_right,
          Mn.next,
          shown == total ? null : () => setState(() => shown++),
        ),
        GameAction(
          Icons.edit_outlined,
          Mn.editSolution,
          saved != null || busy ? null : () => go(_Step.solution),
        ),
      ]),
      gap,
      if (saved == null) ...[
        TextField(
          controller: rating,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: Mn.rating),
        ),
        gap,
        TextField(
          controller: themes,
          decoration: const InputDecoration(
            labelText: Mn.themes,
            helperText: Mn.themesHelp,
            helperMaxLines: 2,
          ),
        ),
        gap,
        feedback,
        MainButton(
          Mn.savePuzzle,
          busy ? null : save,
          icon: Icons.save_outlined,
        ),
      ] else ...[
        InfoCard([
          Row(
            children: [
              Icon(
                Icons.check_circle,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(saved!)),
            ],
          ),
        ]),
        MainButton(Mn.newPuzzle, restart, icon: Icons.add),
      ],
    ];
  }

  // ───── БЛОК: Одоогийн алхмыг харуулах ─────
  @override
  Widget build(BuildContext context) => GradientBackground(
    child: Body(key: ValueKey(step), switch (step) {
      _Step.position => _positionPage(),
      _Step.solution => _solutionPage(),
      _Step.preview => _previewPage(),
    }),
  );
}
