// ╔══════════════════════════════════════════════════════════════════╗
// ║ local_game.dart — нэг төхөөрөмж дээр найзтайгаа тоглох дэлгэц    ║
// ║                                                                  ║
// ║ Блокийн байрыг солих бол доорх build доторх мөрүүдийг зөө.       ║
// ╚══════════════════════════════════════════════════════════════════╝
import 'package:chess/chess.dart' as c;
import 'package:flutter/material.dart';
import '../chess/position.dart';
import '../data/device_store.dart';
import '../mn.dart';
import 'board.dart';
import 'common.dart';

// ═════ ДЭЛГЭЦ ═════
/// Нэг төхөөрөмж дээр хоёр хүн ээлжлэн тоглох горим. Сервер, бүртгэл шаардахгүй.
class LocalGameScreen extends StatefulWidget {
  const LocalGameScreen({super.key});
  @override
  State<LocalGameScreen> createState() => _LocalGameState();
}

class _LocalGameState extends State<LocalGameScreen> {
  // ───── БЛОК: Төлөв ─────
  Position pos = Position(); // хөлгийн байрлал
  bool autoFlip = deviceStore.autoFlip; // анхны утга нь Тохиргооноос
  bool flipped = false; // гараар эргүүлсэн эсэх
  bool resigned = false;
  String? resignedSide; // бууж өгсөн тал: 'w' эсвэл 'b'

  // ───── БЛОК: Төлвөөс тооцох утгууд ─────
  bool get whiteTurn => pos.game.turn == c.Color.WHITE;
  String? get ending => resigned ? 'resign' : pos.ending;
  bool get over => ending != null;
  bool get blackView => autoFlip ? !whiteTurn : flipped;

  // ───── БЛОК: Өргийн явцын текст ─────
  String get status {
    final end = ending;
    if (end == null) {
      final turn = whiteTurn ? Mn.whiteToMove : Mn.blackToMove;
      return pos.game.in_check ? '${Mn.check} · $turn' : turn;
    }
    if (end == 'resign') {
      return '${resignedSide == 'w' ? Mn.blackWins : Mn.whiteWins} · ${Mn.reasons[end]}';
    }
    if (end == 'mate') {
      return '${whiteTurn ? Mn.blackWins : Mn.whiteWins} · ${Mn.reasons[end]}';
    }
    return '${Mn.draw} · ${Mn.reasons[end]}';
  }

  // ───── БЛОК: Үйлдлүүд (нүүх, буцаах, шинэ өрөг, бууж өгөх) ─────
  void move(String m) => setState(() => pos.play(m));

  void undo() => setState(() {
    if (resigned) {
      resigned = false;
      resignedSide = null;
    } else {
      pos.undo();
    }
  });

  Future<void> restart() async {
    if (ending == null &&
        pos.line.isNotEmpty &&
        !await confirm(context, Mn.replace, Mn.newGame)) {
      return;
    }
    setState(() {
      pos = Position();
      resigned = false;
      resignedSide = null;
    });
  }

  Future<void> resign() async {
    if (!await confirm(context, Mn.resignConfirm, Mn.resign) || !mounted) {
      return;
    }
    setState(() {
      resigned = true;
      resignedSide = whiteTurn ? 'w' : 'b';
    });
  }

  // ───── БЛОК: Дээд тоглогч ─────
  Widget _topStrip() => PlayerStrip(
    name: blackView ? Mn.white : Mn.black,
    detail: Mn.player,
    white: blackView,
    active: !over && whiteTurn == blackView,
  );

  // ───── БЛОК: Доод тоглогч ба өргийн явц ─────
  Widget _bottomStrip() => PlayerStrip(
    name: blackView ? Mn.black : Mn.white,
    detail: status,
    white: !blackView,
    active: !over && whiteTurn != blackView,
  );

  // ───── БЛОК: Шатрын хөлөг ─────
  Widget _board() => Board(pos, black: blackView, onMove: over ? null : move);

  // ───── БЛОК: "Ээлж бүрт хөлгийг эргүүлэх" унтраалга ─────
  Widget _autoFlipSwitch() {
    // ӨНГӨ
    final onColor = Theme.of(context).colorScheme.primary;

    return SwitchListTile(
      activeTrackColor: onColor,
      contentPadding: EdgeInsets.zero,
      title: const Text(Mn.flipEachTurn),
      value: autoFlip,
      onChanged: (v) => setState(() => autoFlip = v),
    );
  }

  // ───── БЛОК: Доод товчнууд (бууж өгөх, буцаах, эргүүлэх) ─────
  Widget _actions() => GameActionBar([
    GameAction(Icons.flag_outlined, Mn.resign, over ? null : resign),
    GameAction(
      Icons.undo,
      Mn.undo,
      pos.line.isEmpty && !resigned ? null : undo,
    ),
    GameAction(
      Icons.swap_vert,
      Mn.flipBoard,
      autoFlip ? null : () => setState(() => flipped = !flipped),
    ),
  ]);

  // ───── БЛОК: Дэлгэцийг угсрах (дээрээс доош дарааллаар) ─────
  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppBar(title: const Text(Mn.passPlay)),
    body: Body(flush: true, [
      inset(_topStrip()),
      const SizedBox(height: 10),
      MoveStrip(pos),
      _board(),
      const SizedBox(height: 10),
      inset(_bottomStrip()),
      inset(_autoFlipSwitch()),
      inset(_actions()),
      const SizedBox(height: 8),
      inset(SecondButton(Mn.newGame, restart)),
    ]),
  );
}
